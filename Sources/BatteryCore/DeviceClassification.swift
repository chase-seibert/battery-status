import CryptoKit
import Foundation

enum DeviceClassification {
  static func displayName(for rawName: String) -> String {
    let normalized = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowercase = normalized.lowercased()
    if lowercase.hasPrefix("internalbattery") || lowercase == "mac battery" {
      return "This Mac"
    }
    if lowercase == "airpods charging case" {
      return "AirPods Case"
    }
    return normalized
  }

  static func type(for name: String) -> DeviceType {
    let value = name.lowercased()
    if value.contains("keyboard") { return .keyboard }
    if value.contains("mouse") { return .mouse }
    if value.contains("trackpad") { return .trackpad }
    if value.contains("airpods") || value.contains("headphone") || value.contains("beats") {
      return .headphones
    }
    if value.contains("iphone") || value.contains("phone") { return .phone }
    if value.contains("watch") { return .watch }
    if value.contains("ipad") || value.contains("tablet") { return .tablet }
    if value.contains("remote") { return .remote }
    if value.contains("ups") { return .ups }
    if value.contains("battery") || value.contains("power bank") { return .powerBank }
    if value.contains("macbook") || value.contains("internalbattery") { return .computer }
    return .accessory
  }

  static func stableID(provider: String, hardwareIdentifier: String) -> String {
    let digest = SHA256.hash(data: Data("\(provider):\(hardwareIdentifier)".utf8))
    return provider + ":" + digest.prefix(8).map { String(format: "%02x", $0) }.joined()
  }

  static func isRecognizedBatteryDevice(name: String, hasBattery: Bool) -> Bool {
    if hasBattery { return true }
    let value = name.lowercased()
    return value.contains("airpods") && value.contains("case")
      || value.contains("power bank")
      || value.contains("ups")
  }
}
