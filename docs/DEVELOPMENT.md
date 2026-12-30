# Wreckmates developer notes

How the game works inside, how to build it, and what has been tested. To play, start with the [README](../README.md).

Versions from v0.3.4 can share a room. v0.4.0 renamed the game from Slipstream 72, so older check logs keep that name. An [earlier release audit](../AUDIT.md) lists past bugs and measurements.

## Network and troubleshooting

- Use trusted private Wi-Fi. This prototype has no encrypted transport or room passwords. Use a private IPv4 address, not a VPN or public address. The host and two guests use Godot ENet over UDP. No port forwarding is required.
- If prompted by macOS, allow Local Network access for the app and incoming connections for the host on that network. A policy-managed laptop may require its administrator. The game does not edit those settings.
- If a bind fails, check the selected interface and try an unused port from 1024 to 65535. For example, `lsof -nP -iUDP:7250` shows a conflicting listener. Only one host can use a given address and port.
- If the eight-second join attempt times out, check the exact IP and port, same subnet, room capacity, firewall, VPN routing and guest-network or router client isolation. Try a normal shared LAN with peer communication enabled. Keep the host awake.
- `game/src/room.gd` owns admission, ready state, loading acknowledgments, input sequences and round epochs. `battle.gd` runs at 60 Hz on the host and owns movement, collisions, box deadlines, hits and timers. Clients send controls, never damage or score. Snapshots run at 20 Hz. One-shot actions and events use reliable messages. Clients interpolate remote movement and briefly extrapolate their own car. Slow hosts or packet loss can delay what a client sees. Durations are measured in simulation ticks.
- High graphics adds granite outcrops at Timber Yard, layers and broken rock at Red Mesa and wet breakwater stone at Neon Docks. New scenery leaves the driving lanes and collision data unchanged. High uses 2× MSAA, directional shadows, contact shading, reflections, glow, paint and glass shaders, lighting and skid marks. Low scales 3D resolution to 72% and cuts effects. You can switch during a match from Esc → Video. Low also changes the car mesh immediately. Both presets retain baked contact shadows, surface wear and the arena color grade. Vehicle motion is planar and cover uses simplified collision shapes. The backgrounds are panoramas. The sound layer mixes a recorded engine with generated combat samples and synthesized tyres, pickups and impacts.

## Build and reproduce

