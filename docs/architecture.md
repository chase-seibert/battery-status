# Architecture

Battery Board is a Swift 6 package with three macOS targets:

- `BatteryCore` owns the canonical reading model, freshness/urgency rules, and collectors.
- `BatteryProbe` runs the collectors and emits a feasibility-oriented report.
- `BatteryBoard` owns the main-actor store, menu-bar UI, device window, commands, and settings.

`BatteryReporter.xcodeproj` adds a separate SwiftUI iOS application. Its main-actor store enables `UIDevice` battery monitoring and creates a canonical latest-known snapshot. A CoreBluetooth central discovers Battery Board's private BLE service and exchanges versioned, chunked JSON catalogs through a write-and-notify sync characteristic.

Battery Board starts a CoreBluetooth peripheral from the always-present menu-bar label, advertises the private service, decodes and validates writes in `BatteryCore`, and merges accepted readings into the same urgency-sorted device model as local hardware. The Mac notifies the subscribed iPhone with its current device catalog. The link is independent of infrastructure Wi-Fi and iCloud.

Manual devices are local-first Codable records persisted in `UserDefaults` on both platforms. Each record includes a stable ID, battery level, device type, check interval, last-check time, modification time, and deletion tombstone. Two-way merges use latest-modification-wins semantics; tombstones prevent a deleted item from reappearing after an offline peer reconnects. The iPhone also persists the Mac's last-known catalog for offline display and schedules one local notification per active record at its next due date.

The reporter also contains a deliberately narrow AirPods feasibility probe. It inspects the current `AVAudioSession` route and scans/retrieves peripherals exposing the Bluetooth SIG Battery Service (`180F`) and Battery Level characteristic (`2A19`). It does not parse Apple-private advertisements or packets.

Collectors conform to `BatteryProvider` and return canonical `BatteryReading` values. The store merges duplicate device IDs by preferring newer, more complete readings, then sorts the UI by urgency. Hardware identifiers are hashed before becoming model IDs; raw serials are not displayed.

The Mac app refreshes stable local sources at launch and on a conservative timer. BLE scanning is explicit because scanning consumes energy and may prompt for Bluetooth permission. Mac readings live in memory in this milestone; SwiftData history starts in the later history phase.

The direct link is intentionally nearby-only. iOS declares Bluetooth central background support and central state restoration, while `BGAppRefreshTask` asks for periodic refresh opportunities. iOS still decides when background execution happens. Local check notifications are scheduled with the system and do not depend on a background sync running at the due time. Remote-from-anywhere delivery would require a separate relay service.
