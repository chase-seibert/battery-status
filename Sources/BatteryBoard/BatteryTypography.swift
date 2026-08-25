import SwiftUI

enum BatteryTypography {
  static func body(scale: Double) -> Font {
    .system(size: 13 * scale)
  }

  static func caption(scale: Double) -> Font {
    .system(size: 11 * scale)
  }

  static func headline(scale: Double) -> Font {
    .system(size: 13 * scale, weight: .semibold)
  }
}