Tested on macOS 26.7.3, Apple M3 Pro, **Godot 4.8.stable.official.6b1d9928d** with GDScript and the mobile renderer, Blender 5.3.0 and Python 3.15. Run from this repository's root. The existing game assets are ready to import. `bash play.sh --setup` puts the matching editor in the ignored `.tools` folder, which is enough to play, edit and test. Building the Mac app also needs `.tools/macos.zip`, from the `templates` folder of the [same Godot release's](https://github.com/godotengine/godot/releases/tag/4.8-stable) export templates. The editor executable can be overridden with the GODOT environment variable.

```sh
export GODOT="$PWD/.tools/Godot.app/Contents/MacOS/Godot"
"$GODOT" --headless --path game --import
"$GODOT" --path game
bash tools/build-mac.sh
bash tools/build-windows.sh
```

The Windows script runs on a Mac. It needs `windows_release_x86_64.exe` and `windows_debug_x86_64.exe` in `.tools`, both from the `templates` folder of the same release's `Godot_v4.8-stable_export_templates.tpz`. The game is embedded in the `.exe`. When you change the version, update both presets in `game/export_presets.cfg`.

Open `game/project.godot` in the editor to edit. For Linux laptops, use the same standard Godot version, install its matching export templates locally, add a Linux preset in Project → Export, select the target architecture, export all resources including `credits.txt`, exclude `tests/*`, and transfer the executable and any companion PCK together.

### Optional asset rebuild

The original source folder is not part of this repository. The scripts expect it beside the repository as `../RacingGameAssets`. Its contents are described in the asset register. The Blender scripts read the supplied files with startup scripts disabled. They write only generated assets to the game. The arena GLBs and collision layout data come from the same definitions. Keep the shared pavement.jpg alongside all three arena files. The generator also bakes contact shading, wear and sediment into the RGB channels of contact0.png through contact2.png. See [asset register](../CREDITS.md) and [art prompts](../ART.md).

```sh
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
for script in inspect_assets car arenas; do
  "$BLENDER" -b -t 4 --factory-startup --disable-autoexec --python-exit-code 1 -P "tools/$script.py" || exit 1
done
# Needs the two local Sound source WAVs in .tools/fx, which are not published
python3 tools/sound.py
# Engine, tyres, pickup and impacts. Needs numpy (Blender's Python has it), ffmpeg
# and Pixabay recording 339224 saved as .tools/v5/pixabay-339224.mp3
/Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 tools/smooth.py
# Needs the v0.3 Sound sessions in .tools/v3, which are not published
bash tools/mix-v3.sh
"$GODOT" --headless --path game --import
```

The final WAVs, texture maps and arena meshes are versioned. The original Sound sessions and matching private continuation files stay outside the distributable in the ignored tools directory.

## Test results and limits

The [verification folder](../verification) contains app screenshots, profiler output and logs. These tests used **one physical Mac**. The three-process ENet runs used loopback. **Three separate laptops on Wi-Fi have not been tested.** Radio latency, packet loss, router isolation, firewall prompts and performance on the other two laptops are unverified.

| Check | Observed result |
|---|---|
| Rules and imports | All three arenas, both car meshes, wheel contact, 60 Hz timers, bumper collection and protection against overwriting a held power, duplicate prevention, cover, chainsaw contact, drift, damage, safe return, collision bounds and scoring passed. |
| Offline opponents | The seeded simulation recorded 17, 14 and 13 pickups in one-minute simulations across the three maps. |
| Three local game processes | Host plus two clients on 127.0.0.1. Both source and packaged runs agreed on one KO for a deliberately duplicated launch. Each observed a power, box removal and return at 1,500 ticks, knockout, return at 300 ticks, a common score and a second match on Red Mesa. All three processes saw the guest drift and score a chainsaw knockout. A guest then left and the host ended the room during play. The test shortens the first round after the box returns. [Source log](../verification/v3/source-lan.log) · [Packaged log](../verification/v3/lan-package.log). |
| Mac package | Universal arm64 and x86_64 binary. Ad hoc signature and ZIP integrity verified. Full one-minute practice round with two CPU drivers on Red Mesa and clean rematch passed. Checked the internal mix with the dummy output driver. No microphone or physical speaker test. |
| Windows package | Built on this Mac as an x86-64 `.exe`. The name, version and ZIP integrity were checked. Its embedded game data ran headless in the Mac engine and passed the three-process loopback match with the Mac app, with each side hosting once. Titles fit in a simulation using Arial and Arial Black. The `.exe` itself, Windows graphics drivers, sound and firewall prompts are untested. |
| Graphics | Short packaged High gameplay views on the M3 Pro at 1152 × 720 sampled 119.7–120 FPS. These figures depend on display refresh, shader warmup, visibility and resolution. See the [packaged checks](../verification/v3/package.log). |

### macOS certificate diagnostic

Godot 4.8 reports `get_system_ca_certificates` at `platform/macos/os_macos.mm:1015` in the restricted execution sandbox. [The pinned source](https://github.com/godotengine/godot/blob/6b1d9928d/platform/macos/os_macos.mm#L1009-L1017) checks the result of macOS `SecTrustCopyAnchorCertificates` there. A separate read-only API probe returned **−50 inside** and **0 outside** the sandbox. The exact same editor test and headless packaged executable exited 0 in each setting. Only the restricted runs reported the error. Compare [restricted test](../verification/ca-sandbox.log), [normal test](../verification/ca-local.log), [restricted package](../verification/ca-app-sandbox.log) and [normal package](../verification/ca-app-local.log).

The normal export, windowed practice and three packaged loopback processes had no such error. The game uses [ENet UDP](https://docs.godotengine.org/en/stable/classes/class_enetmultiplayerpeer.html) without TLS, HTTP or certificate-based authentication. The sandbox independently blocks binding a UDP host. Run the LAN test in a normal local Terminal. No game change or certificate workaround was needed. No error was suppressed and no trust store, firewall or certificate validation settings were changed.

### Reproduce from the repository root

```sh
export GODOT="$PWD/.tools/Godot.app/Contents/MacOS/Godot"
bash tools/test.sh
"$GODOT" --path game --audio-driver Dummy --script res://tests/benchmark.gd
bash tools/lan.sh
PORT=24727 bash tools/lan.sh --packaged
APP="build/Wreckmates.app/Contents/MacOS/Wreckmates"
mkdir -p .tools/high .tools/low .tools/round
"$APP" --audio-driver Dummy -- --capture "$PWD/.tools/high"
"$APP" --audio-driver Dummy -- --low --capture "$PWD/.tools/low"
"$APP" --audio-driver Dummy -- --practice-check "$PWD/.tools/round"
```

Run the test scripts in a normal Terminal after importing assets. They fail on engine errors, including the sandbox certificate diagnostic described above. The opt-in headless network harness uses loopback only. It drives the actual room and match code with scripted inputs and fixed opening positions. Keep the graphics window visible while capturing. macOS can suspend drawing while it is covered or minimized. Graphics checks use a separate window and the app's own render and audio buses. The short capture sequence fast-forwards to cover the results screen. The full practice check runs in real time.

### Physical three-laptop acceptance run still needed

1. Record laptop OS, hardware, Wi-Fi network and game version. Start on High and repeat on Low if needed. Keep the network private, with no Internet dependency.
2. Create a room from laptop A and join from B and C. Verify the name, swatch, IP, port, map, timer and ready state. Verify that only the host starts the round and a fourth seat cannot join.
3. Compare countdowns and positions. Have two cars contest one box and time its 25-second return on all screens. Check Space with all three powers, drift, spawn protection and cover. Verify a rocket scores once on a vulnerable car and the victim returns after five seconds with protection.
4. Check the score at timeout, run a rematch on each other map, disconnect a guest, then close the host. Verify menu recovery. Rotate the host among all three laptops. Record observed input lag, frame rates, drops and firewall prompts.
