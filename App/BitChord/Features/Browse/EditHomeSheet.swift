import BitChordCore
import SwiftUI

/// Edit home: the sections on Home, to drag into the order you like or remove. Removed ones wait
/// underneath, one tap from coming back. Changes apply as they are made.
struct EditHomeSheet: View {
    let titles: [String]

    @Environment(\.dismiss) private var dismiss
    @State private var shown: [String] = []
    @State private var removed: [String] = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(shown, id: \.self) { title in
                        row(title)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) { remove(title) } label: { Label("Remove", systemImage: "minus.circle") }
                            }
                    }
                    .onMove { shown.move(fromOffsets: $0, toOffset: $1); persist() }
                    .onDelete { offsets in
                        withAnimation(Motion.settle) {
                            removed.append(contentsOf: offsets.map { shown[$0] })
                            shown.remove(atOffsets: offsets)
                        }
                        persist()
                    }
                } header: {
                    Text("Drag to reorder, swipe left to remove")
                        .textCase(nil)
                }
                if !removed.isEmpty {
                    Section("Removed") {
                        ForEach(removed, id: \.self) { title in
                            HStack(spacing: 12) {
                                icon(title)
                                Text(title).font(.inter(17, .medium, relativeTo: .body)).foregroundStyle(.secondary)
                                Spacer()
                                Button {
                                    withAnimation(Motion.settle) {
                                        removed.removeAll { $0 == title }
                                        shown.append(title)
                                    }
                                    persist()
                                } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Add \(title) back")
                            }
                        }
                    }
                }
                Section {
                    Button("Reset to the default order") {
                        HomeLayoutPrefs.shared.reset()
                        withAnimation(Motion.settle) { shown = titles; removed = [] }
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
            .background(Color(white: 0.05))
            .navigationTitle("Edit home")
            .navigationBarTitleDisplayMode(.large)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear(perform: load)
        .accessibilityIdentifier("screen.editHome")
    }

    private func row(_ title: String) -> some View {
        HStack(spacing: 12) {
            icon(title)
            Text(title).font(.inter(17, .medium, relativeTo: .body))
        }
        .listRowBackground(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(white: 0.1)).padding(.vertical, 2))
    }

    private func icon(_ title: String) -> some View {
        Image(systemName: Self.symbol(for: title))
            .font(.body.weight(.semibold))
            .frame(width: 36, height: 36)
            .background(Circle().fill(Color.white.opacity(0.1)))
    }

    private func remove(_ title: String) {
        withAnimation(Motion.settle) {
            shown.removeAll { $0 == title }
            removed.append(title)
        }
        persist()
    }

    /// The saved order first, then anything new from the feed; removed ones in their own list.
    private func load() {
        let prefs = HomeLayoutPrefs.shared
        let known = titles.filter { !prefs.hidden.contains($0) }
        let place = Dictionary(prefs.order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        shown = known.enumerated().sorted { lhs, rhs in
            let l = place[lhs.element] ?? Int.max, r = place[rhs.element] ?? Int.max
            return l == r ? lhs.offset < rhs.offset : l < r
        }.map(\.element)
        removed = titles.filter { prefs.hidden.contains($0) }
    }

    private func persist() { HomeLayoutPrefs.shared.save(shown: shown, removed: removed) }

    /// A symbol for a section by what its name says.
    static func symbol(for title: String) -> String {
        let t = title.lowercased()
        let table: [(String, String)] = [
            ("recent", "clock.arrow.circlepath"), ("pinned", "pin.fill"), ("most played", "star"),
            ("picked", "sparkles"), ("quick", "sparkles"), ("mixed", "sparkles"), ("community", "safari"),
            ("history", "clock.arrow.2.circlepath"), ("live", "play.circle"), ("video", "play.circle"),
            ("artist", "music.mic"), ("playlist", "music.note.list"), ("forget", "heart.fill"),
            ("liked", "heart.fill"), ("hits", "star.fill"), ("chart", "chart.bar.fill"),
            ("discover", "slider.horizontal.3"), ("new", "sparkle"), ("album", "square.stack"),
        ]
        return table.first { t.contains($0.0) }?.1 ?? "square.stack"
    }
}
