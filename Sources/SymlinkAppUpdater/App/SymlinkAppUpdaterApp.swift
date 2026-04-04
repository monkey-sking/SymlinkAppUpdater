import SwiftUI

@main
struct SymlinkAppUpdaterApp: App {
    @State private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootMenuView(store: store)
                .environment(\.locale, store.selectedLanguage.locale)
        }
    }
}
