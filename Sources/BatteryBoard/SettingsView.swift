import SwiftUI

struct SettingsView: View {
  @AppStorage("lowBatteryThreshold") private var lowBatteryThreshold = 0.2
  @AppStorage(TextScale.key) private var textScale = 1.0

  var body: some View {
    Form {
      Section("Alerts") {
        HStack {
          Text("Low battery threshold")
          Spacer()
          Picker("Low battery threshold", selection: $lowBatteryThreshold) {
            Text("10%").tag(0.10)
            Text("15%").tag(0.15)
            Text("20%").tag(0.20)
            Text("25%").tag(0.25)
            Text("30%").tag(0.30)
          }
          .labelsHidden()
          .frame(width: 90)
        }
        Text("The menu-bar badge counts devices below this level. Critical means 10% or less.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }

      Section("Appearance") {
        HStack {
          Text("Text size")
          Slider(value: $textScale, in: TextScale.range, step: 0.1)
          Text("\(Int((textScale * 100).rounded()))%")
            .monospacedDigit()
            .frame(width: 44, alignment: .trailing)
          Button("Reset") { TextScale.reset() }
        }
        Text("Use ⌘+, ⌘−, and ⌘0 from any Battery Board window.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
    }
    .formStyle(.grouped)
    .padding()
    .frame(width: 460)
  }
}
