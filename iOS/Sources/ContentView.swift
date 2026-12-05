import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import HandOverCore

struct ContentView: View {
    @ObservedObject var model: PhoneModel
    @State private var choosing = false
    @State private var pickingFiles = false
    @State private var pickingPhotos = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showSettings = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { choosing = true } label: {
                        Label("Send files", systemImage: "paperplane.fill")
                            .font(.title3.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.send)
                    .disabled(model.busy)
                    .accessibilityIdentifier("send.button")
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                    .listRowBackground(Color.clear)
                    if model.busy {
                        HStack(spacing: 8) { ProgressView(); Text("Copying into the outbox…").font(.subheadline) }
                    }
                }
                if !model.problems.isEmpty {
                    Section {
                        ForEach(model.problems, id: \.self) { p in
                            Label { Text(p).font(.subheadline) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.problem) }
                        }
                        Button("Dismiss") { model.problems = [] }.foregroundStyle(Palette.problem)
                    } header: { Text("Problem").foregroundStyle(Palette.problem) }
                    .accessibilityIdentifier("problems")
                }
                Section {
                    if model.records.isEmpty {
                        Text("Nothing sent yet.").foregroundStyle(.secondary)
                    }
                    ForEach(model.records) { r in
                        SentRow(record: r)
                            .swipeActions { Button("Remove", role: .destructive) { model.remove(r) } }
                    }
                } header: { Text("Sent").foregroundStyle(Palette.waiting) }
                .accessibilityIdentifier("sent.list")
            }
            .listStyle(.insetGrouped)
            .environment(\.defaultMinListRowHeight, 28)
            .navigationTitle("Hand Over")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityIdentifier("settings.button")
                }
            }
            .refreshable { await model.refresh() }
        }
        .confirmationDialog("Send from", isPresented: $choosing) {
            Button("Files") { pickingFiles = true }
            Button("Photos and Videos") { pickingPhotos = true }
            Button("Cancel", role: .cancel) {}
        }
        .fileImporter(isPresented: $pickingFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { Task { await model.send(urls, removeSourceAfter: false) } }
        }
        .photosPicker(isPresented: $pickingPhotos, selection: $photoItems, matching: .any(of: [.images, .videos]))
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            let picked = items
            photoItems = []
            Task { await model.sendPhotos(picked) }
        }
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .task { await model.refresh() }
        .onChange(of: phase) { _, p in if p == .active { Task { await model.refresh() } } }
    }
}

struct SentRow: View {
    let record: SentRecord
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: record.status == .delivered ? "checkmark.circle.fill" : "clock")
                .foregroundStyle(record.status == .delivered ? Palette.delivered : Palette.waiting)
            VStack(alignment: .leading, spacing: 1) {
                Text(record.name).font(.body).lineLimit(2)
                Text(statusLine).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("sent.row")
    }
    private var statusLine: String {
        let size = ByteCountFormatter.string(fromByteCount: record.size, countStyle: .file)
        switch record.status {
        case .waiting: return "Waiting · \(size) · \(record.sentAt.formatted(date: .abbreviated, time: .shortened))"
        case .delivered:
            let saved = record.savedAs.map { $0 == record.name ? "" : " as \($0)" } ?? ""
            return "Delivered\(saved) · \(size) · \((record.deliveredAt ?? record.sentAt).formatted(date: .abbreviated, time: .shortened))"
        }
    }
}

struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                NavigationLink { HowItWorksView(parts: GuideData.parts, signs: GuideData.signs).navigationTitle("How it works").navigationBarTitleDisplayMode(.inline) } label: {
                    Label { Text("How it works") } icon: { Image(systemName: "questionmark.circle").foregroundStyle(Palette.guide) }
                }
                .accessibilityIdentifier("settings.how")
                NavigationLink { HowItWorksView(parts: [], signs: GuideData.signs).navigationTitle("Signs in this app").navigationBarTitleDisplayMode(.inline) } label: {
                    Label { Text("Signs in this app") } icon: { Image(systemName: "signpost.right").foregroundStyle(Palette.folder) }
                }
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
