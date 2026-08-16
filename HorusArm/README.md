# HORUS ARM

**HORUS Robotics Student Project — EEZYbotARM MK2**

A native iPhone controller for the EEZYbotARM MK2 robot arm. The app talks
directly to an ESP32 over Bluetooth Low Energy using the Nordic UART service —
no internet, no cloud services, no accounts, no third-party dependencies.

Built with SwiftUI and CoreBluetooth.

* Wordmark — HORUS ARM
* Team — HORUS ROBOTICS
* Hardware — EEZYbotARM MK2
* Tagline — Precision in Motion · دقة تتحرك

> This is a student project. It is not an official application of any
> university or organisation.

---

## Requirements

| | |
|---|---|
| Xcode | 15.0 or later |
| iOS | 17.0 or later (physical iPhone) |
| Swift | 5.0 language mode |
| Hardware | EEZYbotARM MK2 + ESP32 running the BLE UART firmware |

CoreBluetooth does **not** work in the iOS Simulator — the app builds there,
but you need a real iPhone to control the arm.

## Build and run on a physical iPhone

1. `open HorusArm/HorusArm.xcodeproj`
2. Select the **HorusArm** scheme, then choose your iPhone as the run
   destination (connect it by cable, or enable Wi-Fi debugging).
3. Open **Project navigator → HorusArm → Signing & Capabilities**:
   * Set **Team** to your Apple ID / developer team.
   * Change **Bundle Identifier** from `com.horusrobotics.horusarm` to
     something unique to you, e.g. `com.yourname.horusarm`, if Xcode reports
     the identifier is unavailable.
   * Leave **Automatically manage signing** ticked.
4. Press **⌘R**. On the first launch the phone will ask for Bluetooth
   permission — accept it, otherwise the app cannot reach the arm.
5. On the device, the first time you install with a free Apple ID:
   **Settings → General → VPN & Device Management → Developer App → Trust**.
6. Power the ESP32. When it advertises as `EEZYbotARM-MK2`, tap **اتصال /
   Connect**. The connection chip turns green and the controls unlock.

Run the unit tests with **⌘U** (they are pure logic tests and run on the
simulator or a device).

## BLE protocol

| | |
|---|---|
| Advertised name | `EEZYbotARM-MK2` |
| Service | `6E400001-B5A3-F393-E0A9-E50E24DCCA9E` |
| RX — app writes | `6E400002-B5A3-F393-E0A9-E50E24DCCA9E` |
| TX — notifications | `6E400003-B5A3-F393-E0A9-E50E24DCCA9E` |

All traffic is UTF-8/ASCII text, one message per line, terminated with `\n`.
Writes use `.withoutResponse` when the characteristic supports it and fall back
to `.withResponse` otherwise.

### App → ESP32

```text
ALL:<base>,<shoulder>,<elbow>,<gripper>
HOME
STOP
GET
PING
SPEED:<20...180>
```

Examples:

```text
ALL:90,90,90,55
SPEED:90
HOME
STOP
GET
PING
```

### ESP32 → App

```text
POS:<base>,<shoulder>,<elbow>,<gripper>
OK:HOME | OK:STOP | OK:ALL | OK:SPEED
PONG
ERR:<reason>
```

Notifications may arrive fragmented or combined. `LineAssembler` buffers the
incoming bytes, splits only on `\n`, keeps any incomplete trailing fragment and
hands complete lines to the parser. A `POS:` line is only accepted with exactly
four integer fields, and every angle is clamped into its safe range before it
reaches the UI.

### Safe limits

| Axis | Range | Home |
|---|---|---|
| Base | 10…170° | 90° |
| Shoulder | 25…150° | 90° |
| Elbow | 20…165° | 90° |
| Gripper | 20…90° | 55° |
| Speed | 20…180 °/s | 90 °/s |

Clamping is applied on every path — sliders, joysticks, presets, stored data
and values received from the firmware — and once more inside `ArmCommand`, so
no code path can emit an out-of-range `ALL:` command.

## Control behaviour

**Precision mode** — four cards with one-degree sliders and arc gauges. Any
change sends a single combined `ALL:b,s,e,g` command containing all four
current values, throttled to a maximum of 20 writes per second. Only the newest
pending pose is kept, so a fast drag never builds a backlog. Movement speed is
sent as `SPEED:<value>` when the speed slider drag ends.

**Dual Control mode** — two velocity joysticks built on `DragGesture`:

* Left stick — horizontal: Base, vertical: Shoulder
* Right stick — horizontal: Gripper, vertical: Elbow

Deflection sets a rate of change (dead zone 0.12, smoothed, 20 updates per
second). Releasing a stick returns the knob to centre and leaves the arm at its
current target — no axis springs back. Timers stop immediately on release, mode
change, STOP, backgrounding or disconnection.

Both modes share the same four-axis state and both stay synchronised with
incoming `POS:` notifications. Positions received from the arm are applied
behind an `isApplyingRemotePosition` guard, so a notification can never cause a
transmission.

