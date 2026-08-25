# Battery Board

Battery Board is a native macOS menu-bar app that answers: **what in my household needs charging?** The repository also contains Battery Reporter, an iOS companion that sends the iPhone's own battery reading directly to a nearby Mac.

![Battery Board showing automatic and manually tracked devices](docs/images/codex-clipboard-a9fdd1fa-dfae-4d73-a8c6-f1334015ebe8.png)

The Mac app discovers the Mac's battery with Apple's public power-source API, probes I/O Registry HID and USB battery properties, and scans Bluetooth Low Energy's standard Battery Service on demand. Every reading includes freshness so an old value is never presented as current.

The iOS companion uses public APIs to report the iPhone battery. Its on-device AirPods probe confirmed that connected AirPods do not expose their percentage through the standard BLE Battery Service, while the public audio-route API exposes identity/route information but no battery field. Battery Reporter therefore reports that limitation instead of showing a guessed value.

## Quick start

Requires macOS 15 or later and Xcode 16 or later.

```sh
make test
make probe
make run
```

`make run` builds and launches `build/Battery Board.app`. The app lives in the menu bar; choose **Show All Devices…** for its full window.

For the companion app:

```sh
make sim-launch     # build and run in the iOS Simulator
make phone-deploy   # build, install, and launch on the configured iPhone
make phone-probe    # launch attached to the device console
```

The iPhone sends its reading through a private Bluetooth Low Energy service advertised by Battery Board. Wi-Fi networks and iCloud are irrelevant, but the devices must be physically nearby, Bluetooth access must be enabled for both apps, and Battery Reporter must be running for a send.

See [setup and installation](docs/setup-install.md) for permissions and workflow details.
