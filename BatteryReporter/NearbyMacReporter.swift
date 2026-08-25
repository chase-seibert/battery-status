@preconcurrency import CoreBluetooth
import Foundation

private let batteryBoardServiceUUID = CBUUID(string: "4D8B32C0-3A94-4F5B-9FC2-5E1A8B7D0101")
private let syncCharacteristicUUID = CBUUID(string: "4D8B32C0-3A94-4F5B-9FC2-5E1A8B7D0102")
private let centralRestoreIdentifier = "com.cseibert.BatteryBoardReporter.central"

@MainActor
final class NearbyMacReporter: NSObject, ObservableObject {
  @Published private(set) var status: String {
    didSet { print("NEARBY_MAC_STATUS \(status)") }
  }
  @Published private(set) var lastSent: Date?
  @Published private(set) var lastReceived: Date?
  @Published private(set) var isSending = false

  private nonisolated(unsafe) var centralManager: CBCentralManager?
  private nonisolated(unsafe) var targetPeripheral: CBPeripheral?
  private nonisolated(unsafe) var syncCharacteristic: CBCharacteristic?
  private var pendingEnvelope: CompanionSyncEnvelope?
  private var outboundPackets: [Data] = []
  private var outboundIndex = 0
  private var incomingAssembler = SyncChunkAssembler()
  private var onEnvelope: ((CompanionSyncEnvelope) -> Void)?

  override init() {
    #if targetEnvironment(simulator)
      status = "Simulator preview — nearby Mac reporting is disabled"
    #else
      status = "Looking for Battery Board over Bluetooth…"
    #endif
    super.init()
  }

  func start(onEnvelope: @escaping (CompanionSyncEnvelope) -> Void) {
    self.onEnvelope = onEnvelope
    #if !targetEnvironment(simulator)
      guard centralManager == nil else { return }
      centralManager = CBCentralManager(
        delegate: self,
        queue: .main,
        options: [
          CBCentralManagerOptionRestoreIdentifierKey: centralRestoreIdentifier,
          CBCentralManagerOptionShowPowerAlertKey: true,
        ]
      )
    #endif
  }

  func publish(phone: PhoneBatterySnapshot, manualDevices: [ManualBatteryDevice]) {
    #if !targetEnvironment(simulator)
      let phonePacket = phone.level.map {
        CompanionBatteryPacket(
          deviceID: phone.deviceID,
          name: phone.name,
          level: $0,
          chargingState: phone.wireChargingState,
          timestamp: phone.timestamp
        )
      }
      pendingEnvelope = CompanionSyncEnvelope(
        phoneBattery: phonePacket,
        manualDevices: manualDevices
      )
      guard let targetPeripheral, let syncCharacteristic else {
        status = "Looking for Battery Board over Bluetooth…"
        return
      }
      sendPending(to: targetPeripheral, characteristic: syncCharacteristic)
    #endif
  }

  private func scan(using manager: CBCentralManager) {
    guard manager.state == .poweredOn else {
      if manager.state == .unauthorized {
        status = "Bluetooth access is disabled for Battery Reporter"
      }
      return
    }
    if let targetPeripheral, targetPeripheral.state == .connected {
      connected(targetPeripheral)
      return
    }
    status = "Looking for Battery Board over Bluetooth…"
    manager.scanForPeripherals(withServices: [batteryBoardServiceUUID])
  }

  private func discovered(_ peripheral: CBPeripheral, using manager: CBCentralManager) {
    guard targetPeripheral == nil else { return }
    targetPeripheral = peripheral
    status = "Battery Board found — connecting over Bluetooth…"
    manager.stopScan()
    manager.connect(peripheral)
  }

  private func connected(_ peripheral: CBPeripheral) {
    targetPeripheral = peripheral
    status = "Connected to Battery Board — finding sync channel…"
    peripheral.delegate = self
    peripheral.discoverServices([batteryBoardServiceUUID])
  }

  private func disconnected(using manager: CBCentralManager, error: Error?) {
    targetPeripheral = nil
    syncCharacteristic = nil
    outboundPackets = []
    outboundIndex = 0
    isSending = false
    if let error {
      status = "Bluetooth connection ended: \(error.localizedDescription)"
    }
    scan(using: manager)
  }

