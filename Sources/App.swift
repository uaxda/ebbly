import SwiftUI

@main
struct EbblyApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        MenuBarExtra {
            ContentView(store: store)
        } label: {
            Image(systemName: "water.waves.and.arrow.down")
        }
        .menuBarExtraStyle(.window)
    }
}
