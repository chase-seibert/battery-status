import SwiftUI

struct ReporterContentView: View {
  @ObservedObject var store: ReporterStore
  @ObservedObject private var airPods: AirPodsBatteryProbe
  @ObservedObject private var nearbyMac: NearbyMacReporter
  @ObservedObject private var reminders: ManualReminderScheduler
  @State private var editorTarget: ManualEditorTarget?

  init(store: ReporterStore) {
    self.store = store
    airPods = store.airPodsProbe
    nearbyMac = store.nearbyMacReporter
    reminders = store.reminders
  }

  var body: some View {
    NavigationStack {
      List {
        Section("This iPhone") {
          HStack {
            Label("Battery", systemImage: "iphone")
            Spacer()
            Text(store.phone.percentage.map { "\($0)%" } ?? "Unavailable")
              .monospacedDigit()
              .fontWeight(.semibold)
          }
          LabeledContent("State", value: store.phone.stateLabel)
          LabeledContent(
            "Updated", value: store.phone.timestamp.formatted(date: .omitted, time: .shortened))
        }

        Section("Devices from Mac") {
          if store.macDevices.isEmpty {
            ContentUnavailableView(
              "Waiting for Mac",
              systemImage: "macbook.and.iphone",
              description: Text("Keep Battery Board running nearby to receive its device list.")
            )
          } else {
            ForEach(store.macDevices) { reading in
              HStack {
                Label(reading.name, systemImage: reading.deviceType.symbolName)
                Spacer()
                Text(reading.percentage.map { "\($0)%" } ?? "Unavailable")
                  .monospacedDigit()
                  .foregroundStyle(reading.level == nil ? .secondary : .primary)
              }
            }
          }
        }

        Section {
          ForEach(store.manualDevices) { device in
            Button {
              editorTarget = ManualEditorTarget(device: device)
            } label: {
              ManualDeviceRow(device: device)
            }
            .buttonStyle(.plain)
            .swipeActions(edge: .leading) {
              Button("Checked") { store.markManualDeviceChecked(device) }
                .tint(.green)
            }
            .swipeActions(edge: .trailing) {
              Button("Delete", role: .destructive) { store.deleteManualDevice(device) }
            }
          }

          Button {
            editorTarget = ManualEditorTarget(device: nil)
          } label: {
            Label("Add Device", systemImage: "plus.circle.fill")
          }
        } header: {
          Text("Manual tracking")
        } footer: {
          Text(reminders.status)
        }

        Section("Bluetooth reporting") {
          Label(nearbyMac.status, systemImage: nearbySymbol)
            .foregroundStyle(nearbyColor)
          if let lastSent = nearbyMac.lastSent {
            LabeledContent(
              "Sent to Mac",
              value: lastSent.formatted(date: .abbreviated, time: .shortened)
            )
          }

          Text(
            "Nearby sync uses Bluetooth. The devices can be on different Wi-Fi networks, and iCloud is not required."
          )
          .font(.footnote)
          .foregroundStyle(.secondary)
        }

        Section("AirPods feasibility") {
          if airPods.isScanning {
            HStack {
              ProgressView()
              Text(airPods.status)
            }
          } else {
            Label(
              airPods.status,
              systemImage: airPods.readings.isEmpty ? "airpodspro" : "battery.100percent")
          }

          ForEach(airPods.readings) { reading in
            LabeledContent(reading.name, value: "\(reading.percentage)%")
          }

          if !airPods.audioOutputs.isEmpty {
            LabeledContent(
              "Current audio route", value: airPods.audioOutputs.joined(separator: ", "))
          }

          Text(
            "The probe only uses Apple’s public audio-route and standard BLE Battery Service APIs; it does not parse private AirPods packets."
          )
          .font(.footnote)
          .foregroundStyle(.secondary)
        }
      }
      .navigationTitle("Battery Reporter")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            Task { await store.refreshAndPublish() }
          } label: {
            Label("Refresh", systemImage: "arrow.clockwise")
          }
          .disabled(nearbyMac.isSending || airPods.isScanning)
        }
      }
      .refreshable { await store.refreshAndPublish() }
      .sheet(item: $editorTarget) { target in
        ManualDeviceEditorView(device: target.device) { device in
          store.saveManualDevice(device)
        }
      }
    }
  }

  private var nearbySymbol: String {
    nearbyMac.lastSent == nil ? "desktopcomputer.and.iphone" : "checkmark.circle"
  }

  private var nearbyColor: Color {
    nearbyMac.lastSent == nil ? .primary : .green
  }
}

private struct ManualEditorTarget: Identifiable {
  let id = UUID()
  let device: ManualBatteryDevice?
}

private struct ManualDeviceRow: View {
  let device: ManualBatteryDevice

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: device.deviceType.symbolName)
        .frame(width: 24)
        .foregroundStyle(device.isOverdue() ? Color.orange : Color.accentColor)
      VStack(alignment: .leading, spacing: 3) {
        Text(device.name)
          .foregroundStyle(.primary)
        Text(dueLabel)
          .font(.caption)
          .foregroundStyle(device.isOverdue() ? .orange : .secondary)
      }
      Spacer()
      Text("\(Int((device.level * 100).rounded()))%")
        .monospacedDigit()
        .fontWeight(.semibold)
        .foregroundStyle(.primary)
    }
    .contentShape(Rectangle())
  }

  private var dueLabel: String {
    if device.isOverdue() {
      return "Check overdue"
    }
    return "Check \(device.dueAt.formatted(.relative(presentation: .named)))"
  }
}
