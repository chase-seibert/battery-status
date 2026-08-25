import AppKit
import BatteryCore
import SwiftUI

@main
struct BatteryBoardApp: App {
  @StateObject private var store = DeviceStore()
  @AppStorage("lowBatteryThreshold") private var lowBatteryThreshold = 0.2

  var body: some Scene {
    MenuBarExtra {
      MenuBarContentView(store: store)
        .task { await store.start() }
    } label: {
      HStack(spacing: 2) {
        Image(systemName: "battery.100percent")
        if let badge = store.badge(lowThreshold: lowBatteryThreshold) {
          Text(badge)
        }
      }
      .accessibilityLabel(statusAccessibilityLabel)
      .task { await store.start() }
    }
    .menuBarExtraStyle(.window)

    WindowGroup("Battery Board", id: "devices") {
      DeviceWindowView(store: store)
        .task { await store.start() }
        .onReceive(NotificationCenter.default.publisher(for: .batteryBoardRefresh)) { _ in
          Task { await store.refresh() }
        }
    }
    .defaultSize(width: 760, height: 460)
    .windowResizability(.contentMinSize)
    .commands {
      BatteryBoardCommands()
    }

    Settings {
      SettingsView()
    }
  }

  private var statusAccessibilityLabel: String {
    guard let badge = store.badge(lowThreshold: lowBatteryThreshold) else {
      return "Battery Board, all available devices are okay"
    }
    return badge == "!"
      ? "Battery Board, a device is critical" : "Battery Board, \(badge) devices are low"
  }
}

struct BatteryBoardCommands: Commands {
  var body: some Commands {
    CommandGroup(after: .toolbar) {
      Button("Refresh Batteries") {
        NotificationCenter.default.post(name: .batteryBoardRefresh, object: nil)
      }
      .keyboardShortcut("r", modifiers: .command)
    }

    CommandMenu("Text Size") {
      Button("Increase Text Size") { TextScale.increase() }
        .keyboardShortcut("+", modifiers: .command)
      Button("Decrease Text Size") { TextScale.decrease() }
        .keyboardShortcut("-", modifiers: .command)
      Divider()
      Button("Actual Size") { TextScale.reset() }
        .keyboardShortcut("0", modifiers: .command)
    }

  }
}

enum TextScale {
  static let key = "textScale"
  static let range = 0.8...1.5

  static func increase() { update(by: 0.1) }
  static func decrease() { update(by: -0.1) }
  static func reset() { UserDefaults.standard.set(1.0, forKey: key) }

  private static func update(by amount: Double) {
    let current = UserDefaults.standard.object(forKey: key) as? Double ?? 1
    UserDefaults.standard.set(
      min(max(current + amount, range.lowerBound), range.upperBound), forKey: key)
  }
}
