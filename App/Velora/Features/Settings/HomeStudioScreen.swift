import SwiftUI

/// Home Studio's editor: which sections lead Home, in what order, and how each is drawn. Any
/// change puts the custom Home on; choosing one of the 34 layouts (or turning it off here) puts
/// that layout back.
struct HomeStudioScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        List {
            Section {
                Button {
                    var generator = SystemRandomNumberGenerator()
                    withAnimation { appearance.homeStudio.shuffleStyles(using: &generator) }
                } label: {
                    Label("Shuffle styles", systemImage: "dice")
                }
                .accessibilityIdentifier("homeStudio.shuffle")
            } footer: {
                Text("Picks a new random style for every section that is on. Tap again for another mix.")
            }
            Section {
                Toggle("Use my custom Home", isOn: $appearance.homeStudio.enabled)
                    .accessibilityIdentifier("homeStudio.enabled")
            } footer: {
                Text("Your sections lead Home in this order. The rest of your feed follows underneath. Choosing any Home layout turns this off.")
            }
            Section {
                ForEach($appearance.homeStudio.sections) { $entry in
                    row($entry)
                }
                .onMove { appearance.homeStudio.move(from: $0, to: $1) }
            } header: {
                Text("Sections")
            } footer: {
                Text("Drag to reorder. A section with nothing to show, like Liked Songs while signed out, stays hidden.")
            }
            Section {
                Button("Reset to the default sections") {
                    withAnimation { appearance.homeStudio.sections = HomeStudioConfig.defaultSections }
                }
                .accessibilityIdentifier("homeStudio.reset")
            }
        }
        // Drag handles on every row, with the toggles and style menus still live.
        .environment(\.editMode, .constant(.active))
        .onChange(of: appearance.homeStudio.sections) {
            if !appearance.homeStudio.enabled { appearance.homeStudio.enabled = true }
        }
        .navigationTitle("Home Studio")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen.homeStudio")
    }

    private func row(_ entry: Binding<HomeStudioEntry>) -> some View {
        let section = entry.wrappedValue.section
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: section.symbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(section.title).font(.inter(17, .medium, relativeTo: .body))
                    Text(section.source).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Toggle(section.title, isOn: entry.on)
                    .labelsHidden()
                    .accessibilityIdentifier("homeStudio.\(section.rawValue).on")
            }
            Picker("Style", selection: entry.style) {
                // A saved older style stays listed while it is the current one, so the menu can show it.
                if !HomeSectionStyle.offered.contains(entry.wrappedValue.style) {
                    Label(entry.wrappedValue.style.title, systemImage: entry.wrappedValue.style.symbol).tag(entry.wrappedValue.style)
                }
                ForEach(HomeSectionStyle.offered) { style in
                    Label(style.title, systemImage: style.symbol).tag(style)
                }
            }
            .pickerStyle(.menu)
            .disabled(!entry.wrappedValue.on)
            .padding(.leading, 40)
            .accessibilityIdentifier("homeStudio.\(section.rawValue).style")
            if entry.wrappedValue.style.layout != nil {
                Picker("Form", selection: Binding(
                    get: { entry.wrappedValue.showsOpening },
                    set: { entry.wrappedValue.opening = $0 }
                )) {
                    Text("Opening").tag(true)
                    Text("Normal").tag(false)
                }
                .pickerStyle(.segmented)
                .disabled(!entry.wrappedValue.on)
                .padding(.leading, 40)
                .accessibilityIdentifier("homeStudio.\(section.rawValue).form")
            }
        }
        .padding(.vertical, 4)
        .opacity(entry.wrappedValue.on ? 1 : 0.55)
    }
}
