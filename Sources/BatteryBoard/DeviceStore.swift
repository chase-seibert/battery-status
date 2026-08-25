import BatteryCore
import Foundation

extension Notification.Name {
  static let batteryBoardRefresh = Notification.Name("BatteryBoard.refresh")
}

@MainActor
final class DeviceStore: ObservableObject {
  @Published private(set) var devices: [BatteryReading] = []
  @Published private(set) var isRefreshing = false
  @Published private(set) var lastRefresh: Date?
  @Published var errorMessage: String?

  private let localProviders: [any BatteryProvider]
  private let bluetoothProvider: BluetoothBatteryProvider
  private let phoneReceiver: PhoneBatteryReceiver
  private var refreshTask: Task<Void, Never>?
  private var hasStarted = false
  private var manualRecords: [ManualBatteryDevice]
  private let defaults: UserDefaults

  private static let manualDevicesKey = "manualBatteryDevices.v1"

  init(
    localProviders: [any BatteryProvider] = [SystemBatteryProvider(), IORegistryBatteryProvider()],
    bluetoothProvider: BluetoothBatteryProvider = BluetoothBatteryProvider(),
    phoneReceiver: PhoneBatteryReceiver = PhoneBatteryReceiver(),
    defaults: UserDefaults = .standard
  ) {
    self.localProviders = localProviders
    self.bluetoothProvider = bluetoothProvider
    self.phoneReceiver = phoneReceiver
    self.defaults = defaults
    manualRecords = Self.loadManualRecords(from: defaults)
  }

  deinit {
    refreshTask?.cancel()
  }

  func start() async {
    guard !hasStarted else { return }
    hasStarted = true
    phoneReceiver.start(
      onEnvelope: { [weak self] envelope in
        self?.accept(envelope)
      },
      onError: { [weak self] message in
        self?.errorMessage = message
      }
    )
    await refresh()
    refreshTask = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(300))
        guard !Task.isCancelled else { return }
        await self?.refresh()
      }
    }
  }

  func refresh() async {
    guard !isRefreshing else { return }
    isRefreshing = true
    errorMessage = nil
    defer { isRefreshing = false }

    var freshReadings: [BatteryReading] = []
    var failures: [String] = []
    for provider in localProviders {
      do {
        freshReadings.append(contentsOf: try await provider.devices())
      } catch {
        failures.append("\(provider.identifier): \(error.localizedDescription)")
      }
    }

    do {
      freshReadings.append(contentsOf: try await phoneReceiver.devices())
    } catch {
      failures.append("\(phoneReceiver.identifier): \(error.localizedDescription)")
    }

    let bluetoothReadings = devices.filter { $0.source == .bluetooth }
    let manualReadings = manualRecords.filter { !$0.isDeleted }.map(\.batteryReading)
    devices = Self.merged(freshReadings + bluetoothReadings + manualReadings)
    lastRefresh = .now
    if !failures.isEmpty { errorMessage = failures.joined(separator: "\n") }
    publishCatalog()
  }

  func scanBluetooth() async {
    guard !isRefreshing else { return }
    isRefreshing = true
    errorMessage = nil
    defer { isRefreshing = false }
    do {
      let readings = try await bluetoothProvider.devices()
      devices = Self.merged(devices.filter { $0.source != .bluetooth } + readings)
      lastRefresh = .now
      publishCatalog()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func sortedDevices(lowThreshold: Double) -> [BatteryReading] {
    devices.sorted {
      let left = $0.urgency(threshold: lowThreshold)
      let right = $1.urgency(threshold: lowThreshold)
      if left != right { return left < right }
      if $0.level != $1.level { return ($0.level ?? 2) < ($1.level ?? 2) }
      return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }
  }

  func badge(lowThreshold: Double) -> String? {
    let values = devices.map { $0.urgency(threshold: lowThreshold) }
    if values.contains(.critical) { return "!" }
    let lowCount = values.count { $0 == .low }
    return lowCount > 0 ? "\(lowCount)" : nil
  }

  private func accept(_ envelope: CompanionSyncEnvelope) {
    guard envelope.isSupported else { return }
    manualRecords = ManualDeviceMerger.merge([manualRecords, envelope.manualDevices])
    persistManualRecords()

    var readings = devices.filter { $0.source != .manual }
    if let reading = envelope.phoneBattery?.batteryReading() {
      readings.append(reading)
    }
    readings.append(contentsOf: manualRecords.filter { !$0.isDeleted }.map(\.batteryReading))
    devices = Self.merged(readings)
    lastRefresh = .now
    errorMessage = nil
    publishCatalog()
  }

  private func publishCatalog() {
    let snapshots =
      devices
      .filter { $0.source != .manual && $0.source != .companion }
      .map(SyncedBatteryDevice.init(reading:))
    phoneReceiver.updateOutbound(
      CompanionSyncEnvelope(
        manualDevices: manualRecords,
        macDevices: snapshots
      )
    )
  }

  private func persistManualRecords() {
    guard let data = try? JSONEncoder().encode(manualRecords) else { return }
    defaults.set(data, forKey: Self.manualDevicesKey)
  }

  private static func loadManualRecords(from defaults: UserDefaults) -> [ManualBatteryDevice] {
    guard let data = defaults.data(forKey: manualDevicesKey),
      let records = try? JSONDecoder().decode([ManualBatteryDevice].self, from: data)
    else { return [] }
    return records
  }

  private static func merged(_ readings: [BatteryReading]) -> [BatteryReading] {
    Dictionary(grouping: readings, by: \.deviceID)
      .compactMap { _, candidates in
        candidates.max {
          if $0.timestamp != $1.timestamp { return $0.timestamp < $1.timestamp }
          return $0.level == nil && $1.level != nil
        }
      }
  }
}
