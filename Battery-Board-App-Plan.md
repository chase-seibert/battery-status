# Battery Board: macOS App Plan

## Product goal

A native macOS menu-bar app that answers one question:

> **What in my household needs charging?**

It should aggregate everything it can discover automatically, tolerate devices that only report occasionally, and clearly distinguish **current**, **stale**, and **unavailable** battery information.

Working name: **Battery Board**.

## Architecture

```text
┌─────────────────────────────────────────┐
│              Battery Board              │
│              macOS app                  │
│                                         │
│  Collectors                             │
│  ├─ Mac battery                         │
│  ├─ Magic Keyboard / Mouse / Trackpad   │
│  ├─ Bluetooth devices                   │
│  ├─ USB / UPS devices                   │
│  └─ Cloud-reported devices              │
│                                         │
│  Device Store                           │
│  ├─ latest battery state                │
│  ├─ historical readings                 │
│  ├─ owner                               │
│  └─ freshness                           │
│                                         │
│  UI                                     │
│  ├─ menu bar                            │
│  ├─ full device window                  │
│  └─ notifications                       │
└───────────────────▲─────────────────────┘
                    │ CloudKit
         ┌──────────┼──────────┐
         │          │          │
      iPhone     Watch      Apple TV
      reporter   reporter    reporter
```

Use **Swift 6 + SwiftUI**, with AppKit only where SwiftUI becomes annoying.

## Phase 0: Feasibility harness

Do this before building the actual app.

Create a small macOS executable called `BatteryProbe` that dumps every battery source it can find.

### 1. MacBook battery

Use Apple's public `IOPowerSources` APIs.

Capture:

```text
name
percentage
charging
power source
time remaining
```

**Confidence: 100%**

### 2. Magic Keyboard / Magic Mouse / Trackpad

Probe the I/O Registry and HID devices.

macOS itself knows these values. The important spike is determining whether we can obtain them through stable IOKit/HID properties without depending on private frameworks.

Test:

- Magic Keyboard
- Magic Mouse
- Magic Trackpad
- AirPods
- Other Bluetooth devices you own

**Success criterion:** get percentage plus a stable device identifier.

**Confidence: 80%+**

### 3. Generic Bluetooth batteries

Look for devices implementing the standard BLE Battery Service.

Build a CoreBluetooth scanner and record:

```text
Bluetooth UUID
name
battery %
last seen
```

This potentially gets non-Apple accessories for free.

### 4. Travel battery

Plug the actual travel battery into the Mac.

Dump:

- IOPowerSources
- USB devices
- HID devices
- I/O Registry
- BLE advertisements

If its state of charge exists anywhere, use that route.

If nothing reports it, classify it as:

```text
Device supported: yes
Automatic percentage: no
```

Do not burn days reverse engineering a dumb battery.

### Phase 0 deliverable

| Device | Readable? | Method | App Store safe? |
|---|---:|---|---:|
| MacBook | Yes | IOPowerSources | Yes |
| Magic Keyboard | TBD | IOKit/HID | TBD |
| Magic Mouse | TBD | IOKit/HID | TBD |
| AirPods | TBD | Bluetooth/HID | TBD |
| Travel battery | TBD | BLE/USB | TBD |

Milestone 1 should stop here. This proves the interesting hardware integrations before UI work.

## Phase 1: Local Mac MVP

Once the probes work, turn them into a real app.

### Core model

Keep every collector behind the same protocol:

```swift
protocol BatteryProvider {
    var identifier: String { get }
    func devices() async throws -> [BatteryReading]
}
```

Canonical model:

```swift
struct BatteryReading {
    let deviceID: String
    let name: String
    let deviceType: DeviceType

    let level: Double?
    let chargingState: ChargingState

    let timestamp: Date
    let source: BatterySource
}
```

Battery Board should not care whether a percentage came from IOKit, BLE, CloudKit, an iPhone, or a device-specific protocol.

### Device identity

Store:

```text
internal UUID
provider identifier
hardware identifier when available
display name
device type
owner
icon
```

Allow manual merging because different providers may see the same physical device differently.

## Phase 2: Menu-bar UX

This should be a **menu-bar app first**, normal window second.

The important UI concept is **freshness**. Do not imply that an old percentage is current.

Use states such as:

- **Now**
- **12m**
- **3h**
- **Yesterday**
- **Stale**
- **Unavailable**

### Menu-bar icon

Avoid putting the Mac's battery percentage there.

Instead:

**Normal:** battery icon  
**Something low:** battery icon + `1`  
**Something critical:** battery icon + `!`

Click to see what needs charging.

## Phase 3: Alerts

Start simple: notify when any device drops below 20%, then allow per-device overrides and stale-device alerts. Avoid repeated notifications until the battery recovers above a hysteresis threshold.

## Phase 4: History

Use SwiftData locally. Store periodic observations for future charge history and a small battery sparkline. Do not build prediction for v1.

## Phase 5: iPhone reporter

Create a lightweight iOS companion that sends `UIDevice` battery readings through CloudKit. Treat it as the latest known reading rather than real-time battery status.

## Phase 6: Apple Watch

Add a tiny watchOS app that reports through the paired iPhone or CloudKit. Eventual consistency is sufficient.

## Phase 7: Apple TV Remote experiment

Build a minimal tvOS companion that enumerates `GCController`s, identifies Siri Remote, queries battery, and publishes the result. Stop if it does not work reliably.

## Phase 8: Family model

Add owners and shared devices while keeping the default dashboard one flat list sorted by urgency. Ownership is metadata, not required navigation.

## Explicitly out of scope for v1

- No accounts/backend service, use CloudKit
- No web application
- No Android
- No fancy battery-health analytics
- No automatic prediction
- No location tracking
- No HomeKit dependency
- No reverse engineering hardware unless a specific owned device makes it worthwhile
- No attempt to constantly poll everything
- No App Store requirement initially

Build this for personal Macs first. Sandboxing and App Store constraints could make accessory discovery substantially harder. Once it works, decide whether making it a public product is worthwhile.
