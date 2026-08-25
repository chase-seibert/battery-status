import CoreBluetooth
import Foundation

@MainActor
public final class BluetoothBatteryProvider: NSObject, BatteryProvider {
  public let identifier = "bluetooth-battery-service"

  private let scanDuration: TimeInterval
  private var central: CBCentralManager!
  private var continuation: CheckedContinuation<[BatteryReading], Error>?
  private var discovered: [UUID: CBPeripheral] = [:]
  private var readings: [UUID: BatteryReading] = [:]
  private var timeoutTask: Task<Void, Never>?

  public init(scanDuration: TimeInterval = 8) {
    self.scanDuration = scanDuration
    super.init()
    central = CBCentralManager(delegate: self, queue: .main)
  }

  deinit {
    timeoutTask?.cancel()
  }

  public func devices() async throws -> [BatteryReading] {
    guard continuation == nil else {
      throw BatteryProviderError.unavailable("A Bluetooth battery scan is already running.")
    }

    discovered.removeAll()
    readings.removeAll()
    return try await withCheckedThrowingContinuation { continuation in
      self.continuation = continuation
      beginIfPossible()
    }
  }

  private func beginIfPossible() {
    switch central.state {
    case .poweredOn:
      central.scanForPeripherals(
        withServices: [CBUUID(string: "180F")],
        options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
      )
      timeoutTask?.cancel()
      timeoutTask = Task { [weak self, scanDuration] in
        try? await Task.sleep(for: .seconds(scanDuration))
        guard !Task.isCancelled else { return }
        self?.finish()
      }
    case .unauthorized:
      finish(
        throwing: BatteryProviderError.permissionDenied(
          "Bluetooth access is denied. Enable Battery Board in System Settings > Privacy & Security > Bluetooth."
        )
      )
    case .unsupported:
      finish(throwing: BatteryProviderError.unavailable("Bluetooth Low Energy is unavailable."))
    case .poweredOff:
      finish(throwing: BatteryProviderError.unavailable("Bluetooth is turned off."))
    case .resetting, .unknown:
      break
    @unknown default:
      finish(throwing: BatteryProviderError.unavailable("Bluetooth is unavailable."))
    }
  }

  private func finish(throwing error: Error? = nil) {
    central.stopScan()
    for peripheral in discovered.values {
      central.cancelPeripheralConnection(peripheral)
    }
    timeoutTask?.cancel()
    timeoutTask = nil

    guard let continuation else { return }
    self.continuation = nil
    if let error {
      continuation.resume(throwing: error)
    } else {
      continuation.resume(returning: readings.values.sorted { $0.name < $1.name })
    }
  }
}

extension BluetoothBatteryProvider: @preconcurrency CBCentralManagerDelegate {
  public func centralManagerDidUpdateState(_ central: CBCentralManager) {
    guard continuation != nil else { return }
    beginIfPossible()
  }

  public func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    discovered[peripheral.identifier] = peripheral
    peripheral.delegate = self
    central.connect(peripheral)
  }

  public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    peripheral.discoverServices([CBUUID(string: "180F")])
  }
}

extension BluetoothBatteryProvider: @preconcurrency CBPeripheralDelegate {
  public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard error == nil else { return }
    peripheral.services?
      .filter { $0.uuid == CBUUID(string: "180F") }
      .forEach { peripheral.discoverCharacteristics([CBUUID(string: "2A19")], for: $0) }
  }

  public func peripheral(
    _ peripheral: CBPeripheral,
    didDiscoverCharacteristicsFor service: CBService,
    error: Error?
  ) {
    guard error == nil else { return }
    service.characteristics?
      .filter { $0.uuid == CBUUID(string: "2A19") }
      .forEach { peripheral.readValue(for: $0) }
  }

  public func peripheral(
    _ peripheral: CBPeripheral,
    didUpdateValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    guard error == nil,
      characteristic.uuid == CBUUID(string: "2A19"),
      let percent = characteristic.value?.first
    else { return }

    let name = peripheral.name ?? "Bluetooth Accessory"
    readings[peripheral.identifier] = BatteryReading(
      deviceID: DeviceClassification.stableID(
        provider: identifier,
        hardwareIdentifier: peripheral.identifier.uuidString
      ),
      name: name,
      deviceType: DeviceClassification.type(for: name),
      level: Double(percent) / 100,
      chargingState: .unknown,
      timestamp: .now,
      source: .bluetooth
    )
  }
}
