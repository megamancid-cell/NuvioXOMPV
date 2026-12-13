import SwiftUI

@main
struct NuvioXOApp: App {
    @StateObject private var store = NuvioXOStore()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .tint(store.theme.accent)
        }
    }
}
