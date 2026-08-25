# Battery source feasibility report

Run on Chase's Mac on 2026-08-24 with `make probe`.

| Device/source | Readable? | Method | Distribution safety |
|---|---:|---|---|
| Internal Mac battery | Yes, 80% | Public `IOPowerSources` | Public API |
| Chase’s Magic Keyboard #2 | Yes, 66% | I/O Registry HID property | Works in personal unsandboxed build; App Store review TBD |
| Chase’s Magic Mouse #2 | Yes, 79% | I/O Registry HID property | Works in personal unsandboxed build; App Store review TBD |
| Standard BLE Battery Service | No device responded during scan | CoreBluetooth service `180F`, characteristic `2A19` | Public API with user permission |
| Magic Trackpad | Not connected/tested | I/O Registry/HID candidate | TBD |
| AirPods charging case | Yes, device identity only; percentage unavailable | USB I/O Registry | Works in personal unsandboxed build; App Store review TBD |
| iPhone battery (from iOS companion) | Yes, 85% charging in live test | Public `UIDevice` monitoring plus a private BLE service | Public APIs; nearby-only and requires Bluetooth permission |
| AirPods battery (from iOS companion) | No percentage through tested public APIs | `AVAudioSession` route plus CoreBluetooth Battery Service probe | Public APIs, but AirPods do not expose a usable battery value there |
| Travel battery | Not connected/tested | IOPowerSources, USB/HID, then BLE | TBD |

The tested Apple accessories meet the important Phase 0 criterion: percentage plus a stable, privacy-preserving device ID. The app hashes the available hardware identifier and does not expose the raw value.

The connected AirPods charging case exposes its product name and stable serial number over USB, but no documented battery percentage property. Battery Board therefore displays it as **AirPods Case — Unavailable** instead of inventing a current charge level.

Battery Reporter was then installed and run on Chase's iPhone 17 Pro. After Bluetooth permission was granted, the live result was `standardBatteryValues=none`; the active public audio route was `Speaker`. Apple documents phone battery level/state on `UIDevice`, while its public audio-port description exposes route attributes such as name, type, UID, and channels—not accessory battery percentage. The responsible product conclusion is that a third-party iOS app can read the iPhone battery, but cannot obtain AirPods or case percentage through the public APIs tested. Parsing undocumented Apple BLE payloads is intentionally out of scope.

The physical CloudKit attempt first failed to fetch container configuration and later returned `CKErrorDomain` code 15 (server rejected request). Because iCloud sync is disabled on the Mac, the companion no longer uses CloudKit. Low-level Network framework discovery ended in a defunct connection on the split-network setup, and Multipeer Connectivity published the Mac service but did not surface it to the iPhone. Battery Board and Battery Reporter therefore use a private Bluetooth Low Energy service that is independent of Wi-Fi and iCloud.

The final BLE path was verified live on the physical devices: Battery Reporter discovered and connected to Battery Board, wrote the iPhone's 85% charging packet, and received the Mac's success response. Battery Board issues that response only after the packet decodes, validates, and is merged into the displayed device store.

An unobserved device is deliberately reported as untested rather than unsupported. To test the travel battery, connect it and run `make probe`; if none of the four source classes reports a level, classify it as “supported manually, automatic percentage unavailable” as directed by the product plan.
