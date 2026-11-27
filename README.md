# AirPods Sanity

AirPods Sanity is a macOS menu bar app that keeps AirPods on playback duty whenever another microphone is available.
It changes the system default input, not the output or the settings of apps that explicitly select their own microphone.

## Microphone order

1. Built-in microphone, unless the MacBook lid is closed.
2. External microphone.
3. AirPods microphone.

The app checks the order at launch and when the lid, device list, or default input changes.
When two eligible microphones have the same priority, it keeps the current one if possible.
If none is eligible, it leaves the system default alone.
At each routing check, the app sets the active microphone's input volume to 100% if the device supports it.

Apple silicon and T2-equipped MacBooks [disconnect the built-in microphone in hardware when the lid is closed](https://support.apple.com/guide/security/hardware-microphone-disconnect-secbbd20b00b/web).
The app uses the `AppleClamshellState` IOKit registry property as the signal, not the software mute control or an audio recording.
If macOS does not report the property, the app does not assume the lid is closed.

Output-only displays are ignored automatically.

- If a renamed pair is not recognized as AirPods, connect it and select it under **Treat as AirPods**.
- Turn off **Show in Menu Bar** to hide the icon and keep automatic switching active.
  Reopen AirPods Sanity from Applications to show the icon for ten seconds and turn it back on.
- Quit AirPods Sanity to stop automatic switching and choose a different input manually.

## Build and install

Requires macOS 13 or later and Swift 6 or later.
The Command Line Tools are enough; the app has no third-party dependencies.

```sh
./build.sh
```

Quit any running copy, move `build/AirPods Sanity.app` to `/Applications`, and open it.
Use **Launch at login** if you want it to start automatically.

Run the routing tests with `swift test`.
If the standalone Command Line Tools cannot find `TestingMacros`, specify the plugin path:

```sh
swift test -Xswiftc -plugin-path -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
```

Based on [Gaulomatic/AirPodsSanity](https://github.com/Gaulomatic/AirPodsSanity), inspired by [milgra/airpodssoundqualityfixer](https://github.com/milgra/airpodssoundqualityfixer).
