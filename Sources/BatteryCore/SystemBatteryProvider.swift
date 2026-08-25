import Foundation
import IOKit.ps

public struct SystemBatteryProvider: BatteryProvider {
  public let identifier = "power-sources"

  public init() {}

  public func devices() async throws -> [BatteryReading] {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
      let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
    else {
      throw BatteryProviderError.unavailable("IOPowerSources did not return a source list.")
    }

    return sources.compactMap { source in
      guard
        let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue()
          as? [String: Any]
      else { return nil }

      let rawName = description[kIOPSNameKey] as? String ?? "Mac Battery"
      let name = DeviceClassification.displayName(for: rawName)
      let current = Self.number(description[kIOPSCurrentCapacityKey])
      let maximum = Self.number(description[kIOPSMaxCapacityKey]) ?? 100
      let level = current.map { maximum > 0 ? $0 / maximum : 0 }
      let isCharging = description[kIOPSIsChargingKey] as? Bool ?? false
      let state = description[kIOPSPowerSourceStateKey] as? String
      let chargingState: ChargingState
      if isCharging {
        chargingState = .charging
      } else if level == 1 {
        chargingState = .full
      } else if state == kIOPSBatteryPowerValue {
        chargingState = .discharging
      } else {
        chargingState = .notCharging
      }

      let hardwareID = (description[kIOPSHardwareSerialNumberKey] as? String) ?? rawName
      return BatteryReading(
        deviceID: DeviceClassification.stableID(
          provider: identifier,
          hardwareIdentifier: hardwareID
        ),
        name: name,
        deviceType: .computer,
        level: level,
        chargingState: chargingState,
        timestamp: .now,
        source: .powerSources
      )
    }
  }

  private static func number(_ value: Any?) -> Double? {
    if let number = value as? NSNumber { return number.doubleValue }
    if let value = value as? Double { return value }
    if let value = value as? Int { return Double(value) }
    return nil
  }
}
