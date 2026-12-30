import BackgroundTasks
import SwiftUI

@main
struct EcuadorNewsApp: App {
    @State private var store = NewsStore()
    @Environment(\.scenePhase) private var scenePhase

    nonisolated private static let backgroundRefreshID = "ec.ecuadornews.app.quitoRefresh"

    var body: some Scene {
        WindowGroup {
            RootAdaptiveView()
                .environment(store)
                .task {
                    QuitoLocationService.shared.startAndRequestIfNeeded()
                    await refreshAllOnForeground(force: true)
                }
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active:
                        Task {
                            await refreshAllOnForeground(force: false)
                        }
                    case .background:
                        Self.scheduleBackgroundQuitoRefresh()
                    default:
                        break
                    }
                }
        }
        .backgroundTask(.appRefresh(Self.backgroundRefreshID)) {
            Self.scheduleBackgroundQuitoRefresh()
            await MainActor.run {
                QuitoLocationService.shared.refreshOneShot()
            }
            let service = NewsService()
            let baseURL = UserDefaults.standard.string(forKey: "EcuadorNews.feedBaseURL")
                ?? "https://zypherec.github.io/EcuadorNews"
            if let outcome = try? await service.fetchLive(baseURLString: baseURL),
               let alerts = outcome.quito?.trafficAlerts {
                await QuitoMobilityManager.shared.refreshActiveRoutes(
                    from: QuitoLocationService.shared.currentLocation,
                    trafficAlerts: alerts,
                    notifyIfAlert: true
                )
            }
        }
    }

    @MainActor
    private func refreshAllOnForeground(force: Bool) async {
        await store.refreshIfNeeded(force: force)
        await OpenMeteoService.shared.refreshIfNeeded(
            for: QuitoLocationService.shared.currentCoordinate,
            force: force
        )
        await QuitoMobilityManager.shared.refreshActiveRoutes(
            from: QuitoLocationService.shared.currentLocation,
            trafficAlerts: store.quitoFeed?.trafficAlerts ?? []
        )
    }

    nonisolated private static func scheduleBackgroundQuitoRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: backgroundRefreshID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        BGTaskScheduler.shared.submitTaskRequest(request) { _ in }
    }
}
