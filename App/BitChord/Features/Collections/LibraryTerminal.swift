import BitChordCore
import SwiftUI

// The Terminal collection's three Library layouts: a directory tree, a table and desktop folders.
// The same shelves, items and actions as every other Library layout.

extension LibraryAppearance {
    var terminalLook: TerminalLook? {
        switch self {
        case .directoryTree: .matrix
        case .sortableTable: .unix
        case .desktopFolders: .retro
        default: nil
        }
    }
}

private struct TerminalSurfaceKey: EnvironmentKey {
    static let defaultValue: TerminalKit? = nil
}

extension EnvironmentValues {
    /// Set on a page drawn in a terminal look: its cards turn into square frames.
    var terminalSurface: TerminalKit? {
        get { self[TerminalSurfaceKey.self] }
        set { self[TerminalSurfaceKey.self] = newValue }
    }
}

/// A whole Library page in the layout's look: colours, type, cards and a prompt for a title.
struct TerminalPage: ViewModifier {
    let kit: TerminalKit?

    func body(content: Content) -> some View {
        if let kit {
            content
                .fontDesign(.monospaced)
                .foregroundStyle(kit.ink, kit.dim)
                .tint(kit.accent)
                .environment(\.terminalSurface, kit)
                .environment(\.appearanceTheme, AppearanceTheme(
                    id: .terminalGreen, scheme: kit.isLight ? .light : .dark, canvas: kit.screenRGB,
                    elevated: kit.screenRGB.mixed(kit.inkRGB, 0.08), accent: kit.accentRGB, studio: nil))
                .environment(\.colorScheme, kit.scheme)
                .modifier(HiddenBarTitle())
                .navigationBarTitleDisplayMode(.inline)
        } else {
            content.navigationBarTitleDisplayMode(.large)
        }
    }
}

struct TerminalLibraryShelf: View {
    let layout: LibraryAppearance
    let items: [ShelfItem]
    let onOpen: (ShelfItem) -> Void
    let onLongPress: (ShelfItem) -> Void

    /// The table's order: as the Library gives it, or by name.
    @State private var byName = false

    var body: some View {
        let kit = TerminalKit.paired(layout.terminalLook ?? .matrix)
        Group {
            switch layout {
            case .sortableTable: table(kit)
            case .desktopFolders: desktop(kit)
            default: tree(kit)
            }
        }
        .foregroundStyle(kit.ink)
        .padding(.horizontal, CollectionsMetrics.gutter)
    }

    private func tree(_ kit: TerminalKit) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                HStack(spacing: 8) {
                    Text(position == items.count - 1 ? "└──" : "├──")
                        .font(kit.font(.subheadline)).foregroundStyle(kit.dim).accessibilityHidden(true)
                    art(kit, item)
                    Text(item.title).font(kit.font(.subheadline)).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(item.videoId == nil ? "/" : "♪").font(kit.font(.caption)).foregroundStyle(kit.dim).accessibilityHidden(true)
                }
                .frame(minHeight: kit.rowHeight)
                .entry(item, onOpen: onOpen, onLongPress: onLongPress)
            }
        }
    }

    private func table(_ kit: TerminalKit) -> some View {
        let rows = byName ? items.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending } : items
        return VStack(spacing: 0) {
            HStack {
                Button(byName ? "NAME ↓" : "NAME") { byName.toggle() }
                    .buttonStyle(.plain)
                    .accessibilityLabel(byName ? "Sorted by name. Restore the original order" : "Sort by name")
                Spacer()
                Text("ABOUT").accessibilityHidden(true)
            }
            .font(kit.font(.caption2, .bold))
            .foregroundStyle(kit.dim)
            .frame(minHeight: 32)
            .overlay(alignment: .bottom) { Rectangle().fill(kit.faint).frame(height: 1) }
            ForEach(Array(rows.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 10) {
                    art(kit, item)
                    Text(item.title).font(kit.font(.subheadline)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    Text(item.subtitle).font(kit.font(.caption2)).foregroundStyle(kit.dim).lineLimit(1)
                        .frame(maxWidth: 120, alignment: .trailing)
                }
                .frame(minHeight: kit.rowHeight)
                .overlay(alignment: .bottom) { Rectangle().fill(kit.faint.opacity(0.5)).frame(height: 0.5) }
                .entry(item, onOpen: onOpen, onLongPress: onLongPress)
            }
        }
    }

    private func desktop(_ kit: TerminalKit) -> some View {
        TerminalPanel(kit: kit, title: "\(items.count) items") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 8, alignment: .top)], spacing: 16) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VStack(spacing: 6) {
                        TerminalFolder(kit: kit, art: kit.options.artwork == .hidden ? nil : item.thumbnailUrl)
                            .frame(width: kit.options.artwork == .large ? 76 : 60, height: kit.options.artwork == .large ? 68 : 48)
                        Text(item.title).font(kit.font(.caption2)).lineLimit(2).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .entry(item, onOpen: onOpen, onLongPress: onLongPress)
                }
            }
        }
        .padding(.trailing, 4)
    }

    @ViewBuilder
    private func art(_ kit: TerminalKit, _ item: ShelfItem) -> some View {
        if kit.options.artwork == .large || (kit.options.artwork == .small && layout != .sortableTable) {
            let side = kit.options.artwork == .large ? kit.rowHeight - 8 : 22
            LibraryShelfCard(item: item).cover
                .frame(width: side, height: side)
                .clipped()
                .overlay { Rectangle().strokeBorder(kit.ink.opacity(0.7), lineWidth: 1) }
                .accessibilityHidden(true)
        }
    }
}

private extension View {
    func entry(_ item: ShelfItem, onOpen: @escaping (ShelfItem) -> Void, onLongPress: @escaping (ShelfItem) -> Void) -> some View {
        contentShape(Rectangle())
            .onTapGesture { onOpen(item) }
            .onLongPressGesture(minimumDuration: 0.4) { onLongPress(item) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("libraryCard")
    }
}
