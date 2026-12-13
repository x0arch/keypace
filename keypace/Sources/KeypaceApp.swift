import SwiftUI

@main
struct KeypaceApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var engine = TypingEngine()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(engine)
                .preferredColorScheme(.dark)
        }
    }
}