**Safety**

* **STOP** cancels every pending movement — throttled and queued — and sends
  `STOP` immediately, bypassing the throttle. It fires a strong warning haptic.
* **Home** sends `HOME` and mirrors 90,90,90,55 locally. If any axis is more
  than 30° from home it asks for confirmation first.
* Presets always ask for confirmation, and always send exactly one `ALL:`.
* Movement controls are disabled while disconnected, pending commands are
  cancelled and the UI shows the arm as frozen.
* The app never sends `HOME` automatically, on launch or on connection.
* The screen is kept awake only while connected and actively controlling; the
  normal idle timer is restored on disconnect and on backgrounding.

## Connection lifecycle

1. `CBCentralManager` is created on the main queue when the UI appears — this
   is what triggers the Bluetooth permission prompt.
2. The last peripheral UUID is stored in `UserDefaults` and reconnected first
   on the next launch.
3. Otherwise the app scans for the service UUID and prefers a peripheral whose
   local name is exactly `EEZYbotARM-MK2`; a device advertising the service
   under another name is only used after a short grace period.
4. Scanning stops on discovery. After connecting, the app discovers the UART
   service, then RX/TX, then enables TX notifications.
5. `GET` is sent only once TX notifications are confirmed active. Nothing is
   ever written before the RX characteristic exists — commands issued earlier
   are queued.
6. Writes respect `canSendWriteWithoutResponse` and resume from
   `peripheralIsReady(toSendWriteWithoutResponse:)`, so commands are never
   silently dropped.
7. An unexpected disconnection restarts scanning after a short delay. A
   deliberate disconnection does not.
8. Scan, connect, reconnect, RSSI and rate timers are single-instance and are
   invalidated on teardown.

## Interface

* Arabic-first, right-to-left, with an in-app Arabic/English toggle. Every
  string comes from `ar.lproj` / `en.lproj`; numbers, angles, UUIDs and
  protocol text are wrapped in Unicode isolates so they always read LTR.
* Dark robotics palette: Obsidian Navy `#07111F`, Deep Slate `#101D2C`, HORUS
  Gold `#D4AF37`, Energy Cyan `#00D9FF`, Success `#35D07F`, Warning `#FFB020`,
  Emergency `#FF3B30`, text `#F5F7FA` / `#95A4B8`.
* Green connected, amber scanning/connecting, red disconnected.
* A compact arm silhouette reflects the four received joint angles, a response
  strip shows the latest line from the ESP32, and a collapsible diagnostics
  panel shows the peripheral name, UUID, RSSI, last line in, last command out,
  command rate, queue depth and connection duration.
* An optional connection-quality badge is derived from smoothed RSSI. It is a
  quality hint, not a distance measurement.
* Reduce Motion and Reduce Transparency are respected, Dynamic Type is
  supported without clipping, and every control has a VoiceOver label. The
  joysticks additionally expose adjustable actions for VoiceOver users;
  Precision mode is the fully accessible path.
* Landscape is the primary layout — sticks or sliders on the flanks, the arm
  and the action row down the middle. Portrait keeps the same pieces stacked.

## Project layout

```
HorusArm/
├── HorusArm.xcodeproj
├── HorusArm/
│   ├── HorusArmApp.swift          app entry, environment wiring
│   ├── Info.plist                 permissions, orientation, localizations
│   ├── Design/                    tokens, components, falcon mark, launch
│   ├── BLE/                       protocol, line assembler, CoreBluetooth
│   ├── Model/                     pose, throttle, joystick maths, presets
│   ├── Support/                   haptics, idle timer
│   ├── Views/                     control screen and all UI
│   ├── Assets.xcassets            app icon, accent and launch colours
│   ├── ar.lproj/ en.lproj/        Localizable.strings, InfoPlist.strings
└── HorusArmTests/                 protocol, framing, safety, throttle,
                                   joystick and preset tests
```

## Brand assets

The HORUS mark is an original falcon insignia created for this project. Its
geometry lives in `HorusMarkGeometry` as a normalized polygon table and is
drawn as a SwiftUI `Shape`, so the same vector renders the toolbar mark, the
launch animation and the 1024 px app icon. It is not derived from any existing
university or commercial logo.

## Tests

`⌘U` runs the unit tests:

* `ArmProtocolTests` — command formatting, terminators, speed and angle
  clamping, `POS:`/`OK:`/`PONG`/`ERR:` parsing, malformed input.
* `LineAssemblerTests` — fragmented, combined, empty and oversized frames.
* `ArmSafetyTests` — per-axis clamping at and beyond every bound.
* `MovementThrottleTests` — 20 writes/second, pending-command replacement,
  cancellation, clock jumps.
* `JoystickTests` — dead zone, response curve, smoothing, velocity
  integration, limit detection, axis assignment.
* `PresetStoreTests` — name validation, capacity, reordering, persistence and
  re-validation of stored data.
