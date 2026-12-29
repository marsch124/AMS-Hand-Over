import SwiftUI
import QuickLookThumbnailing
import PhotosUI
import QuickLook
import UniformTypeIdentifiers
import HandOverCore

struct ContentView: View {
    @ObservedObject var model: PhoneModel
    @ObservedObject private var connection = ConnectionWatch.shared
    @State private var choosing = false
    /// Pictures only (DEBUG, -hoDemoTargets): the Mark screen with the Share sheet's two place buttons.
    private static var demoTargets: [String] {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-hoDemoTargets") { return ["iPad", "Mac"] }
        #endif
        return []
    }
    @State private var pickingFiles = false
    @State private var pickingPhotos = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showSettings = false
    @State private var showRecent = false
    @State private var previewURL: URL?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        NavigationStack {
            GeometryReader { g in
                if g.size.width >= 700 {
                    // iPad, wide: sending on the left, what came from the Mac on the right.
                    HStack(spacing: 0) {
                        styled(List { topSection; problemSection; shotsSection; sentSection })
                        Divider()
                        styled(List { fromMacSection; fromOtherSection })
                    }
                } else {
                    styled(List { topSection; problemSection; shotsSection; fromMacSection; fromOtherSection; sentSection })
                }
            }
            .navigationTitle("Hand Over")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityIdentifier("settings.button")
                }
            }
        }
        .confirmationDialog("Send from", isPresented: $choosing) {
            Button("Photos and Videos") { pickingPhotos = true }
            Button("Files") { pickingFiles = true }
            Button("Cancel", role: .cancel) {}
        }
        .fileImporter(isPresented: $pickingFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { model.sendFiles(urls) }
        }
        .photosPicker(isPresented: $pickingPhotos, selection: $photoItems, matching: .any(of: [.images, .videos]), photoLibrary: .shared())
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            let picked = items
            photoItems = []
            Task { await model.sendPicked(picked) }
        }
        .fullScreenCover(item: $model.markSource) { src in
            MarkView(source: src, sendTitle: "Send to \(model.target)", sendTargets: Self.demoTargets, initialState: src.initial, done: { model.finishMark(src, $0) }, cancel: { model.cancelMark(src) })
        }
        .quickLookPreview($previewURL)
        .alert("This is a big file", isPresented: Binding(get: { model.bigPending != nil }, set: { if !$0 { model.cancelBig() } })) {
            Button("Send") { model.confirmBig() }
            Button("Cancel", role: .cancel) { model.cancelBig() }
        } message: {
            let total = (model.bigPending ?? []).reduce(Int64(0)) { $0 + $1.size }
            Text("Something is over 100 MB (\(ByteCountFormatter.string(fromByteCount: total, countStyle: .file)) in all). It can take a while and use a lot of iCloud space. Send it?")
        }
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .sheet(isPresented: $showRecent) {
            RecentMarksView { e in
                guard let r = MarkHistory.reopen(e) else { model.problems = [PhoneModel.Problem("That marked picture could not be opened.")]; return }
                // Let the list close first, then the Mark screen opens.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    model.markSource = MarkSource(url: r.url, name: e.saved.name, kind: .screenshot, initial: r.state, session: e.id)
                }
            }
        }
        .task { connection.start(); await model.refresh() }
        #if DEBUG
        .task {
            guard GuideDemo.on else { return }
            model.loadDemo()
            if GuideDemo.args.contains("-hoDemoSettings") { showSettings = true }
            if GuideDemo.args.contains("-hoDemoMark") {
                let u = GuideDemo.file("Invented order.png", GuideDemo.page())
                var arrow = MarkItem(tool: .arrow, colour: 0, thickness: 1, a: CGPoint(x: 0.78, y: 0.62), b: CGPoint(x: 0.52, y: 0.42))
                arrow.bend = 0.3
                let box = MarkItem(tool: .rectangle, colour: 1, thickness: 1, a: CGPoint(x: 0.03, y: 0.36), b: CGPoint(x: 0.97, y: 0.44))
                let hide = MarkItem(tool: .hide, colour: 0, thickness: 1, a: CGPoint(x: 0.04, y: 0.205), b: CGPoint(x: 0.66, y: 0.30))
                let num = MarkItem(tool: .counter, colour: 3, thickness: 1, a: CGPoint(x: 0.9, y: 0.78), text: "1")
                var words = MarkItem(tool: .text, colour: 4, thickness: 1, a: CGPoint(x: 0.08, y: 0.86), text: "Check the price\nbefore paying")
                words.box = true
                model.markSource = MarkSource(url: u, name: "Invented order.png", kind: .screenshot, initial: MarkState(items: [hide, box, arrow, num, words]))
            }
        }
        #endif
        .task {
            #if DEBUG
            if GuideDemo.quiet { return }
            #endif
            // The first time after the update the system asks once; then the next look is planned.
            await ArrivalNotifier.askIfNeeded()
            ArrivalNotifier.schedule()
        }
        .task {
            // While the app is open, look again every 20 seconds (the Mac's heartbeat, receipts, files from the Mac).
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 20_000_000_000)
                if !model.busy { await model.refresh() }
            }
        }
        .onChange(of: phase) { _, p in
            if p == .active { ArrivalNotifier.clearShown(); Task { await model.refresh() } }
            else { model.markAllSeen(); ArrivalNotifier.schedule() }
        }
    }

    /// Width for a 96-point-high screenshot thumbnail in its own shape (iPad screenshots are wider).
    private func thumbRatio(_ i: UIImage) -> CGFloat {
        guard i.size.height > 0 else { return 0.5625 }
        return min(1.6, max(0.4, i.size.width / i.size.height))
    }

    private func styled<L: View>(_ list: L) -> some View {
        list.listStyle(.insetGrouped)
            .environment(\.defaultMinListRowHeight, 28)
            .refreshable { await model.refresh() }
    }

    @ViewBuilder private var topSection: some View {
            Section {
                HStack(spacing: 8) {
                    Text("To").font(.subheadline).foregroundStyle(.secondary)
                    Picker("To", selection: Binding(get: { model.target }, set: { model.setTarget($0) })) {
                        Label("Mac", systemImage: "desktopcomputer").tag("Mac")
                        Label(model.other, systemImage: model.other == "iPad" ? "ipad" : "iphone").tag(model.other)
                    }
                    .pickerStyle(.segmented)
                    .disabled(model.busy)
                    .accessibilityIdentifier("send.target")
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 0, trailing: 12))
                Button { choosing = true } label: {
                    Label("Send to \(model.target)", systemImage: "paperplane.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(Palette.send)
                .disabled(model.busy)
                .accessibilityIdentifier("send.button")
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 4, trailing: 12))
                .listRowBackground(Color.clear)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: model.macFresh ? "checkmark.circle.fill" : "clock.badge.exclamationmark")
                        .foregroundStyle(model.macFresh ? Palette.delivered : Palette.waiting)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(model.macText).font(.subheadline)
                        // Not while this device itself is held up: then the line below says what is wrong here.
                        if !model.macFresh && connection.pause == nil {
                            Text(Heartbeat.away(name: model.target)).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("mac.line")
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 2, trailing: 12))
                if let pause = connection.pause {
                    // 0.49: why nothing moves, instead of only waiting.
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "wifi.exclamationmark").foregroundStyle(Palette.waiting)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(pause.line).font(.subheadline)
                            Text(pause.phoneHelp).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("icloud.paused")
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 2, trailing: 12))
                }
                if let p = model.progress {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack { Text(model.sendingName).font(.subheadline).lineLimit(1); Spacer(); Text("\(Int(p * 100))%").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary) }
                        ProgressView(value: p).tint(Palette.send)
                    }
                    .accessibilityIdentifier("send.progress")
                } else if model.busy {
                    HStack(spacing: 8) { ProgressView(); Text(model.sendingName).font(.subheadline) }
                }
            }
    }

    @ViewBuilder private var problemSection: some View {
            if !model.problems.isEmpty {
                Section {
                    ForEach(model.problems) { p in
                        HStack(spacing: 8) {
                            Label { Text(p.text).font(.subheadline) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.problem) }
                            if model.retry[p.id] != nil {
                                Spacer(minLength: 4)
                                Button { model.tryAgain(p) } label: { Label("Try again", systemImage: "arrow.clockwise").font(.subheadline) }
                                    .buttonStyle(.borderless).foregroundStyle(Palette.send)
                                    .accessibilityIdentifier("problems.tryagain")
                            }
                        }
                    }
                    Button("Dismiss") { model.dismissProblems() }.foregroundStyle(Palette.problem)
                } header: { Text("Problem").foregroundStyle(Palette.problem) }
                .accessibilityIdentifier("problems")
            }
    }

    @ViewBuilder private var shotsSection: some View {
            Section {
                if model.shotsDenied {
                    Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: {
                        Label("Allow Photos to see your last screenshots", systemImage: "photo.badge.exclamationmark")
                    }.font(.subheadline)
                } else if !Screenshots.allowed {
                    Button { Task { await model.allowShots() } } label: {
                        Label("Show my last screenshots", systemImage: "photo.on.rectangle")
                    }.font(.subheadline).accessibilityIdentifier("shots.allow")
                } else if model.shots.isEmpty {
                    Text("No screenshots yet.").foregroundStyle(.secondary).font(.subheadline)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(model.shots) { s in
                                Image(uiImage: s.image).resizable().scaledToFill().frame(width: 96 * thumbRatio(s.image), height: 96).clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Palette.news.opacity(0.6), lineWidth: 1))
                                    .onTapGesture { Task { await model.markShot(s) } }
                                    .contextMenu { Button { Task { await model.sendShotNow(s) } } label: { Label("Send now, without marking", systemImage: "paperplane") } }
                                    .accessibilityLabel("Screenshot").accessibilityAddTraits(.isButton)
                                    .accessibilityIdentifier("shots.thumb")
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                }
                Button { showRecent = true } label: {
                    Label("Recent marks, still editable", systemImage: "clock.arrow.circlepath")
                }.font(.subheadline).accessibilityIdentifier("recent.open")
            } header: { Text("Last screenshots").foregroundStyle(Palette.news) }
            footer: { if model.shots.count > 0 { Text("Tap to mark and send. Press and hold to send as it is.").font(.caption) } }
            .accessibilityIdentifier("shots.strip")
    }

    @ViewBuilder private var fromMacSection: some View {
            Section {
                if model.fromMac.isEmpty { Text("Nothing from the Mac yet.").foregroundStyle(.secondary) }
                ForEach(model.fromMac) { i in receivedRow(i) }
            } header: { Text("From your Mac").foregroundStyle(model.hasNew(model.fromMac) ? Palette.delivered : Palette.folder).accessibilityIdentifier("frommac.header") }
    }

    /// From the other device of the pair (iPhone or iPad); only shown when something has arrived.
    @ViewBuilder private var fromOtherSection: some View {
            if !model.fromOther.isEmpty {
                Section {
                    ForEach(model.fromOther) { i in receivedRow(i) }
                } header: { Text("From your \(model.other)").foregroundStyle(model.hasNew(model.fromOther) ? Palette.delivered : Palette.folder).accessibilityIdentifier("fromother.header") }
            }
    }

    /// One received file: small picture, name (green New until seen), size and time, Share; swipe to Remove.
    private func receivedRow(_ i: FromMacItem) -> some View {
                HStack(spacing: 8) {
                    Button { previewURL = i.url } label: {
                        HStack(alignment: .top, spacing: 8) {
                            FileThumb(url: i.url, saved: i.savedToPhotos)
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 6) {
                                    Text(i.displayName).font(.body).lineLimit(2).foregroundStyle(.primary)
                                    if model.newNames.contains(i.id) {
                                        Label("New", systemImage: "circle.fill").labelStyle(NewMarkStyle())
                                            .accessibilityIdentifier("frommac.new")
                                    }
                                }
                                Text("\(i.savedToPhotos ? "Saved to Photos · " : "")\(ByteCountFormatter.string(fromByteCount: i.size, countStyle: .file)) · \(i.date.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    ShareLink(item: i.url) { Label("Share", systemImage: "square.and.arrow.up").labelStyle(.iconOnly) }
                        .buttonStyle(.borderless).foregroundStyle(Palette.folder)
                }
                .swipeActions { Button("Remove", role: .destructive) { model.removeFromMac(i) } }
                .accessibilityIdentifier("frommac.row")
    }

    @ViewBuilder private var sentSection: some View {
            Section {
                if model.records.isEmpty {
                    Text("Nothing sent yet.").foregroundStyle(.secondary)
                }
                ForEach(model.records) { r in
                    SentRow(record: r, copy: model.copyURL(r), again: model.canSendAgain(r)) { model.sendAgain(r) }
                        .swipeActions { Button("Remove", role: .destructive) { model.remove(r) } }
                }
            } header: { Text("Sent").foregroundStyle(Palette.waiting) }
            .accessibilityIdentifier("sent.list")
    }
}

/// Small green dot with the word "New" beside it.
struct NewMarkStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon.font(.system(size: 6))
            configuration.title.font(.caption.weight(.semibold))
        }
        .foregroundStyle(Palette.delivered)
    }
}

