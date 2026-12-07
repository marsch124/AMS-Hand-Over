import SwiftUI
import HandOverCore

@main
struct AMSHandOverApp: App {
    @StateObject private var model = PhoneModel()
    init() { DeviceKind.current = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }
    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
    }
}
