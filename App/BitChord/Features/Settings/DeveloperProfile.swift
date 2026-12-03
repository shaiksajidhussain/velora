import SwiftUI

// The Developer row in Settings and the profile sheet it opens. Every detail here is from the
// developer's own portfolio and public GitHub profile; the photo is bundled, so the sheet needs
// no network. The upstream BitChord credit stays in the colophon (Open Source Credits).

enum Developer {
    static let name = "Shaik Sajid Hussain"
    static let credit = "Developed by \(name)"
    static let tagline = "Websites, apps, and growth"
    static let bio = "Learns new technologies to avoid boredom."
    static let location = "Anantapur, India"
    static let skills = ["Swift", "SwiftUI", "iOS", "TypeScript", "JavaScript", "HTML & CSS", "Web apps"]

    struct Project: Identifiable {
        let name: String
        let summary: String
        let url: URL?
        var id: String { name }
    }

    static let projects: [Project] = [
        Project(name: "VELORA", summary: "This app: a premium native iOS music player.", url: nil),
        Project(name: "Inku", summary: "A TypeScript web app.", url: URL(string: "https://inku-beta.vercel.app")),
        Project(name: "SanjuBoard", summary: "A TypeScript web app.", url: URL(string: "https://sanjuboard.vercel.app")),
        Project(name: "SMusic", summary: "A simple, free music streaming web app.", url: URL(string: "https://shaiksajidhussain.github.io/Smusic/")),
        Project(name: "Health Screen Services", summary: "A website for a health screening service.",
                url: URL(string: "https://health-screen-services.vercel.app")),
    ]

    struct Link: Identifiable {
        let title: String
        let symbol: String
        let url: URL
        var id: String { title }
    }

    static let links: [Link] = [
        Link(title: "Portfolio", symbol: "globe", url: URL(string: "https://sanjusazid.vercel.app/")!),
        Link(title: "GitHub", symbol: "chevron.left.forwardslash.chevron.right", url: URL(string: "https://github.com/shaiksajidhussain")!),
        Link(title: "LinkedIn", symbol: "person.crop.square", url: URL(string: "https://www.linkedin.com/in/shaiksajidhussain")!),
        Link(title: "X", symbol: "at", url: URL(string: "https://x.com/Sajidhussain266")!),
    ]
}

/// The Settings row that opens the profile.
struct DeveloperRow: View {
    @State private var showing = false

    var body: some View {
        Button { showing = true } label: {
            HStack(spacing: SettingsMetrics.iconGap) {
                Image("DeveloperPhoto")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 30, height: 30)
                    .clipShape(Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Developer").foregroundStyle(.primary)
                    Text(Developer.credit).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.developer")
        .sheet(isPresented: $showing) {
            DeveloperProfileSheet()
                .appearanceRoot(AppearanceStore.shared, fallback: nil)
        }
    }
}

/// The profile: photo, name, bio, skills, selected projects and links, in the app's theme.
struct DeveloperProfileSheet: View {
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    header
                    section("About") {
                        Text(Developer.bio).font(.body)
                        Label(Developer.location, systemImage: "mappin.and.ellipse").font(.subheadline).foregroundStyle(.secondary)
                    }
                    section("Skills") {
                        FlowChips(items: Developer.skills, tint: theme.accentColor)
                    }
                    section("Selected projects") {
                        VStack(spacing: 0) {
                            ForEach(Developer.projects) { project in
                                projectRow(project)
                                if project.id != Developer.projects.last?.id { Divider() }
                            }
                        }
                    }
                    section("Links") {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(Developer.links) { link in
                                Button { openURL(link.url) } label: {
                                    Label(link.title, systemImage: link.symbol)
                                        .font(.subheadline.weight(.semibold))
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .foregroundStyle(theme.accentColor)
                                        .background(theme.accentColor.opacity(0.12), in: Capsule())
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint("Opens \(link.url.host() ?? "the link")")
                            }
                        }
                    }
                    Text("\(Brand.name) · \(Brand.upstreamCredit)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
                .padding(.horizontal, Space.inset)
                .padding(.bottom, 32)
            }
            .themedCanvas()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .accessibilityIdentifier("sheet.developer")
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image("DeveloperPhoto")
                .resizable()
                .scaledToFill()
                .frame(width: 128, height: 128)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(theme.accentColor.opacity(0.7), lineWidth: 3))
                .shadow(color: theme.accentColor.opacity(0.35), radius: 22, y: 8)
                .accessibilityLabel("Photo of \(Developer.name)")
            Text(Developer.name).font(.title2.weight(.bold)).multilineTextAlignment(.center)
            Text(Developer.tagline).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .background {
            RadialGradient(colors: [theme.accentColor.opacity(0.28), .clear], center: .top, startRadius: 0, endRadius: 260)
                .padding(.horizontal, -Space.inset)
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased()).font(.caption.weight(.semibold)).tracking(1.2).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 8) { content() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .themedCard()
        }
    }

    private func projectRow(_ project: Developer.Project) -> some View {
        Button {
            if let url = project.url { openURL(url) }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(project.name).font(.body.weight(.semibold)).foregroundStyle(.primary)
                    Text(project.summary).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if project.url != nil {
                    Image(systemName: "arrow.up.right").font(.footnote.weight(.semibold)).foregroundStyle(theme.accentColor)
                }
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(project.url == nil)
    }
}

/// Skills as wrapping chips in the accent.
private struct FlowChips: View {
    let items: [String]
    let tint: Color

    var body: some View {
        ChipFlow(spacing: 8) {
            ForEach(items, id: \.self) { item in
                Text(item)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .foregroundStyle(tint)
                    .background(tint.opacity(0.12), in: Capsule())
            }
        }
    }
}

private struct ChipFlow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += line + spacing; line = 0 }
            x += size.width + spacing
            line = max(line, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: min(widest, width), height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX { x = bounds.minX; y += line + spacing; line = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            line = max(line, size.height)
        }
    }
}
