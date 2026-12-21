import AVFoundation
import Observation
import Speech

/// Say a song or artist instead of typing it: the microphone and Apple's speech recognition, held
/// only while listening. It ends by itself after a short silence.
@MainActor @Observable
final class VoiceSearch {
    enum Problem { case notAllowed, unavailable }

    private(set) var listening = false
    var problem: Problem?

    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var silence: Task<Void, Never>?
    @ObservationIgnored private var heard = ""
    @ObservationIgnored private var onText: (String) -> Void = { _ in }
    @ObservationIgnored private var onEnd: (String?) -> Void = { _ in }
    /// Which listen a late recognition callback belongs to.
    @ObservationIgnored private var turn = 0

    /// `onText` hears the words as they come; `onEnd` gets the final ones, nil if nothing was said.
    func start(onText: @escaping (String) -> Void, onEnd: @escaping (String?) -> Void) async {
        guard !listening else { return }
        guard await Self.authorize() else {
            problem = .notAllowed
            return onEnd(nil)
        }
        guard let recognizer = SFSpeechRecognizer() ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US")),
              recognizer.isAvailable else {
            problem = .unavailable
            return onEnd(nil)
        }
        turn += 1
        let turn = turn
        heard = ""
        self.onText = onText
        self.onEnd = onEnd
        listening = true
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true)
            let engine = AVAudioEngine()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.taskHint = .search
            self.engine = engine
            self.request = request
            task = try Self.listen(engine: engine, request: request, recognizer: recognizer) { [weak self] text, ended in
                Task { @MainActor in self?.received(text, ended: ended, turn: turn) }
            }
            wait(seconds: 6)
        } catch {
            problem = .unavailable
            stop(deliver: false)
        }
    }

    /// Stop now and search for what was heard.
    func finish() { stop(deliver: true) }

    /// Stop and drop what was heard.
    func cancel() { stop(deliver: false) }

    private func received(_ text: String?, ended: Bool, turn: Int) {
        guard listening, turn == self.turn else { return }
        if let text, !text.isEmpty, text != heard {
            heard = text
            onText(text)
            wait(seconds: 1.6)
        }
        if ended { stop(deliver: true) }
    }

    private func wait(seconds: Double) {
        silence?.cancel()
        silence = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.finish()
        }
    }

    private func stop(deliver: Bool) {
        guard listening else { return }
        listening = false
        silence?.cancel()
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        engine = nil
        request = nil
        task = nil
        // Back to the music session, as AudioSessionController sets it up.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, policy: .longFormAudio, options: [])
        onEnd(deliver && !heard.isEmpty ? heard : nil)
    }

    // The system calls these back off the main thread, so they are built outside the actor.

    private nonisolated static func authorize() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    private nonisolated static func listen(engine: AVAudioEngine, request: SFSpeechAudioBufferRecognitionRequest,
                                           recognizer: SFSpeechRecognizer,
                                           report: @escaping @Sendable (String?, Bool) -> Void) throws -> SFSpeechRecognitionTask {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw CocoaError(.featureUnsupported) }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
        engine.prepare()
        try engine.start()
        return recognizer.recognitionTask(with: request) { result, error in
            report(result?.bestTranscription.formattedString, error != nil || result?.isFinal == true)
        }
    }
}
