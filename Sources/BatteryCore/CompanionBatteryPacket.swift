import Foundation

public struct CompanionBatteryPacket: Codable, Equatable, Sendable {
  public let version: Int
  public let deviceID: String
  public let name: String
  public let level: Double
  public let chargingState: String
  public let timestamp: Date

  public init(
    version: Int = 1,
    deviceID: String,
    name: String,
    level: Double,
    chargingState: String,
    timestamp: Date
  ) {
    self.version = version
    self.deviceID = deviceID
    self.name = name
    self.level = level
    self.chargingState = chargingState
    self.timestamp = timestamp
  }

  public func batteryReading() -> BatteryReading? {
    guard version == 1, !deviceID.isEmpty, (0...1).contains(level) else { return nil }

    let state: ChargingState =
      switch chargingState {
      case "charging": .charging
      case "full": .full
      case "discharging": .discharging
      case "notCharging": .notCharging
      default: .unknown
      }

    return BatteryReading(
      deviceID: "companion-\(deviceID)",
      name: name.isEmpty ? "This iPhone" : name,
      deviceType: .phone,
      level: level,
      chargingState: state,
      timestamp: timestamp,
      source: .companion
    )
  }
}
