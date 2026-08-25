# Battery Board Repository Guide

Also load the user-level instructions at `/Users/cseibert/.codex/AGENTS.md`.

## Repository map

- `Sources/BatteryCore/`: shared models and hardware collectors.
- `Sources/BatteryBoard/`: SwiftUI menu-bar application.
- `Sources/BatteryProbe/`: command-line feasibility harness.
- `BatteryReporter/`: SwiftUI iOS companion, phone battery publisher, and AirPods feasibility probe.
- `BatteryReporter.xcodeproj/`: signed iOS application project.
- `Tests/BatteryCoreTests/`: unit tests for shared behavior.
- `Resources/`: app metadata and generated icon assets.
- `scripts/`: local build-support scripts.
- `docs/`: product, architecture, design, and setup documentation.

## Commands

Prefer the common `Makefile` targets over spelling out underlying commands:

- `make setup`: generate required local assets.
- `make format`: format Swift source.
- `make lint`: compile all products with warnings as errors.
- `make test`: run unit tests.
- `make probe`: run the battery feasibility harness.
- `make build`: build and package `build/Battery Board.app`.
- `make run`: build and relaunch the app.
- `make sim-build`: compile the iOS companion for Simulator.
- `make sim-launch`: build, install, and launch the iOS companion in Simulator.
- `make phone-build`: build and automatically sign for the configured physical iPhone.
- `make phone-deploy`: build, install, and launch on the configured physical iPhone.
- `make phone-probe`: launch the installed iOS app with its device console attached.
- `make clean`: remove generated build output.

Add new recurring commands to the `Makefile` before documenting ad-hoc shell commands.

## Documentation

- [Initial brainstorm](docs/initial-brainstorm.md)
- [Product requirements](docs/product-requirements.md)
- [Architecture](docs/architecture.md)
- [Design](docs/design.md)
- [Setup and installation](docs/setup-install.md)
- [Feasibility report](docs/feasibility-report.md)
- [Original app plan](Battery-Board-App-Plan.md)
