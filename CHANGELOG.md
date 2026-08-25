# Changelog

## 2026-08-25

- Signed Mac development builds with a stable Apple Development identity so Bluetooth permission persists across rebuilds.
- Added manually tracked batteries with configurable check frequencies, last-check timestamps, deletion tombstones, and persistence on Mac and iPhone.
- Added the iPhone-first add/update/delete workflow and overdue local notifications for manual devices.
- Upgraded the nearby BLE protocol to chunked, two-way catalog sync so Battery Reporter receives Mac devices and Battery Board receives manual items.
- Added iOS Bluetooth-central background mode, central restoration, and best-effort periodic catalog publishing.
- Fixed the menu-bar popover's device list collapsing to zero height even though the shared device store was populated.

## 2026-08-24

- Added the native Battery Reporter iOS companion with iPhone battery monitoring, direct peer-to-peer Mac reporting, background-refresh scheduling, and simulator/device build workflows.
- Added an always-on Bluetooth Low Energy receiver to Battery Board so nearby iPhone readings appear without iCloud or matching Wi-Fi networks.
- Replaced both low-level Network framework and Multipeer discovery after neither found the iPhone/Mac peer on the split-network setup.
- Verified the BLE companion path end to end with an 85% charging packet and a successful Mac acknowledgement; reconnects resend the latest snapshot automatically.
- Removed the CloudKit runtime path after the provisioned container returned server-rejected-request errors.
- Added an on-device public-API AirPods probe; connected AirPods exposed neither a standard BLE Battery Service value nor a battery property on the public audio route.
- Added a generated iOS app icon and an explicit Simulator preview mode.
- Renamed the internal power source to “This Mac.”
- Added connected AirPods case discovery even when its automatic percentage is unavailable.
- Fixed text scaling so table values, captions, and layouts resize without percentage ellipses.
- Created the native Battery Board menu-bar app and full device window.
- Added Mac power-source, I/O Registry HID/USB, and BLE Battery Service collectors.
- Added the BatteryProbe feasibility harness, freshness modeling, tests, settings, and app packaging.
