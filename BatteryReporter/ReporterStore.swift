import Combine
import Foundation
import UIKit

@MainActor
final class ReporterStore: ObservableObject {
  static let shared = ReporterStore()

  @Published private(set) var phone = PhoneBatterySnapshot.current()
  @Published private(set) var manualDevices: [ManualBatteryDevice] = []
  @Published private(set) var macDevices: [BatteryReading] = []

  let airPodsProbe = AirPodsBatteryProbe()
  let nearbyMacReporter = NearbyMacReporter()
  let reminders = ManualReminderScheduler()

  private var observers: [NSObjectProtocol] = []
  private var hasStarted = false
  private var manualRecords: [ManualBatteryDevice]
  private let defaults: UserDefaults

  private static let manualDevicesKey = "manualBatteryDevices.v1"
  private static let macDevicesKey = "macBatteryDevices.v1"
  private static let lastMacSyncKey = "lastMacCatalogSyncAt"

  private init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    manualRecords = Self.loadManualRecords(from: defaults)
    manualDevices = manualRecords.filter { !$0.isDeleted }
    macDevices = Self.loadMacDevices(from: defaults)
  }

  func start() async {
    guard !hasStarted else { return }
    hasStarted = true

    UIDevice.current.isBatteryMonitoringEnabled = true
    refreshPhone()
    observeBatteryChanges()
    nearbyMacReporter.start { [weak self] envelope in
      self?.accept(envelope)
    }
    _ = await publishCurrentReading(reason: "app launch")
    await reminders.reconcile(manualRecords, requestPermission: false)
    airPodsProbe.scan()
  }

  func refreshAndPublish() async {
    refreshPhone()
    _ = await publishCurrentReading(reason: "manual refresh")
    airPodsProbe.scan()
  }

  @discardableResult
  func publishCurrentReading(reason: String) async -> Bool {
    guard !Task.isCancelled else { return false }
    refreshPhone()
    nearbyMacReporter.publish(phone: phone, manualDevices: manualRecords)
    print(
      "PHONE_BATTERY_REPORT reason=\(reason) level=\(phone.percentage.map(String.init) ?? "unknown") state=\(phone.stateLabel)"
    )
    return phone.level != nil
  }

  func saveManualDevice(_ device: ManualBatteryDevice) {
    manualRecords = ManualDeviceMerger.merge([manualRecords, [device]])
    updateManualState()
    Task {
      await reminders.reconcile(manualRecords, requestPermission: true)
      _ = await publishCurrentReading(reason: "manual device saved")
    }
  }

  func deleteManualDevice(_ device: ManualBatteryDevice) {
    let now = Date.now
    let tombstone = ManualBatteryDevice(
      id: device.id,
      name: device.name,
      deviceType: device.deviceType,
      level: device.level,
      checkIntervalDays: device.checkIntervalDays,
      lastCheckedAt: device.lastCheckedAt,
      modifiedAt: now,
      isDeleted: true
    )
    manualRecords = ManualDeviceMerger.merge([manualRecords, [tombstone]])
    updateManualState()
    Task {
      await reminders.reconcile(manualRecords, requestPermission: false)
      _ = await publishCurrentReading(reason: "manual device deleted")
    }
  }

  func markManualDeviceChecked(_ device: ManualBatteryDevice) {
    let now = Date.now
    saveManualDevice(
      ManualBatteryDevice(
        id: device.id,
        name: device.name,
        deviceType: device.deviceType,
        level: device.level,
        checkIntervalDays: device.checkIntervalDays,
        lastCheckedAt: now,
        modifiedAt: now
      )
    )
  }

  private func refreshPhone() {
    phone = .current()
  }

  private func accept(_ envelope: CompanionSyncEnvelope) {
    guard envelope.isSupported else { return }
    let previous = manualRecords
    manualRecords = ManualDeviceMerger.merge([manualRecords, envelope.manualDevices])
    macDevices = envelope.macDevices.map(\.batteryReading)
      .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    if let data = try? JSONEncoder().encode(envelope.macDevices) {
      defaults.set(data, forKey: Self.macDevicesKey)
      defaults.set(Date.now, forKey: Self.lastMacSyncKey)
    }
    updateManualState()
    Task { await reminders.reconcile(manualRecords, requestPermission: false) }
    if manualRecords != previous {
      Task { _ = await publishCurrentReading(reason: "two-way merge") }
    }
  }

  private func updateManualState() {
    manualDevices = manualRecords.filter { !$0.isDeleted }
    guard let data = try? JSONEncoder().encode(manualRecords) else { return }
    defaults.set(data, forKey: Self.manualDevicesKey)
  }

  private static func loadManualRecords(from defaults: UserDefaults) -> [ManualBatteryDevice] {
    guard let data = defaults.data(forKey: manualDevicesKey),
      let records = try? JSONDecoder().decode([ManualBatteryDevice].self, from: data)
    else { return [] }
    return ManualDeviceMerger.merge([records])
  }

  private static func loadMacDevices(from defaults: UserDefaults) -> [BatteryReading] {
    guard let data = defaults.data(forKey: macDevicesKey),
      let devices = try? JSONDecoder().decode([SyncedBatteryDevice].self, from: data)
    else { return [] }
    return devices.map(\.batteryReading)
      .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
  }

  private func observeBatteryChanges() {
    let center = NotificationCenter.default
    for name in [
      UIDevice.batteryLevelDidChangeNotification, UIDevice.batteryStateDidChangeNotification,
    ] {
      observers.append(
        center.addObserver(forName: name, object: UIDevice.current, queue: .main) { [weak self] _ in
          Task { @MainActor [weak self] in
            self?.refreshPhone()
            _ = await self?.publishCurrentReading(reason: "battery change")
          }
        }
      )
    }
  }
}
