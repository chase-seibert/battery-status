import BatteryCore
import Foundation

@main
enum BatteryProbe {
  @MainActor
  static func main() async {
    print("BatteryProbe — \(Date.now.formatted(date: .abbreviated, time: .standard))")
    print("Scanning public power sources, I/O Registry HID/USB, and BLE Battery Service…\n")

    let providers: [any BatteryProvider] = [
      SystemBatteryProvider(),
      IORegistryBatteryProvider(),
      BluetoothBatteryProvider(),
    ]

    for provider in providers {
      print("[\(provider.identifier)]")
      do {
        let readings = try await provider.devices()
        if readings.isEmpty {
          print("  No readable batteries found")
        } else {
          for reading in readings {
            let level = reading.percentage.map { "\($0)%" } ?? "--"
            print("  \(reading.name): \(level), \(reading.chargingState.rawValue)")
            print("    id: \(reading.deviceID)")
            print("    source: \(reading.source.rawValue), freshness: \(reading.freshness().label)")
          }
        }
      } catch {
        print("  Unavailable: \(error.localizedDescription)")
      }
      print("")
    }

    print(
      "Interpretation: a listed percentage has a viable automatic route. An unlisted connected device"
    )
    print(
      "should be classified as supported manually, automatic percentage unavailable, until a stable property is found."
    )
  }
}
