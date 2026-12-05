import SwiftUI

@main
struct AMSHandOverApp: App {
    @StateObject private var model = PhoneModel()
    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
    }
}
