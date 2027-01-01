// 0.58.3: what the list of voices holds (SearchPick shows it): "Automatic" on top, then the voices by language.
enum VoicePick {
    /// "" stands for Automatic, as in the setting.
    static func items(_ voices: [String: [(id: String, name: String)]]) -> [PickItem<String>] {
        [PickItem(id: "", name: "Automatic", pinned: true)]
            + ["English", "German", "Swedish"].flatMap { l in (voices[l] ?? []).map { PickItem(id: $0.id, name: $0.name, section: l) } }
    }
}
