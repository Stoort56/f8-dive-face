# f8-dive-face

A scuba diver's inter-dive watch face for the Garmin Fenix 8. Designed for use
on the surface between dives — dark, minimal, functional. No fashion, no heart
rate display, just the data you need while you off-gas.

Targets (CIQ SDK 9.1.0 device IDs): **fenix843mm, fenix847mm, fenix8pro47mm,
fenix8solar47mm, fenix8solar51mm**. Min Connect IQ API: **5.1.0**. Built and
verified against CIQ SDK 9.1.0.

---

## What it shows

```
              HH:MM                    ← system clock, white, FONT_NUMBER_HOT
        DD Mon  |  Day                 ← date, purple

        SI       00:00                 ← surface interval (since last dive)
        NO FLY   12:00                 ← no-fly countdown (red <2h, green CLEAR)

        PRESSURE   1013 hPa  ↑         ← sea-level pressure + 10-min trend
        WATER --°C   AIR 22°C          ← persisted water temp / live air temp
        SUNRISE 06:12  SUNSET 19:45
        BODY BAT 72%   STRESS 24

           (◉ DIVE ENDED)              ← tap to start SI timer
        ▮▮▮▮▮▮▮▮░░  84%                ← watch battery
```

- **Tap DIVE ENDED** → records dive end time, prompts for dive type
  (Single / Repetitive / Deco). Sets the no-fly countdown to 12 / 18 / 24 h
  per DAN guidelines.
- **Long-press DIVE ENDED** → opens a number picker for last water
  temperature in °C. Persists to storage.
- **Native editor** → on-watch settings menu lets you change accent colour,
  override the no-fly preset, and toggle the Body Battery row.

---

## Prerequisites

1. **Connect IQ SDK 8.x** — download via the
   [SDK Manager](https://developer.garmin.com/connect-iq/sdk/).
   Install device profiles for `fenix8`, `fenix8s`, `fenix8solar`, `fenix8solars`.
2. A **developer key** (`developer_key.der`). Generate once with:

   ```bash
   openssl genrsa -out developer_key.pem 4096
   openssl pkcs8 -topk8 -inform PEM -outform DER \
       -in developer_key.pem -out developer_key.der -nocrypt
   ```

   Keep the `.der` file outside the repo — it is in `.gitignore`.
3. **VS Code** with the *Monkey C* extension (recommended), or Eclipse with the
   Connect IQ plugin.

---

## Build

One-liner from the repo root (replace device target as needed):

```bash
monkeyc -f monkey.jungle -o f8-dive-face.prg -y developer_key.der -d fenix847mm
```

Other targets:

```bash
monkeyc -f monkey.jungle -o f8-dive-face.prg -y developer_key.der -d fenix843mm
monkeyc -f monkey.jungle -o f8-dive-face.prg -y developer_key.der -d fenix8pro47mm
monkeyc -f monkey.jungle -o f8-dive-face.prg -y developer_key.der -d fenix8solar47mm
monkeyc -f monkey.jungle -o f8-dive-face.prg -y developer_key.der -d fenix8solar51mm
```

To run in the simulator:

```bash
connectiq        # launches the simulator
monkeydo f8-dive-face.prg fenix847mm
```

---

## Sideload

Connect IQ watch faces are deployed by copying the `.prg` to the watch's
internal storage:

1. Connect the Fenix 8 to your computer over USB.
2. **macOS**: open [OpenMTP](https://openmtp.ganeshrvel.com/).
   **Windows**: the watch mounts as an MTP device in Explorer.
   **Linux**: use `gMTP` or `jmtpfs`.
3. Navigate to `GARMIN/Apps/` on the device.
4. Copy `f8-dive-face.prg` into that directory.
5. Disconnect. On the watch: **hold UP → Watch Face → Edit → Pick Face →
   Connect IQ → Dive Face**.

Garmin Express can also push sideloaded apps if you prefer not to use MTP.

---

## On-watch customisation

Activate the native watch face editor:

> Hold **UP** → *Watch Face* → *Edit* → *Customize*

Available settings:

| Setting        | Options                          | Storage key       |
| -------------- | -------------------------------- | ----------------- |
| Accent Color   | Purple / Green / Red / Blue / White | `accentColor`  |
| No-Fly Override| Auto / 12 h / 18 h / 24 h        | `noFlyOverride`   |
| Body Battery   | Shown / Hidden                   | `showBodyBattery` |

---

## ⚠️ Safety disclaimer

**This watch face is not a dive computer.** The Surface Interval and No-Fly
values shown here are simple wall-clock countdowns derived from:

- the time you tapped *DIVE ENDED*, and
- the dive-type preset you selected (Single / Repetitive / Deco).

They are **not** computed from the watch's Bühlmann decompression model.
Connect IQ has no API access to Garmin's native dive data — surface interval,
NDL, tissue load, CNS%, OTU, no-fly time — none of it is exposed to third-party
apps. **Always cross-reference your actual dive computer or planning software
before flying or repeating dives.** Use this face as a glance-able reminder
only, never as a primary safety tool.

Connect IQ apps are also **disabled while you are actively diving** (the watch
switches to its native dive UI underwater). This face only renders on the
surface, which is the intended use case.

---

## Not on the Connect IQ store

This app is **not submitted** to the Connect IQ store. Garmin's
[App Approval Exceptions](https://developer.garmin.com/connect-iq/store/app-approval-exceptions/)
prohibit dive-related apps in the public store. Sideload only.

---

## Simulator screenshots

Verified renders from CIQ Simulator 6.0.0 (SDK 9.1.0):

| Device           | Resolution | Screenshot |
| ---------------- | ---------- | ---------- |
| fenix843mm       | 390×390    | ![43mm](docs/screenshots/fenix843mm.png) |
| fenix847mm       | 416×416    | ![47mm](docs/screenshots/fenix847mm.png) |
| fenix8pro47mm    | 416×416    | ![pro47mm](docs/screenshots/fenix8pro47mm.png) |
| fenix8solar47mm  | 260×260    | ![solar47mm](docs/screenshots/fenix8solar47mm.png) |
| fenix8solar51mm  | 280×280    | ![solar51mm](docs/screenshots/fenix8solar51mm.png) |

(Pressure / sunrise / sunset / temperature values shown above are
randomised mock data from the simulator's complication stubs, not real
readings.)

---

## File layout

```
f8-dive-face/
├── manifest.xml               app metadata, devices, permissions
├── monkey.jungle              build config
├── source/
│   ├── DiveFaceApp.mc         Application entry, settings boot
│   ├── DiveFaceView.mc        all rendering, complications, scaling
│   └── DiveFaceDelegate.mc    tap, dive-type, water-temp & settings menus
├── resources/
│   ├── resources.xml          string resources
│   └── drawables/
│       ├── drawables.xml
│       └── launcher_icon.png  40x40 launcher icon
├── .gitignore
└── README.md
```

---

## License

Personal / sideload use. No warranty. See safety disclaimer above.
