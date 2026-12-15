import SwiftUI

// "How it works", "Signs in this app" and "What's new", drawn the same on iPhone and Mac.
// Each app fills in its own GuideData. A part with a picture shows the real screen (day and night) with numbered circles;
// a click or tap shows it bigger. A part without a screen is lines only.

enum Guide {
    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.3" }
    static var build: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "4" }
    static var versionLine: String { "Version \(version) (\(build))" }
}

struct GuideLine: Identifiable {
    let id = UUID()
    /// The number of the circle on the picture this line explains; nil = a plain line.
    let n: Int?
    let text: String
    init(_ text: String) { self.n = nil; self.text = text }
    init(_ n: Int, _ text: String) { self.n = n; self.text = text }
}

/// A numbered circle on a guide picture, placed as a share of the picture's width and height (0...1 from the top left).
struct GuideMark {
    let n: Int
    let x: CGFloat
    let y: CGFloat
    init(_ n: Int, _ x: CGFloat, _ y: CGFloat) { self.n = n; self.x = x; self.y = y }
}

struct GuidePart: Identifiable {
    var id: String { title }
    let title: String
    let symbol: String
    let colour: Color
    /// The picture of the real screen in the asset catalogue (day and night in one image set); nil = a part without a screen, lines only.
    var picture: String? = nil
    var marks: [GuideMark] = []
    let lines: [GuideLine]
}

struct GuideSign: Identifiable {
    enum Sample { case symbol(String, Color), words(String, Color), asset(String, Color), number(Int) }
    let id = UUID()
    let sample: Sample
    let meaning: String
}

struct Release: Identifiable {
    var id: String { version }
    let version: String
    let date: String
    let sections: [(heading: String, items: [String])]
}

/// A small numbered circle: black by day, white by night; the line with the same number explains that spot.
struct GuideNumber: View {
    let n: Int
    var size: CGFloat = 18
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Text("\(n)")
            .font(.system(size: size * 0.62, weight: .bold, design: .rounded))
            .foregroundStyle(scheme == .dark ? Color.black : Color.white)
            .frame(width: size, height: size)
            .background(Circle().fill(scheme == .dark ? Color.white : Color.black))
            .overlay(Circle().stroke(scheme == .dark ? Color.black.opacity(0.5) : Color.white.opacity(0.7), lineWidth: 1))
    }
}

/// The picture of the real screen with its numbered circles on top.
struct GuidePictureView: View {
    let part: GuidePart
    var circle: CGFloat = 18
    var body: some View {
        if let name = part.picture {
            Image(name).resizable().scaledToFit()
                .overlay {
                    GeometryReader { g in
                        ForEach(part.marks, id: \.n) { m in
                            GuideNumber(n: m.n, size: circle).position(x: m.x * g.size.width, y: m.y * g.size.height)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.15)))
                .accessibilityHidden(true)
        }
    }
}

/// Lines of one sentence each; a numbered line starts with its circle, a plain line with a dot in the part's colour.
struct GuideLinesView: View {
    let part: GuidePart
    var body: some View {
        ForEach(part.lines) { l in
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let n = l.n { GuideNumber(n: n, size: 16).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 } }
                else { Circle().fill(part.colour).frame(width: 5, height: 5).offset(y: -2) }
                Text(l.text).font(.body).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// One part, big: the picture as large as fits, its circles and lines, and Done (Escape on the Mac).
struct GuideViewer: View {
    let part: GuidePart
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label { Text(part.title).font(.headline) } icon: { Image(systemName: part.symbol) }.foregroundStyle(part.colour)
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .buttonStyle(.borderedProminent).tint(part.colour)
                    .accessibilityIdentifier("guide.viewer.done")
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    GuidePictureView(part: part, circle: 24)
                    GuideLinesView(part: part)
                }
            }
        }
        .padding(12)
        #if os(macOS)
        .frame(minWidth: 640, idealWidth: 860, minHeight: 480, idealHeight: 680)
        #endif
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("guide.viewer")
    }
}

struct HowItWorksView: View {
    let parts: [GuidePart]
    let signs: [GuideSign]
    @State private var big: GuidePart?
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var width
    #endif

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(parts) { part in
                    VStack(alignment: .leading, spacing: 6) {
                        Label { Text(part.title).font(.headline) } icon: { Image(systemName: part.symbol) }
                            .foregroundStyle(part.colour)
                        if part.picture != nil {
                            Button { big = part } label: {
                                VStack(spacing: 4) {
                                    GuidePictureView(part: part).frame(maxHeight: 260)
                                    Text(seeBigger).font(.caption.weight(.semibold)).foregroundStyle(part.colour)
                                        .padding(.horizontal, 8).padding(.vertical, 2)
                                        .background(Capsule().fill(part.colour.opacity(0.14)))
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("guide.picture.\(part.picture ?? "")")
                        }
                        GuideLinesView(part: part)
                    }
                }
                if !signs.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Label { Text("Signs in this app").font(.headline) } icon: { Image(systemName: "signpost.right") }
                            .foregroundStyle(Palette.guide)
                        ForEach(signs) { s in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                sample(s.sample).frame(width: 78, alignment: .leading)
                                Text(s.meaning).font(.body).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("guide.how")
        #if os(iOS)
        .modifier(BigPartPresenter(big: $big, full: width == .regular))
        #else
        .sheet(item: $big) { GuideViewer(part: $0) }
        #endif
    }

    private var seeBigger: String {
        #if os(iOS)
        "Tap to see it bigger"
        #else
        "Click to see it bigger"
        #endif
    }

    @ViewBuilder private func sample(_ s: GuideSign.Sample) -> some View {
        switch s {
        case .symbol(let name, let c): Image(systemName: name).foregroundStyle(c)
        case .asset(let n, let c): Image(n).renderingMode(.template).resizable().scaledToFit().frame(width: 18, height: 18).foregroundStyle(c)
        case .words(let w, let c): Text(w).font(.subheadline.weight(.semibold)).foregroundStyle(c)
        case .number(let n): GuideNumber(n: n)
        }
    }
}

#if os(iOS)
/// On the iPad a sheet is a small form sheet, so the big view covers the whole screen there; on the iPhone it is a sheet.
private struct BigPartPresenter: ViewModifier {
    @Binding var big: GuidePart?
    let full: Bool
    func body(content: Content) -> some View {
        if full { content.fullScreenCover(item: $big) { GuideViewer(part: $0) } }
        else { content.sheet(item: $big) { GuideViewer(part: $0) } }
    }
}
#endif

struct WhatsNewView: View {
    let releases: [Release]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(releases) { r in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Version \(r.version)").font(.headline).foregroundStyle(Palette.news)
                            Text(r.date).font(.subheadline).foregroundStyle(.secondary)
                        }
                        ForEach(r.sections, id: \.heading) { sec in
                            Text(sec.heading).font(.subheadline.weight(.semibold))
                            ForEach(sec.items, id: \.self) { i in
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Circle().fill(Palette.news).frame(width: 5, height: 5).offset(y: -2)
                                    Text(i).font(.body).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("guide.news")
    }
}
