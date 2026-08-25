import BatteryCore
import SwiftUI

struct DeviceWindowView: View {
  @ObservedObject var store: DeviceStore
  @AppStorage("lowBatteryThreshold") private var lowBatteryThreshold = 0.2
  @AppStorage(TextScale.key) private var textScale = 1.0

  var body: some View {
    VStack(spacing: 0) {
      Table(store.sortedDevices(lowThreshold: lowBatteryThreshold)) {
        TableColumn("Device") { reading in
          Label(reading.name, systemImage: reading.deviceType.symbolName)
            .font(BatteryTypography.body(scale: textScale))
        }
        .width(min: 200, ideal: 260)

        TableColumn("Battery") { reading in
          HStack(spacing: 8) {
            ProgressView(value: reading.level ?? 0)
              .tint(color(for: reading))
              .frame(width: 80)
            Text(reading.percentage.map { "\($0)%" } ?? "--")
              .font(BatteryTypography.body(scale: textScale))
              .monospacedDigit()
              .fixedSize(horizontal: true, vertical: false)
          }
        }
        .width(min: 150, ideal: 170)

        TableColumn("State") { reading in
          Text(chargingLabel(for: reading.chargingState))
            .font(BatteryTypography.body(scale: textScale))
        }
        .width(min: 100, ideal: 120)

        TableColumn("Updated") { reading in
          Text(reading.freshness().label)
            .font(BatteryTypography.body(scale: textScale))
            .foregroundStyle(reading.freshness() == .stale ? .orange : .secondary)
        }
        .width(min: 90, ideal: 100)

        TableColumn("Source") { reading in
          Text(reading.source.rawValue)
            .font(BatteryTypography.body(scale: textScale))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: true, vertical: false)
        }
        .width(min: 150, ideal: 180)
      }
      .overlay {
        if store.devices.isEmpty && !store.isRefreshing {
          ContentUnavailableView(
            "No Batteries Found",
            systemImage: "battery.0percent",
            description: Text(
              "Battery Board will show the Mac and readable connected accessories here.")
          )
        }
      }

      if let error = store.errorMessage {
        Label(error, systemImage: "exclamationmark.triangle")
          .font(BatteryTypography.caption(scale: textScale))
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(8)
          .background(.bar)
      }
    }
    .frame(minWidth: 700 + 200 * max(0, textScale - 1), minHeight: 320)
    .toolbar {
      ToolbarItemGroup {
        Button {
          Task { await store.refresh() }
        } label: {
          Label("Refresh", systemImage: "arrow.clockwise")
        }
        .disabled(store.isRefreshing)
        .help("Refresh Batteries (⌘R)")

        Button {
          Task { await store.scanBluetooth() }
        } label: {
          Label("Scan Bluetooth", systemImage: "antenna.radiowaves.left.and.right")
        }
        .disabled(store.isRefreshing)
      }
    }
    .navigationTitle("Battery Board")
  }

  private func color(for reading: BatteryReading) -> Color {
    switch reading.urgency(threshold: lowBatteryThreshold) {
    case .critical: .red
    case .low: .orange
    case .normal: reading.chargingState == .charging ? .green : .accentColor
    case .unavailable: .secondary
    }
  }

  private func chargingLabel(for state: ChargingState) -> String {
    switch state {
    case .charging: "Charging"
    case .discharging: "On battery"
    case .full: "Full"
    case .notCharging: "Not charging"
    case .unknown: "Unknown"
    }
  }
}
