# Product requirements

- As a household member, I want one urgency-sorted device list so that I know what needs charging.
- As a user, I want every level paired with freshness so that I do not mistake an old reading for a current one.
- As a Mac user, I want a menu-bar summary so that checking batteries is lightweight.
- As a power user, I want a full resizable window and keyboard commands so that I can inspect and refresh efficiently.
- As an app developer, I want every collector behind one provider interface so that future CloudKit and companion sources do not leak into the UI.
- As a hardware experimenter, I want a probe executable so that unsupported accessories can be classified quickly without expanding product scope.
- As a privacy-conscious Mac-only user, I want local readings to stay on my Mac with no account or backend.
- As an iPhone owner, I want my phone to report its own percentage wirelessly so that Battery Board includes it without a USB cable.
- As a privacy-conscious companion-app user, I want nearby readings delivered directly without an account, cloud sync, or developer-operated backend.
- As an accessory owner, I want unsupported automatic percentages labeled honestly rather than inferred from undocumented packets.
- As a household member, I want to record batteries that have no software-readable level, such as a TV remote, and choose how often to check them.
- As an iPhone user, I want to add and update manually tracked batteries from the companion app and see the Mac's full device list there.
- As a forgetful user, I want an iPhone reminder when a manually tracked battery has not been checked within its chosen frequency.

## Current milestone

The Mac build includes the Mac battery, stable I/O Registry HID/USB properties, on-demand standard BLE Battery Service scanning, manually tracked devices, and an always-on private BLE sync endpoint for the nearby iPhone. Battery Reporter reads the iPhone battery, displays the Mac's device catalog, provides the primary manual-device editor, schedules check reminders, performs two-way catalog sync, schedules best-effort background refresh, and probes public AirPods interfaces. Prediction, family ownership, and remote-from-anywhere relay remain later work.
