# Design

Battery Board uses native SwiftUI macOS primitives: a `MenuBarExtra`, resizable `WindowGroup`, standard `Table`, toolbar controls, Settings scene, system colors, and SF Symbols.

The menu is a compact urgency-sorted view. The status item shows a battery symbol normally, a count when devices are low, and an exclamation mark when one is critical. The full window provides Device, Battery, State, Updated, and Source columns.

Freshness labels are deliberately visible: Now, minutes, hours, Yesterday, Stale, or Unavailable. Low charge never relies on color alone; it also uses a warning symbol and text. Command-Plus, Command-Minus, and Command-0 adjust persisted text scale. Device-cell body and caption fonts scale together, while table headers and toolbar chrome remain at the native system size; scale-aware minimum widths prevent battery values from collapsing into ellipses.

Battery Reporter uses a native iOS `NavigationStack` and grouped `List`. It separates the phone's current reading, nearby-Mac delivery state, and AirPods feasibility result into plain-language sections. The delivery label progresses from looking, to found, to sent; Simulator builds show an explicit preview message. Pull-to-refresh and the toolbar refresh button update both the phone reading and accessory probe.
