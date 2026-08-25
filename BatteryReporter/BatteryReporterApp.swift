import BackgroundTasks
import SwiftUI
import UIKit

@main
struct BatteryReporterApp: App {
  @UIApplicationDelegateAdaptor(ReporterAppDelegate.self) private var appDelegate
  @StateObject private var store = ReporterStore.shared
  @Environment(\.scenePhase) private var scenePhase

  var body: some Scene {
    WindowGroup {
      ReporterContentView(store: store)
        .task { await store.start() }
        .onChange(of: scenePhase) { _, phase in
          guard phase == .active else { return }
          Task { await store.refreshAndPublish() }
        }
    }
  }
}

@MainActor
final class ReporterAppDelegate: NSObject, UIApplicationDelegate {
  static let refreshIdentifier = "com.cseibert.BatteryBoardReporter.refresh"

  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    BGTaskScheduler.shared.register(
      forTaskWithIdentifier: Self.refreshIdentifier,
      using: nil
    ) { task in
      guard let refreshTask = task as? BGAppRefreshTask else {
        task.setTaskCompleted(success: false)
        return
      }
      Self.handle(refreshTask)
    }
    return true
  }

  func applicationDidEnterBackground(_ application: UIApplication) {
    Self.scheduleRefresh()
  }

  private static func handle(_ task: BGAppRefreshTask) {
    scheduleRefresh()
    let work = Task { @MainActor in
      let succeeded = await ReporterStore.shared.publishCurrentReading(reason: "background refresh")
      task.setTaskCompleted(success: succeeded)
    }
    task.expirationHandler = { work.cancel() }
  }

  private static func scheduleRefresh() {
    let request = BGAppRefreshTaskRequest(identifier: refreshIdentifier)
    request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
    try? BGTaskScheduler.shared.submit(request)
  }
}
