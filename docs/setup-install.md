# Setup and installation

## Requirements

- macOS 15 or newer
- Xcode 16 or newer with command-line tools selected
- iOS 18 or newer for Battery Reporter
- An Apple development team for physical-device signing

## Workflow

```sh
make setup   # generate the local app icon
make test    # run model tests
make probe   # inspect battery sources; BLE scan lasts a few seconds
make run     # build, package, and relaunch the menu-bar app
```

The packaged development app is `build/Battery Board.app`. Local builds use Chase's Apple Development identity so macOS keeps Bluetooth permission across rebuilds. Override `MACOS_SIGN_IDENTITY` when building under another developer account. Move a signed release build to `/Applications` only when preparing a durable installation.

macOS may ask for Bluetooth access when **Scan Bluetooth** is used. Denying it does not affect the Mac battery or I/O Registry collectors. This personal build is not sandboxed or notarized.

## iOS companion

The checked-in development defaults target Chase's registered iPhone and development team. Override `DEVICE_ID` or `DEVELOPMENT_TEAM` when needed.

```sh
make sim-build
make sim-launch

make phone-build
make phone-install
make phone-launch
# Or perform all three physical-device steps:
make phone-deploy
```

Keep the iPhone connected, unlocked, paired with Xcode, and visible in `xcrun devicectl list devices`. The first real-device build may create or refresh an automatic provisioning profile and may prompt for Bluetooth permission.

Use `make phone-probe` to attach the console while launching. Look for `PHONE_BATTERY_REPORT`, `NEARBY_MAC_STATUS`, and `AIRPODS_PROBE_RESULT`. Background refresh is opportunistic: iOS, not the app, decides when it runs.

Allow Bluetooth access for both apps when prompted. Battery Board advertises a private Bluetooth Low Energy service; Battery Reporter discovers it and exchanges the iPhone reading, manual devices, and the Mac device catalog. The phone and Mac can be on different Wi-Fi networks, and iCloud is not required, but they must be physically nearby. Open Battery Reporter and tap refresh if the Mac was not running when the iOS app first opened.

Add manually checked batteries from **Manual tracking** in Battery Reporter. Saving records the displayed percentage as checked now and asks for notification permission the first time it is needed. Swipe right on a row to mark it checked without changing the percentage, swipe left to delete it, or tap it to update its battery and frequency. iOS schedules the overdue reminder itself; BLE and app-refresh background sync remain best-effort and may be delayed by the system.
