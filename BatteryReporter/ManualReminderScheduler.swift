import Foundation
import UserNotifications

@MainActor
final class ManualReminderScheduler: ObservableObject {
  @Published private(set) var status = "Notifications have not been requested"

  private let center = UNUserNotificationCenter.current()
  private let identifierPrefix = "manual-battery-check."

  func reconcile(_ devices: [ManualBatteryDevice], requestPermission: Bool) async {
    if requestPermission {
      do {
        _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
      } catch {
        status = "Notification permission failed: \(error.localizedDescription)"
        return
      }
    }

    let settings = await center.notificationSettings()
    guard
      settings.authorizationStatus == .authorized
        || settings.authorizationStatus == .provisional
    else {
      status =
        settings.authorizationStatus == .denied
        ? "Notifications are disabled in Settings" : "Enable notifications when adding a device"
      return
    }

    let pending = await center.pendingNotificationRequests()
    center.removePendingNotificationRequests(
      withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(identifierPrefix) }
    )
    let activeIdentifiers = Set(
      devices.filter { !$0.isDeleted }.map(notificationIdentifier(for:))
    )
    let delivered = await center.deliveredNotifications()
    let deliveredIdentifiers = Set(delivered.map { $0.request.identifier })
    center.removeDeliveredNotifications(
      withIdentifiers: deliveredIdentifiers.filter {
        $0.hasPrefix(identifierPrefix) && !activeIdentifiers.contains($0)
      }
    )

    var scheduledCount = 0
    for device in devices where !device.isDeleted {
      let identifier = notificationIdentifier(for: device)
      guard !deliveredIdentifiers.contains(identifier) else { continue }
      let content = UNMutableNotificationContent()
      content.title = "Check \(device.name)’s battery"
      content.body =
        "Its battery level has not been updated in \(device.checkIntervalDays) day\(device.checkIntervalDays == 1 ? "" : "s")."
      content.sound = .default
      let interval = max(5, device.dueAt.timeIntervalSinceNow)
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
      let request = UNNotificationRequest(
        identifier: identifier,
        content: content,
        trigger: trigger
      )
      do {
        try await center.add(request)
        scheduledCount += 1
      } catch {
        status = "Could not schedule \(device.name): \(error.localizedDescription)"
        return
      }
    }
    status =
      scheduledCount == 1
      ? "1 battery-check reminder scheduled" : "\(scheduledCount) battery-check reminders scheduled"
  }

  private func notificationIdentifier(for device: ManualBatteryDevice) -> String {
    identifierPrefix + device.id + "." + String(Int(device.lastCheckedAt.timeIntervalSince1970))
  }
}
