# Frustration Log

## 2026-08-25 — Ad-hoc rebuilds repeatedly trigger macOS Bluetooth permission

The packaged Mac app used `codesign --sign -`, so each changed executable had a new ad-hoc designated identity and macOS presented the Bluetooth prompt again. Sign development bundles with the stable Apple Development certificate instead. The first certificate-signed launch may prompt once more; subsequent rebuilds retain the same identity.

## 2026-08-25 — Swift integer narrowing traps instead of truncating

The first physical-device sync crashed in the BLE chunk header encoder even though Simulator compilation and the original round-trip test passed. `UInt8(largeUInt32)` traps when the value is out of range; it does not keep the low byte. Use `UInt8(truncatingIfNeeded:)` for wire-format byte extraction and test with `UInt32.max`, not a small message ID.

## 2026-08-25 — SwiftPM and Simulator verification need host access

Running `swift test` in the restricted execution sandbox failed while compiling the package manifest because SwiftPM's nested `sandbox-exec` could not apply its profile. Simulator builds also lost the CoreSimulator service and could not write its normal user logs. Re-run the repository's `make test` and `make sim-build` targets with host access instead of treating these environment failures as project failures.

## 2026-08-25 — A max-only ScrollView frame can collapse in MenuBarExtra

The shared device store populated the full window correctly, but the menu-bar popover showed only its header and footer. A `ScrollView` inside `MenuBarExtra` with only `.frame(maxHeight:)` had no required intrinsic height and collapsed to zero. Give the list a content-derived explicit height with a sensible cap so short lists display and long lists still scroll.

## 2026-08-24 — Plan attachment paths are environment-specific

The initial `/mnt/data/Battery-Board-App-Plan.md` path was not mounted in the macOS workspace. Use the Codex attachment path supplied with the pasted file, then preserve the plan in the repository.

## 2026-08-24 — Headless `NSImage.tiffRepresentation` fails

Generating an icon through `NSImage.lockFocus()` followed by `tiffRepresentation` failed with `CGImageDestinationFinalize` under the command-line tool context. Draw directly into an `NSBitmapImageRep` using `NSGraphicsContext(bitmapImageRep:)`, then request PNG data from that bitmap.

## 2026-08-24 — CloudKit was a poor fit for this personal companion

`CKContainer(identifier:)` terminates an unsigned Simulator process, and the automatically provisioned physical build later returned `CKErrorDomain` code 15 (server rejected request). The Mac also has iCloud sync disabled. Use the app's private Bluetooth Low Energy service, which needs Bluetooth permission and physical proximity but no account or shared Wi-Fi network.

## 2026-08-24 — Low-level peer-to-peer Bonjour discovery became defunct

The Network framework browser advertised peer-to-peer support but never discovered the Mac from the iPhone and eventually failed with `NWError -65569 (DefunctConnection)`. Setting `includePeerToPeer` on the final TCP connection was necessary but did not repair discovery. Multipeer Connectivity also published the Mac service successfully but never surfaced it to the unlocked iPhone. Use a private BLE service so discovery is independent of both Wi-Fi networks and local-network policy.

## 2026-08-24 — The device verifier terminated the app before attaching

`phone-probe` used `devicectl ... --console --terminate-existing`. When the phone locked, that killed Battery Reporter and iOS then rejected the relaunch, leaving no sender running. Attach with `--console` without `--terminate-existing` so an app the user opened remains alive during verification.

## 2026-08-24 — Sandboxed icon compilation reports valid iconsets as invalid

The generated PNG set had the required filenames and dimensions, but `/usr/bin/iconutil` returned `Invalid Iconset` inside the restricted execution sandbox and succeeded unchanged with host access. Make asset setup idempotent so normal builds reuse existing generated icons instead of invoking `iconutil` every time.
