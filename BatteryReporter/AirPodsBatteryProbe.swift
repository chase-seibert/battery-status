@preconcurrency import AVFAudio
@preconcurrency import CoreBluetooth
import Foundation

struct BluetoothBatteryReading: Identifiable, Equatable {
  let id: UUID
  let name: String
  let percentage: Int
}

@MainActor
final class AirPodsBatteryProbe: NSObject, ObservableObject {
  @Published private(set) var audioOutputs: [String] = []
  @Published private(set) var readings: [BluetoothBatteryReading] = []
  @Published private(set) var status = "Not scanned"
  @Published private(set) var isScanning = false
  @Published private(set) var lastScan: Date?

  private static let batteryService = CBUUID(string: "180F")
  private static let batteryLevel = CBUUID(string: "2A19")

  private var central: CBCentralManager!
  private var peripherals: [UUID: CBPeripheral] = [:]
  private var timeoutTask: Task<Void, Never>?
  private var scanRequested = false

  override init() {
    super.init()
    central = CBCentralManager(delegate: self, queue: .main)
  }

  deinit {
    timeoutTask?.cancel()
  }

  func scan() {
    audioOutputs = AVAudioSession.sharedInstance().currentRoute.outputs.map(\.portName)
    readings = []
    peripherals = [:]
    lastScan = .now
    scanRequested = true
    beginIfPossible()
  }

  private func beginIfPossible() {
    guard scanRequested else { return }
    switch central.state {
    case .poweredOn:
      scanRequested = false
      isScanning = true
      status = "Scanning the standard Bluetooth Battery Service…"

      let connected = central.retrieveConnectedPeripherals(withServices: [Self.batteryService])
      for peripheral in connected {
        inspect(peripheral)
      }
      central.scanForPeripherals(
        withServices: [Self.batteryService],
        options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
      )

      timeoutTask?.cancel()
      timeoutTask = Task { [weak self] in
        try? await Task.sleep(for: .seconds(8))
        guard !Task.isCancelled else { return }
        self?.finish()
      }
    case .unauthorized:
      finish(
        message:
          "Bluetooth access is denied. Enable it in Settings > Privacy & Security > Bluetooth.")
    case .poweredOff:
      finish(message: "Bluetooth is turned off.")
    case .unsupported:
      finish(message: "Bluetooth Low Energy is unavailable on this device.")
    case .resetting, .unknown:
      status = "Waiting for Bluetooth…"
    @unknown default:
      finish(message: "Bluetooth is unavailable.")
    }
  }

  private func inspect(_ peripheral: CBPeripheral) {
    guard peripherals[peripheral.identifier] == nil else { return }
    peripherals[peripheral.identifier] = peripheral
    peripheral.delegate = self
    central.connect(peripheral)
  }

  private func finish(message: String? = nil) {
    central.stopScan()
    timeoutTask?.cancel()
    timeoutTask = nil
    isScanning = false
    scanRequested = false

    if let message {
      status = message
    } else if readings.isEmpty {
      status =
        "No connected accessory exposed the standard Bluetooth Battery Service. AirPods battery data is not available to this app."
    } else {
      status =
        "Read \(readings.count) standard Bluetooth battery value\(readings.count == 1 ? "" : "s")."
    }

    let output = audioOutputs.isEmpty ? "none" : audioOutputs.joined(separator: ",")
    let values = readings.map { "\($0.name)=\($0.percentage)%" }.joined(separator: ",")
    print(
      "AIRPODS_PROBE_RESULT audioOutputs=\(output) standardBatteryValues=\(values.isEmpty ? "none" : values) status=\(status)"
    )
  }
}

extension AirPodsBatteryProbe: @preconcurrency CBCentralManagerDelegate {
  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    beginIfPossible()
  }

  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    inspect(peripheral)
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    peripheral.discoverServices([Self.batteryService])
  }
}

extension AirPodsBatteryProbe: @preconcurrency CBPeripheralDelegate {
  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard error == nil else { return }
    peripheral.services?
      .filter { $0.uuid == Self.batteryService }
      .forEach { peripheral.discoverCharacteristics([Self.batteryLevel], for: $0) }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didDiscoverCharacteristicsFor service: CBService,
    error: Error?
  ) {
    guard error == nil else { return }
    service.characteristics?
      .filter { $0.uuid == Self.batteryLevel }
      .forEach { peripheral.readValue(for: $0) }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didUpdateValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    guard error == nil,
      characteristic.uuid == Self.batteryLevel,
      let value = characteristic.value?.first
    else { return }

    let reading = BluetoothBatteryReading(
      id: peripheral.identifier,
      name: peripheral.name ?? "Bluetooth Accessory",
      percentage: Int(value)
    )
    readings.removeAll { $0.id == reading.id }
    readings.append(reading)
  }
}