  private func foundCharacteristic(_ characteristic: CBCharacteristic, on peripheral: CBPeripheral)
  {
    syncCharacteristic = characteristic
    if characteristic.properties.contains(.notify) {
      peripheral.setNotifyValue(true, for: characteristic)
    }
    status = "Connected to Battery Board over Bluetooth"
    sendPending(to: peripheral, characteristic: characteristic)
  }

  private func sendPending(to peripheral: CBPeripheral, characteristic: CBCharacteristic) {
    guard let pendingEnvelope, !isSending else { return }
    do {
      let payload = try JSONEncoder().encode(pendingEnvelope)
      outboundPackets = try SyncChunkCodec.makeChunks(
        payload: payload,
        maximumPacketSize: peripheral.maximumWriteValueLength(for: .withResponse)
      )
      outboundIndex = 0
      isSending = true
      status = "Syncing with Battery Board over Bluetooth…"
      writeNext(to: peripheral, characteristic: characteristic)
    } catch {
      isSending = false
      status = "Nearby sync failed: \(error.localizedDescription)"
    }
  }

  private func writeNext(to peripheral: CBPeripheral, characteristic: CBCharacteristic) {
    guard outboundIndex < outboundPackets.count else {
      isSending = false
      lastSent = .now
      status = "Synced with Battery Board over Bluetooth"
      return
    }
    peripheral.writeValue(outboundPackets[outboundIndex], for: characteristic, type: .withResponse)
  }

  private func completedWrite(
    on peripheral: CBPeripheral,
    characteristic: CBCharacteristic,
    error: Error?
  ) {
    if let error {
      isSending = false
      status = "Nearby sync failed: \(error.localizedDescription)"
      return
    }
    outboundIndex += 1
    writeNext(to: peripheral, characteristic: characteristic)
  }

  private func acceptNotification(_ data: Data) {
    do {
      guard let payload = try incomingAssembler.append(data) else { return }
      let envelope = try JSONDecoder().decode(CompanionSyncEnvelope.self, from: payload)
      guard envelope.isSupported else {
        status = "Battery Board uses an unsupported sync version"
        return
      }
      lastReceived = .now
      onEnvelope?(envelope)
      print("BATTERY_CATALOG_RECEIVED_FROM_MAC count=\(envelope.macDevices.count)")
    } catch {
      status = "Mac device list failed: \(error.localizedDescription)"
    }
  }
}

extension NearbyMacReporter: @preconcurrency CBCentralManagerDelegate {
  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    scan(using: central)
  }

  func centralManager(
    _ central: CBCentralManager,
    willRestoreState dict: [String: Any]
  ) {
    guard let peripherals = dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral],
      let peripheral = peripherals.first
    else { return }
    targetPeripheral = peripheral
    peripheral.delegate = self
    if peripheral.state == .connected {
      connected(peripheral)
    } else {
      central.connect(peripheral)
    }
  }

  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    discovered(peripheral, using: central)
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    connected(peripheral)
  }

  func centralManager(
    _ central: CBCentralManager,
    didFailToConnect peripheral: CBPeripheral,
    error: Error?
  ) {
    disconnected(using: central, error: error)
  }

  func centralManager(
    _ central: CBCentralManager,
    didDisconnectPeripheral peripheral: CBPeripheral,
    error: Error?
  ) {
    disconnected(using: central, error: error)
  }
}

extension NearbyMacReporter: @preconcurrency CBPeripheralDelegate {
  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard error == nil, let services = peripheral.services else {
      status =
        "Battery Board service discovery failed: \(error?.localizedDescription ?? "Unknown error")"
      return
    }
    for service in services where service.uuid == batteryBoardServiceUUID {
      peripheral.discoverCharacteristics([syncCharacteristicUUID], for: service)
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didDiscoverCharacteristicsFor service: CBService,
    error: Error?
  ) {
    guard error == nil,
      let characteristic = service.characteristics?.first(where: {
        $0.uuid == syncCharacteristicUUID
      })
    else {
      status = "Battery Board sync channel was not found"
      return
    }
    foundCharacteristic(characteristic, on: peripheral)
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didWriteValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    completedWrite(on: peripheral, characteristic: characteristic, error: error)
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didUpdateValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    guard error == nil, characteristic.uuid == syncCharacteristicUUID,
      let data = characteristic.value
    else {
      if let error { status = "Mac device list failed: \(error.localizedDescription)" }
      return
    }
    acceptNotification(data)
  }
}
