import SwiftUI

@main
struct ColaRecordApp: App {
    @StateObject private var store = RecordStore.shared
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(appState)
        }
    }
}
