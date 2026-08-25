import AppKit
import BatteryCore
import SwiftUI

struct MenuBarContentView: View {
  @ObservedObject var store: DeviceStore
  @Environment(\.openWindow) private var openWindow
  @AppStorage("lowBatteryThreshold") private var lowBatteryThreshold = 0.2
  @AppStorage(TextScale.key) private var textScale = 1.0

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("Battery Board")
          .font(BatteryTypography.headline(scale: textScale))
        Spacer()
        if store.isRefreshing {
          ProgressView()
            .controlSize(.small)
        } else {
          Button {
            Task { await store.refresh() }
          } label: {
            Image(systemName: "arrow.clockwise")
          }
          .buttonStyle(.borderless)
          .help("Refresh Batteries (⌘R)")
        }
      }
      .padding(12)

      Divider()

      if store.devices.isEmpty && !store.isRefreshing {
        ContentUnavailableView(
          "No Batteries Found",
          systemImage: "battery.0percent",
          description: Text("Connect an accessory or scan Bluetooth.")
        )
        .frame(width: 360, height: 180)
      } else {
        ScrollView {
          LazyVStack(spacing: 0) {
            ForEach(store.sortedDevices(lowThreshold: lowBatteryThreshold)) { reading in
              DeviceMenuRow(
                reading: reading,
                lowThreshold: lowBatteryThreshold,
                textScale: textScale
              )
              Divider().padding(.leading, 42)
            }
          }
        }
        .frame(width: contentWidth, height: deviceListHeight)
      }

      if let error = store.errorMessage {
        Label(error, systemImage: "exclamationmark.triangle")
          .font(BatteryTypography.caption(scale: textScale))
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, 12)
          .padding(.vertical, 8)
      }

      Divider()
      HStack {
        Button("Show All Devices…") {
          openWindow(id: "devices")
          NSApp.activate(ignoringOtherApps: true)
        }
        Spacer()
        Menu {
          Button("Scan Bluetooth") { Task { await store.scanBluetooth() } }
          SettingsLink { Text("Settings…") }
          Divider()
          Button("Quit Battery Board") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
        } label: {
          Image(systemName: "ellipsis.circle")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
      }
      .padding(10)
    }
    .frame(width: contentWidth)
  }

  private var contentWidth: Double {
    360 + 120 * max(0, textScale - 1)
  }

  private var deviceListHeight: Double {
    min(420, Double(store.devices.count) * 58 * max(1, textScale))
  }
}

private struct DeviceMenuRow: View {
  let reading: BatteryReading
  let lowThreshold: Double
  let textScale: Double

  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: reading.deviceType.symbolName)
        .frame(width: 20)
        .foregroundStyle(iconColor)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(reading.name)
          .font(BatteryTypography.body(scale: textScale))
          .lineLimit(1)
        Text(stateLabel)
          .font(BatteryTypography.caption(scale: textScale))
          .foregroundStyle(.secondary)
      }
      Spacer(minLength: 12)
      VStack(alignment: .trailing, spacing: 2) {
        Text(reading.percentage.map { "\($0)%" } ?? "--")
          .font(BatteryTypography.body(scale: textScale))
          .monospacedDigit()
          .fontWeight(reading.urgency(threshold: lowThreshold) <= .low ? .semibold : .regular)
        Text(reading.freshness().label)
          .font(BatteryTypography.caption(scale: textScale))
          .foregroundStyle(.secondary)
      }
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 9)
    .contextMenu {
      Button("Copy Battery Summary") {
        let level = reading.percentage.map { "\($0)%" } ?? "unavailable"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(
          "\(reading.name): \(level), \(reading.freshness().label)",
          forType: .string
        )
      }
    }
    .accessibilityElement(children: .combine)
  }

  private var stateLabel: String {
    switch reading.chargingState {
    case .charging: "Charging"
    case .full: "Fully charged"
    case .discharging: "On battery"
    case .notCharging: "Not charging"
    case .unknown: reading.source.rawValue
    }
  }

  private var iconColor: Color {
    switch reading.urgency(threshold: lowThreshold) {
    case .critical: .red
    case .low: .orange
    case .normal: reading.chargingState == .charging ? .green : .primary
    case .unavailable: .secondary
    }
  }
}
