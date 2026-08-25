import Foundation

@MainActor
public protocol BatteryProvider {
  var identifier: String { get }
  func devices() async throws -> [BatteryReading]
}

public enum BatteryProviderError: LocalizedError {
  case unavailable(String)
  case permissionDenied(String)

  public var errorDescription: String? {
    switch self {
    case .unavailable(let message), .permissionDenied(let message): message
    }
  }
}
