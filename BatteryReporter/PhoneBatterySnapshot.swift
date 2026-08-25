import Foundation
import UIKit

struct PhoneBatterySnapshot: Equatable {
  let deviceID: String
  let name: String
  let level: Double?
  let state: UIDevice.BatteryState
  let timestamp: Date

  var percentage: Int? {
    level.map { Int(($0 * 100).rounded()) }
  }

  var stateLabel: String {
    switch state {
    case .charging: "Charging"
    case .full: "Fully charged"
    case .unplugged: "On battery"
    case .unknown: "Unknown"
    @unknown default: "Unknown"
    }
  }

  var wireChargingState: String {
    switch state {
    case .charging: "charging"
    case .full: "full"
    case .unplugged: "discharging"
    case .unknown: "unknown"
    @unknown default: "unknown"
    }
  }

  @MainActor
  static func current(device: UIDevice = .current) -> PhoneBatterySnapshot {
    let value = Double(device.batteryLevel)
    return PhoneBatterySnapshot(
      deviceID: device.identifierForVendor?.uuidString ?? "unknown-ios-device",
      name: "This iPhone",
      level: value >= 0 ? min(max(value, 0), 1) : nil,
      state: device.batteryState,
      timestamp: .now
    )
  }
}