/// A small symbol right next to its word (From iPhone To Mac in the Sent list).
struct SmallIconLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 2) { configuration.icon.imageScale(.small); configuration.title }
    }
}

struct SentRow: View {
    let record: SentRecord
    var copy: URL?
    var again: Bool
    var onAgain: () -> Void
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // Small picture of the thing (a symbol when this device has no copy: the other device sent it, or it is old).
            FileThumb(url: copy, saved: false, symbol: symbol).accessibilityIdentifier("sent.thumb")
            VStack(alignment: .leading, spacing: 1) {
                Text(record.name).font(.body).lineLimit(2)
                HStack(spacing: 4) {
                    Text("From").foregroundStyle(.secondary)
                    Label(record.fromShown, systemImage: record.fromShown == "iPad" ? "ipad" : "iphone")
                    Text("To").foregroundStyle(.secondary).padding(.leading, 6)
                    Label(record.toShown, systemImage: record.toShown == "Mac" ? "desktopcomputer" : (record.toShown == "iPad" ? "ipad" : "iphone"))
                }
                .font(.subheadline).labelStyle(SmallIconLabel())
                .accessibilityIdentifier("sent.fromto")
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Image(systemName: record.status == .delivered ? "checkmark.circle.fill" : "clock")
                        .foregroundStyle(record.status == .delivered ? Palette.delivered : Palette.waiting)
                    Text(statusLine).font(.subheadline).foregroundStyle(.secondary)
                }
                if again {
                    Button(action: onAgain) { Label("Send again", systemImage: "arrow.clockwise").font(.subheadline) }
                        .buttonStyle(.borderless).foregroundStyle(Palette.send)
                        .padding(.top, 2)
                        .accessibilityIdentifier("sent.again")
                }
            }
        }
        .accessibilityIdentifier("sent.row")
    }
    private var symbol: String {
        switch record.kind {
        case .some(.screenshot): return "photo"
        case .some(.text): return "text.alignleft"
        case .some(.link): return "link"
        default: return "doc"
        }
    }
    private var statusLine: String {
        let size = ByteCountFormatter.string(fromByteCount: record.size, countStyle: .file)
        switch record.status {
        case .waiting: return "Waiting · \(size) · \(record.sentAt.formatted(date: .abbreviated, time: .shortened))"
        case .delivered:
            let onClip = record.kind == .text || record.kind == .link
            let saved = onClip ? " to the Mac clipboard" : (record.savedAs.map { $0 == record.name ? "" : " as \($0)" } ?? "")
            return "Delivered\(saved) · \(size) · \((record.deliveredAt ?? record.sentAt).formatted(date: .abbreviated, time: .shortened))"
        }
    }
}

struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(ArrivalNotifier.switchKey) private var notify = true
    @State private var denied = false
    @Environment(\.scenePhase) private var phase
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle(isOn: $notify) {
                        Label { Text("Tell me when something arrives") } icon: { Image(systemName: "bell.badge").foregroundStyle(Palette.folder) }
                    }
                    .tint(Palette.send)
                    .accessibilityIdentifier("settings.notify")
                    .onChange(of: notify) { _, on in
                        Task {
                            if on { await ArrivalNotifier.askIfNeeded(); ArrivalNotifier.schedule() } else { ArrivalNotifier.schedule() }
                            denied = await ArrivalNotifier.isDenied()
                        }
                    }
                    if notify && denied {
                        Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: {
                            Label("Notifications are off for Hand Over in the iPhone's Settings", systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline).foregroundStyle(Palette.waiting)
                        }
                        .accessibilityIdentifier("settings.notify.off")
                        Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: {
                            Label("Open the iPhone's Settings", systemImage: "gearshape").font(.subheadline)
                        }
                        .accessibilityIdentifier("settings.notify.open")
                    }
                } footer: {
                    Text("The iPhone decides when it looks — often within the hour, sometimes later. Open Hand Over to get things at once.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .task { denied = await ArrivalNotifier.isDenied() }
                .onChange(of: phase) { _, _ in Task { denied = await ArrivalNotifier.isDenied() } }
                NavigationLink { HowItWorksView(parts: GuideData.parts, signs: GuideData.signs).navigationTitle("How it works").navigationBarTitleDisplayMode(.inline) } label: {
                    Label { Text("How it works") } icon: { Image(systemName: "questionmark.circle").foregroundStyle(Palette.guide) }
                }
                .accessibilityIdentifier("settings.how")
                NavigationLink { HowItWorksView(parts: [], signs: GuideData.signs).navigationTitle("Signs in this app").navigationBarTitleDisplayMode(.inline) } label: {
                    Label { Text("Signs in this app") } icon: { Image(systemName: "signpost.right").foregroundStyle(Palette.folder) }
                }
                NavigationLink { MarkSettingsPage() } label: {
                    Label { Text("Marking") } icon: { Image(systemName: "pencil.tip.crop.circle").foregroundStyle(Palette.send) }
                }
                .accessibilityIdentifier("settings.marking")
                NavigationLink { WhatsNewView(releases: GuideData.releases).navigationTitle("What's new").navigationBarTitleDisplayMode(.inline) } label: {
                    Label { Text("What's new") } icon: { Image(systemName: "sparkles").foregroundStyle(Palette.news) }
                }
                .accessibilityIdentifier("settings.news")
                Section {
                    HStack { Text("Version"); Spacer(); Text(Guide.versionLine).foregroundStyle(.secondary) }
                        .accessibilityIdentifier("settings.version")
                }
            }
            .environment(\.defaultMinListRowHeight, 28)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}


/// A small picture of a file from the Mac (a screenshot, a PDF, a document); a plain symbol until it is ready or when there is none.
struct FileThumb: View {
    let url: URL?
    let saved: Bool
    var symbol: String? = nil
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: symbol ?? (saved ? "photo.badge.checkmark" : "doc")).foregroundStyle(Palette.folder)
            }
        }
        .frame(width: 44, height: 44)
        .background(Palette.folder.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityIdentifier("frommac.thumb")
        .task(id: url) {
            guard let url else { image = nil; return }
            let scale = UIScreen.main.scale
            let req = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 44, height: 44), scale: scale, representationTypes: .thumbnail)
            if let rep = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: req) { image = rep.uiImage }
        }
    }
}
