import SwiftData
import SwiftUI

@main
struct EcuadorNewsApp: App {
    @State private var store = NewsStore()

    var body: some Scene {
        WindowGroup {
            RootAdaptiveView()
                .environment(store)
                .task {
                    await store.refresh()
                }
        }
        .modelContainer(for: SavedStoryRecord.self)
    }
}
