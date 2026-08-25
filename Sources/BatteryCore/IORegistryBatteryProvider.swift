import Foundation
import IOKit

public struct IORegistryBatteryProvider: BatteryProvider {
  public let identifier = "io-registry"

  private static let registryClasses = [
    "IOHIDDevice",
    "AppleDeviceManagementHIDEventService",
    "IOUSBHostDevice",
    "IOUPSDevice",
  ]

  private static let levelKeys = [
    "BatteryPercent",
    "BatteryPercentage",
    "BatteryLevel",
    "AppleDeviceManagementBatteryLevel",
    "BatteryCurrentCapacity",
    "CurrentCapacity",
  ]

  public init() {}

  public func devices() async throws -> [BatteryReading] {
    var allReadings: [BatteryReading] = []
    for registryClass in Self.registryClasses {
      allReadings.append(contentsOf: readings(for: registryClass))
    }

    return Dictionary(grouping: allReadings, by: \.deviceID)
      .compactMap { _, values in values.max { ($0.level ?? -1) < ($1.level ?? -1) } }
  }

  private func readings(for registryClass: String) -> [BatteryReading] {
    guard let matching = IOServiceMatching(registryClass) else { return [] }
    var iterator: io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS
    else {
      return []
    }
    defer { IOObjectRelease(iterator) }

    var results: [BatteryReading] = []
    while case let service = IOIteratorNext(iterator), service != 0 {
      defer { IOObjectRelease(service) }
      guard let properties = properties(for: service) else { continue }

      let rawName = deviceName(in: properties, fallback: registryClass)
      let level = batteryLevel(in: properties)
      guard level != nil || isRecognizedBatteryDevice(name: rawName, properties: properties) else {
        continue
      }

      let name = DeviceClassification.displayName(for: rawName)
      let hardwareIdentifier = stableHardwareIdentifier(in: properties, fallback: rawName)
      results.append(
        BatteryReading(
          deviceID: DeviceClassification.stableID(
            provider: identifier,
            hardwareIdentifier: hardwareIdentifier
          ),
          name: name,
          deviceType: DeviceClassification.type(for: name),
          level: level,
          chargingState: chargingState(in: properties, level: level),
          timestamp: .now,
          source: .ioRegistry
        )
      )
    }
    return results
  }

  private func properties(for service: io_registry_entry_t) -> [String: Any]? {
    var unmanaged: Unmanaged<CFMutableDictionary>?
    guard
      IORegistryEntryCreateCFProperties(service, &unmanaged, kCFAllocatorDefault, 0)
        == KERN_SUCCESS
    else { return nil }
    return unmanaged?.takeRetainedValue() as? [String: Any]
  }

  private func batteryLevel(in properties: [String: Any]) -> Double? {
    for key in Self.levelKeys {
      guard let value = number(properties[key]) else { continue }
      if value <= 1 { return value }
      if value <= 100 { return value / 100 }
    }
    return nil
  }

  private func chargingState(in properties: [String: Any], level: Double?) -> ChargingState {
    guard let level else { return .unknown }
    let chargingKeys = ["IsCharging", "Charging", "BatteryIsCharging"]
    for key in chargingKeys {
      if let value = properties[key] as? Bool {
        return value ? .charging : (level == 1 ? .full : .discharging)
      }
      if let value = number(properties[key]) {
        return value != 0 ? .charging : (level == 1 ? .full : .discharging)
      }
    }
    return level == 1 ? .full : .unknown
  }

  private func deviceName(in properties: [String: Any], fallback: String) -> String {
    let keys = ["Product", "ProductName", "DeviceName", "Name", "USB Product Name"]
    for key in keys {
      if let value = properties[key] as? String, !value.isEmpty { return value }
    }
    return fallback
  }

  private func stableHardwareIdentifier(in properties: [String: Any], fallback: String) -> String {
    let keys = [
      "SerialNumber", "Serial Number", "kUSBSerialNumberString", "USB Serial Number",
      "DeviceAddress", "LocationID", "locationID", "ProductID", "idProduct",
    ]
    for key in keys {
      if let value = properties[key] as? String, !value.isEmpty { return value }
      if let value = properties[key] as? NSNumber { return "\(key):\(value)" }
    }
    return fallback
  }

  private func isRecognizedBatteryDevice(name: String, properties: [String: Any]) -> Bool {
    DeviceClassification.isRecognizedBatteryDevice(
      name: name,
      hasBattery: properties["HasBattery"] as? Bool == true
    )
  }

  private func number(_ value: Any?) -> Double? {
    if let number = value as? NSNumber { return number.doubleValue }
    if let value = value as? Double { return value }
    if let value = value as? Int { return Double(value) }
    if let value = value as? String { return Double(value) }
    return nil
  }
}
