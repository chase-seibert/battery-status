import Foundation

public enum DeviceType: String, Codable, CaseIterable, Sendable {
  case computer
  case keyboard
  case mouse
  case trackpad
  case headphones
  case phone
  case watch
  case tablet
  case remote
  case powerBank
  case ups
  case accessory

  public var symbolName: String {
    switch self {
    case .computer: "laptopcomputer"
    case .keyboard: "keyboard"
    case .mouse: "computermouse"
    case .trackpad: "rectangle.and.hand.point.up.left"
    case .headphones: "headphones"
    case .phone: "iphone"
    case .watch: "applewatch"
    case .tablet: "ipad"
    case .remote: "av.remote"
    case .powerBank: "battery.100percent"
    case .ups: "powerplug"
    case .accessory: "sensor"
    }
  }
}

public enum ChargingState: String, Codable, Sendable {
  case charging
  case discharging
  case full
  case notCharging
  case unknown
}

public enum BatterySource: String, Codable, Sendable {
  case powerSources = "Mac power source"
  case ioRegistry = "I/O Registry"
  case bluetooth = "Bluetooth LE"
  case companion = "iPhone companion"
  case cloudKit = "CloudKit"
  case manual = "Manual"
}

public struct BatteryReading: Identifiable, Codable, Hashable, Sendable {
  public let deviceID: String
  public let name: String
  public let deviceType: DeviceType
  public let level: Double?
  public let chargingState: ChargingState
  public let timestamp: Date
  public let source: BatterySource

  public var id: String { deviceID }

  public init(
    deviceID: String,
    name: String,
    deviceType: DeviceType,
    level: Double?,
    chargingState: ChargingState,
    timestamp: Date,
    source: BatterySource
  ) {
    self.deviceID = deviceID
    self.name = name
    self.deviceType = deviceType
    self.level = level.map { min(max($0, 0), 1) }
    self.chargingState = chargingState
    self.timestamp = timestamp
    self.source = source
  }

  public var percentage: Int? {
    level.map { Int(($0 * 100).rounded()) }
  }

  public func urgency(threshold: Double = 0.2, now: Date = .now) -> DeviceUrgency {
    guard freshness(now: now) != .unavailable, let level else { return .unavailable }
    if level <= 0.1, chargingState != .charging { return .critical }
    if level < threshold, chargingState != .charging { return .low }
    return .normal
  }

  public func freshness(now: Date = .now) -> ReadingFreshness {
    guard level != nil else { return .unavailable }
    let age = max(0, now.timeIntervalSince(timestamp))
    switch age {
    case ..<60: return .now
    case ..<3_600: return .minutes(max(1, Int(age / 60)))
    case ..<86_400: return .hours(max(1, Int(age / 3_600)))
    case ..<172_800: return .yesterday
    default: return .stale
    }
  }
}

public enum DeviceUrgency: Int, Comparable, Sendable {
  case critical = 0
  case low = 1
  case normal = 2
  case unavailable = 3

  public static func < (lhs: DeviceUrgency, rhs: DeviceUrgency) -> Bool {
    lhs.rawValue < rhs.rawValue
  }
}

public enum ReadingFreshness: Equatable, Sendable {
  case now
  case minutes(Int)
  case hours(Int)
  case yesterday
  case stale
  case unavailable

  public var label: String {
    switch self {
    case .now: "Now"
    case .minutes(let value): "\(value)m"
    case .hours(let value): "\(value)h"
    case .yesterday: "Yesterday"
    case .stale: "Stale"
    case .unavailable: "Unavailable"
    }
  }
}
