import SwiftUI

// "How it works", "Signs in this app" and "What's new", drawn the same on iPhone and Mac.
// Each app fills in its own GuideData. A picture is a placeholder until the real screen is added.

enum Guide {
    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.3" }
    static var build: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "4" }
    static var versionLine: String { "Version \(version) (\(build))" }
}

struct GuideLine: Identifiable {
    let id = UUID()
    let text: String
    init(_ text: String) { self.text = text }
}

struct GuidePart: Identifiable {
    var id: String { title }
    let title: String
    let symbol: String
    let colour: Color
    let lines: [GuideLine]
}

struct GuideSign: Identifiable {
    enum Sample { case symbol(String, Color), words(String, Color), asset(String, Color) }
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

/// A stand-in for the picture of the real screen.
struct PicturePlaceholder: View {
    let symbol: String
    let colour: Color
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8).fill(colour.opacity(0.12))
            RoundedRectangle(cornerRadius: 8).strokeBorder(colour.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.title2).foregroundStyle(colour)
                Text("Picture of the screen").font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(height: 96)
        .accessibilityHidden(true)
    }
}

struct HowItWorksView: View {
    let parts: [GuidePart]
    let signs: [GuideSign]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(parts) { part in
                    VStack(alignment: .leading, spacing: 6) {
                        Label { Text(part.title).font(.headline) } icon: { Image(systemName: part.symbol) }
                            .foregroundStyle(part.colour)
                        PicturePlaceholder(symbol: part.symbol, colour: part.colour)
                        ForEach(part.lines) { l in
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Circle().fill(part.colour).frame(width: 5, height: 5).offset(y: -2)
                                Text(l.text).font(.body).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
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
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("guide.how")
    }

    @ViewBuilder private func sample(_ s: GuideSign.Sample) -> some View {
        switch s {
        case .symbol(let name, let c): Image(systemName: name).foregroundStyle(c)
        case .asset(let n, let c): Image(n).renderingMode(.template).resizable().scaledToFit().frame(width: 18, height: 18).foregroundStyle(c)
        case .words(let w, let c): Text(w).font(.subheadline.weight(.semibold)).foregroundStyle(c)
        }
    }
}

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
