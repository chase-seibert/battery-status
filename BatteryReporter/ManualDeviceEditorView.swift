import SwiftUI

struct ManualDeviceEditorView: View {
  @Environment(\.dismiss) private var dismiss

  let original: ManualBatteryDevice?
  let onSave: (ManualBatteryDevice) -> Void

  @State private var name: String
  @State private var deviceType: DeviceType
  @State private var percentage: Double
  @State private var checkIntervalDays: Int

  init(device: ManualBatteryDevice?, onSave: @escaping (ManualBatteryDevice) -> Void) {
    original = device
    self.onSave = onSave
    _name = State(initialValue: device?.name ?? "")
    _deviceType = State(initialValue: device?.deviceType ?? .remote)
    _percentage = State(initialValue: (device?.level ?? 1) * 100)
    _checkIntervalDays = State(initialValue: device?.checkIntervalDays ?? 30)
  }

  var body: some View {
    NavigationStack {
      Form {
        Section("Device") {
          TextField("Name", text: $name)
            .textInputAutocapitalization(.words)

          Picker("Type", selection: $deviceType) {
            ForEach(DeviceType.allCases, id: \.self) { type in
              Label(label(for: type), systemImage: type.symbolName)
                .tag(type)
            }
          }
        }

        Section("Battery level") {
          HStack {
            Slider(value: $percentage, in: 0...100, step: 1)
            Text("\(Int(percentage))%")
              .monospacedDigit()
              .frame(width: 48, alignment: .trailing)
          }
        }

        Section("Check reminder") {
          Stepper(value: $checkIntervalDays, in: 1...365) {
            LabeledContent(
              "Frequency",
              value: "Every \(checkIntervalDays) day\(checkIntervalDays == 1 ? "" : "s")"
            )
          }
          Text("Saving records today as the last time you checked this battery.")
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
      }
      .navigationTitle(original == nil ? "Add Device" : "Update Device")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") {
            let now = Date.now
            onSave(
              ManualBatteryDevice(
                id: original?.id ?? UUID().uuidString,
                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                deviceType: deviceType,
                level: percentage / 100,
                checkIntervalDays: checkIntervalDays,
                lastCheckedAt: now,
                modifiedAt: now
              )
            )
            dismiss()
          }
          .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
    }
  }

  private func label(for type: DeviceType) -> String {
    switch type {
    case .computer: "Computer"
    case .keyboard: "Keyboard"
    case .mouse: "Mouse"
    case .trackpad: "Trackpad"
    case .headphones: "Headphones"
    case .phone: "Phone"
    case .watch: "Watch"
    case .tablet: "Tablet"
    case .remote: "Remote"
    case .powerBank: "Power Bank"
    case .ups: "UPS"
    case .accessory: "Accessory"
    }
  }
}
