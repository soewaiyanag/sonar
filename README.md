# Sonar

A menu bar app for MacBook Pros with a Touch Bar. Press a key anywhere on the system and the spot on the
Touch Bar directly above that physical key pings, like a sonar pulse. Pure visual fun.

<!-- TODO: replace with a screen recording of the Touch Bar -->
![Sonar demo](docs/demo.gif)

## Features

- **Five effects:** Bloom (default), Glow, Letter pop, Spark, Equalizer.
- **Special keys:** Space sends a wide wave, Return a radar sweep, Backspace rewinds the last effect,
  Shift makes it bigger and brighter, holding a key keeps it glowing.
- **Color themes:** Aurora (default), sonar green, rainbow by position, single neon color, red/blue.
- **Settings:** effect size, fade speed, pause, launch at login, battery saver.
- **Calibration:** nudge any key's spot left or right to match your keyboard.
- Works over every app (terminal, editor, browser) through a system-wide Touch Bar, with a Control Strip
  button to show or hide it.

## Requirements

- A MacBook Pro **with a Touch Bar** on Apple Silicon (developed and tested on a 2020 13-inch M1).
- macOS 14 or later (developed on macOS 27).
- Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) to build.

Key positions are tuned for the 13-inch layout. Other sizes will be off by a little; use calibration.

## Build

```sh
brew install xcodegen
xcodegen generate
xcodebuild -project Sonar.xcodeproj -scheme Sonar -configuration Release -derivedDataPath build build
open build/Build/Products/Release/Sonar.app
```

Or run `xcodegen generate`, open `Sonar.xcodeproj` and press ⌘R. The `.xcodeproj` is generated from
`project.yml` and is not committed.

The app is signed ad hoc, so macOS forgets its Input Monitoring permission after each rebuild. Either
re-grant it, or set your own Development Team on the target to keep it stable.

## Permissions and privacy

Sonar needs **Input Monitoring** so macOS will tell it when a key is pressed. Onboarding explains this on
first launch, and the menu bar shows when the permission is missing.

What Sonar guarantees:

- **Listen-only.** The key tap is created with `.listenOnly`. Sonar can never block, change or inject a
  keystroke.
- **Position only.** Effects use the key's virtual keycode, not what you typed. The one exception is
  *Letter pop*, which reads the character at the moment it draws it and discards it. No other effect
  ever reads a character.
- **Nothing is stored, logged, printed or sent.** The only data saved is your settings and calibration
  offsets (UserDefaults).
- **Secure input is respected.** While macOS secure input is on (password fields), Sonar draws nothing.
- **No network access.** The code contains no networking APIs.

You don't have to take this on trust. Verify it yourself:

```sh
# the tap is listen-only, and the only place keys enter the app
grep -n "listenOnly\|keyboardGetUnicodeString" Sonar/Input/KeyTap.swift

# no networking, no logging, no file writes anywhere
grep -rnE "URLSession|URLRequest|NWConnection|import Network|WebKit" Sonar
grep -rnE "print\(|NSLog|os_log|Logger|FileHandle|\.write\(" Sonar

# no timers, display links or render loops
grep -rnE "Timer|CADisplayLink|CVDisplayLink|SKView" Sonar
```

The first command should show `.listenOnly` and a single character read, gated on `wantsCharacter`. The
others should print nothing. Note that Sonar is not sandboxed (the key tap and private Touch Bar API need that), so these
guarantees come from the code, not from macOS enforcement. A firewall such as Little Snitch will show it
makes no connections.

## Battery and performance

Sonar is built to cost almost nothing when you aren't typing.

- **Event-driven.** No polling and no render loop. The key tap wakes the app only when a key is pressed.
- **GPU-composited.** Effects are plain Core Animation layers and basic animations from a fixed pool of
  layers (no per-keystroke allocation), with named caps on layers and particles.
- **Nothing runs while idle.** The only timers are one-shot timers that return a layer to the pool when
  its animation ends, plus a short hold-glow timer while a key is down.
- **Battery saver** (on by default): on battery or in Low Power Mode, Sonar switches to a single-layer
  Bloom and skips the hold glow. It is driven by system power notifications, not polling.
- **Pause** stops the key listener entirely.

### Check it yourself

**Activity Monitor**
1. Open Activity Monitor, search for `Sonar`.
2. **CPU** tab: idle should read about 0.0%. While typing fast, expect roughly 1–5% on one core.
3. **Energy** tab: **Energy Impact** and **12 hr Power** should be near zero when idle, and only a small
   number while typing. **Idle Wake Ups** should stay in the low single digits per second or less.

**Terminal**
```sh
top -pid $(pgrep -x Sonar) -stats pid,cpu,power,idlew
```

**Xcode energy gauge**
1. Open `Sonar.xcodeproj` and run (⌘R).
2. In the Debug navigator (⌘7), select **Energy Impact**.
3. Idle should sit at the bottom ("Very Low"/zero). Typing produces brief small spikes that fall back to
   zero as soon as the animations end.

If idle CPU stays above 0%, something is wrong. Please open an issue.

## Credits

The private DFRFoundation / system-modal Touch Bar approach comes from studying
[MTMR](https://github.com/Toxblh/MTMR) and [Pock](https://github.com/pigigaldi/Pock). Thank you to both
projects.

Sonar relies on undocumented macOS APIs. It is a personal project, not App Store compatible, and may
break on future macOS releases.

## License

[MIT](LICENSE)
