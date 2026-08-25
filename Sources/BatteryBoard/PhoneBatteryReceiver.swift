import BatteryCore
@preconcurrency import CoreBluetooth
import Foundation

private let batteryBoardServiceUUID = CBUUID(string: "4D8B32C0-3A94-4F5B-9FC2-5E1A8B7D0101")
private let syncCharacteristicUUID = CBUUID(string: "4D8B32C0-3A94-4F5B-9FC2-5E1A8B7D0102")

@MainActor
final class PhoneBatteryReceiver: NSObject, BatteryProvider {
  let identifier = "Nearby iPhone"

  private nonisolated(unsafe) var peripheralManager: CBPeripheralManager?
  private nonisolated(unsafe) var syncCharacteristic: CBMutableCharacteristic?
  private var latestReading: BatteryReading?
  private var incomingAssembler = SyncChunkAssembler()
  private var outboundEnvelope: CompanionSyncEnvelope?
  private var outboundPackets: [Data] = []
  private var maximumPacketSize = 182
  private var onEnvelope: ((CompanionSyncEnvelope) -> Void)?
  private var onError: ((String) -> Void)?

  func start(
    onEnvelope: @escaping (CompanionSyncEnvelope) -> Void,
    onError: @escaping (String) -> Void
  ) {
    guard peripheralManager == nil else { return }
    self.onEnvelope = onEnvelope
    self.onError = onError
    peripheralManager = CBPeripheralManager(delegate: self, queue: .main)
  }

  func devices() async throws -> [BatteryReading] {
    latestReading.map { [$0] } ?? []
  }

  func updateOutbound(_ envelope: CompanionSyncEnvelope) {
    outboundEnvelope = envelope
    queueOutboundIfPossible()
  }

  private func prepareService(using manager: CBPeripheralManager) {
    NSLog(
      "BATTERY_BOARD_BLE_STATE state=%ld authorization=%ld",
      manager.state.rawValue,
      CBManager.authorization.rawValue
    )
    guard manager.state == .poweredOn else {
      if manager.state == .unauthorized {
        onError?("Bluetooth access is disabled for Battery Board.")
      }
      return
    }

    manager.removeAllServices()
    let characteristic = CBMutableCharacteristic(
      type: syncCharacteristicUUID,
      properties: [.write, .notify],
      value: nil,
      permissions: [.writeable]
    )
    syncCharacteristic = characteristic
    let service = CBMutableService(type: batteryBoardServiceUUID, primary: true)
    service.characteristics = [characteristic]
    manager.add(service)
  }

  private func advertise(using manager: CBPeripheralManager, error: Error?) {
    if let error {
      onError?("Nearby iPhone receiver: \(error.localizedDescription)")
      return
    }
    manager.startAdvertising([
      CBAdvertisementDataServiceUUIDsKey: [batteryBoardServiceUUID],
      CBAdvertisementDataLocalNameKey: "Battery Board",
    ])
    NSLog("PHONE_BATTERY_RECEIVER advertising over Bluetooth")
  }

  private func accept(_ data: Data) -> Bool {
    do {
      guard let payload = try incomingAssembler.append(data) else { return true }
      let envelope = try JSONDecoder().decode(CompanionSyncEnvelope.self, from: payload)
      guard envelope.isSupported else {
        onError?("Nearby iPhone uses an unsupported sync version.")
        return false
      }
      if let reading = envelope.phoneBattery?.batteryReading() {
        latestReading = reading
        NSLog(
          "PHONE_BATTERY_RECEIVED level=%ld state=%@",
          reading.percentage ?? -1,
          reading.chargingState.rawValue
        )
      }
      onEnvelope?(envelope)
      return true
    } catch {
      onError?("Nearby iPhone packet: \(error.localizedDescription)")
      return false
    }
  }

  private func queueOutboundIfPossible() {
    guard let manager = peripheralManager,
      manager.state == .poweredOn,
      syncCharacteristic?.subscribedCentrals?.isEmpty == false,
      let outboundEnvelope
    else { return }

    do {
      let payload = try JSONEncoder().encode(outboundEnvelope)
      outboundPackets = try SyncChunkCodec.makeChunks(
        payload: payload,
        maximumPacketSize: maximumPacketSize
      )
      sendQueuedPackets()
    } catch {
      onError?("Could not prepare the Mac device list: \(error.localizedDescription)")
    }
  }

  private func sendQueuedPackets() {
    guard let manager = peripheralManager, let characteristic = syncCharacteristic else { return }
    while let packet = outboundPackets.first {
      guard manager.updateValue(packet, for: characteristic, onSubscribedCentrals: nil) else {
        return
      }
      outboundPackets.removeFirst()
    }
    NSLog("BATTERY_CATALOG_SENT_TO_IPHONE")
  }
}

extension PhoneBatteryReceiver: @preconcurrency CBPeripheralManagerDelegate {
  func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
    prepareService(using: peripheral)
  }

  func peripheralManager(
    _ peripheral: CBPeripheralManager,
    didAdd service: CBService,
    error: Error?
  ) {
    advertise(using: peripheral, error: error)
  }

  func peripheralManager(
    _ peripheral: CBPeripheralManager,
    didReceiveWrite requests: [CBATTRequest]
  ) {
    for request in requests {
      NSLog("BATTERY_BOARD_BLE_WRITE bytes=%ld", request.value?.count ?? 0)
      guard request.characteristic.uuid == syncCharacteristicUUID,
        let data = request.value
      else {
        peripheral.respond(to: request, withResult: .requestNotSupported)
        continue
      }
      let accepted = accept(data)
      peripheral.respond(to: request, withResult: accepted ? .success : .unlikelyError)
    }
  }

  func peripheralManager(
    _ peripheral: CBPeripheralManager,
    central: CBCentral,
    didSubscribeTo characteristic: CBCharacteristic
  ) {
    guard characteristic.uuid == syncCharacteristicUUID else { return }
    NSLog("BATTERY_BOARD_BLE_SUBSCRIBED mtu=%ld", central.maximumUpdateValueLength)
    maximumPacketSize = max(20, central.maximumUpdateValueLength)
    queueOutboundIfPossible()
  }

  func peripheralManagerIsReady(toUpdateSubscribers peripheral: CBPeripheralManager) {
    sendQueuedPackets()
  }
}
