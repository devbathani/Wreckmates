# Wreckmates v0.2.0 · Bug list and verification

The playable Mac build covers offline practice and host-authoritative LAN arena combat. The remaining acceptance test requires **three physical laptops on the same Wi-Fi**. [Instructions](README.md#physical-three-laptop-acceptance-run-still-needed) include changing hosts and checking both guest screens. This audit covers known problems and measured improvements. It cannot establish that every possible defect has been found.

## Findings and fixes

[Reproduced failures](verification/audit/reproduced.log) came from two rounds of tests before the corresponding fixes. Other entries below are inspection findings, performance work or visual improvements. [Final test output](verification/audit/suite.log) includes the rule, asset, practice, runtime and window-close tests.

| Area | Problem | Change and check |
|---|---|---|
| Practice combat | The hit resolver treated both negative bot IDs as misses. A human could be eliminated but could never knock out either CPU driver. | Zero represents a miss. Tests kill each bot, check a single KO, wait 299 ticks and check protected respawn on tick 300. |
| Weapons | A radius around the car centre produced false side hits and could miss bumper contact. Fast shots could travel through the edge of cover. | Sweep the entire flight segment from launch against three discs per car and expanded cover. Resolve only the closest contact. Tests cover a side miss, rear hit, shield and wall. |
| Bot aiming | Practice drivers spent aimed weapons on targets behind cover. | Check the same sight line as the weapon simulation before firing. Seeded practice on all three arenas confirms collection, firing and damage. |
| Controls | Reset or fire during countdown could be queued. Dead drivers and cooling powers could give misleading trigger feedback. Frost allowed faster reverse than forward. | Reject unavailable actions, show arming feedback and apply the speed cap in both directions. |
| Collision | A car pushed inside a wall had a zero-length collision normal and could stay trapped. | Project to the nearest exterior face. Check penetration and run a timed movement simulation on each map. |
| Pickup | Departed drivers stayed in box contact sets. | Erase contacts on drop. Verify one award on contested or full slots, hidden for 1,500 ticks, visible after 25 seconds and no repeat farming while parked. |
| Replication | Field order depended on dictionary insertion. A guest could try to remove live projectiles with no owner field when a player left. | Use an explicit schema and send shot owners. Drop stale shots, separate action and steering sequence counters and test a reordered dictionary and disconnect. All players need protocol 3. |
| Lobby | Pending registrations could race start and receive round messages meant for admitted drivers. | Block start during registration, time out pending joins, send round data only to roster members and refresh readiness after disconnect. Test duplicate fire, matching scores, rematch and host loss. |
| Frame pacing | The 60 Hz host repeated moving poses at high refresh. HUD and radar were redrawn between simulation updates. | Interpolate nearby poses and flight between ticks, snap across large jumps, and refresh HUD data per new tick. F3 shows local FPS and preset. See measurements below. |
| Rendering | Full car meshes were submitted to shadow passes. Each box had four extra text nodes. | Use a 998-triangle shadow caster and two cascades. Draw the question mark and border with one shared material. A runtime test verifies the shadow-only geometry. |
| Video settings | Switching presets mid-match left old car detail and lamps active until the next match. | Rebuild visual nodes while retaining the battle. A High → Low → High test checks live lights, tick and held item. |
| Blender | Asphalt copies were stored per arena. Hard edges, duplicated vertices and very sharp scenery edges hurt appearance. | Share one byte-matched JPEG, validate meshes, weld scenery within material batches, bevel selected edges, smooth curved car surfaces and retain hard creases. [Mesh counts and JPEG check](verification/audit/blender.log). |
| Lighting and materials | The asphalt looked uniform, cover lacked contact shading, and sandstone mirrored conspicuously. Sky reflections disagreed with the background. | Bake shadow contact, rubber, old repairs and drifting sediment into three channels of one map per arena. Add relief and rock texture variation, align reflections and use a different grading curve in each arena. Add container fittings, brake lamps, body lean and twin headlights at the docks. |
| Sound priority | A distant crash could silence a local collision. Menu rebuilds cut off clicks. | Reserve space for local cues, separate local and remote impact timing, layer thumps and crunches by severity, and stop gameplay sounds on scene changes. |
| Sound motion | Gear sounds could chatter around shift speeds. Engine load read keys independently of accepted controls. Rockets had no passing sound. | Add a downshift margin, follow submitted throttle and brake, attach spatial wind to rockets and vary pitch by direction. Test flight cleanup, shifts, mute and master limiter removal. |
| Shutdown | A packaged peer could exit with the results ping still playing. The old runner accepted PASS even with engine errors. | [Verbose failure](verification/audit/exit-before.log) identified ping.wav. Stop playback on window close and allow queued frees and audio shutdown to complete. Check a close during results. The network runner also fails on engine diagnostics. |
| UI and maintenance | Invalid saved cosmetic indices could break the garage. Concurrent effects overwrote each other. Scripted capture and practice input lived inside normal controls and inherited saved settings. | Validate preference values, show concurrent effects, isolate opt-in checks in checks.gd and avoid reading or overwriting the driver's settings in those checks. |

## Frame measurements

Godot 4.8 Mobile renderer, Metal, Apple M3 Pro, 1152 × 720. A scripted drive starts with two opponents and a seeded item generator. Each preset and arena was sampled for 300 simulation ticks after 90 warm-up ticks. The baseline Low Docks row came from a separate run. The percentages count rendered frames with an unchanged local position while speed exceeded 1 m/s, divided by all sampled frames. Primitive counts include rendering passes. [Before](verification/audit/before.log) and [after](verification/audit/after.log) include p95 and p99 frame times.

| Preset and arena | Average FPS before → after | p95 ms before → after | Draw calls before → after | Primitives before → after | Repeated moving poses |
|---|---:|---:|---:|---:|---:|
| High · Timber Yard | 117.7 → 119.8 | 9.51 → 9.72 | 102 → 89 | 355,415 → 116,485 | 50.8% → 0% |
| High · Red Mesa | 120.0 → 120.0 | 9.27 → 9.72 | 103 → 87 | 455,816 → 155,226 | 44.8% → 0% |
| High · Neon Docks | 120.0 → 120.0 | 8.78 → 9.66 | 158 → 112 | 451,181 → 161,673 | 47.8% → 0% |
| Low · Timber Yard | 119.2 → 120.0 | 9.19 → 9.59 | 79 → 72 | 47,667 → 49,380 | 49.7% → 0% |
| Low · Red Mesa | 118.2 → 120.0 | 9.28 → 9.79 | 98 → 71 | 142,405 → 61,170 | 44.6% → 0% |
| Low · Neon Docks | 114.2 → 120.0 | 9.70 → 9.77 | 112 → 89 | 68,644 → 69,452 | 47.1% → 0% |

The clearest improvement is smoother motion. High submitted 64–67% fewer primitives. Average FPS stayed near the refresh limit. The final p95 times were 0.07–0.88 ms higher, and the extra detail increased Low geometry slightly in two arenas. These short samples vary with shader warm-up, visibility, physics outcomes and display refresh. They do not predict performance at Retina resolution, on slower hardware or over Wi-Fi.

## Verification boundaries

- [Source loopback](verification/audit/lan.log) and [packaged loopback](verification/audit/lan-package.log) use three processes on one computer. The test fixes opening positions, sends a duplicated launch, waits for respawn and box return, shortens the first match, starts a fresh Red Mesa match and disconnects a guest and the host.
- [Packaged checks](verification/audit/package.log) include a real-time one-minute practice round with scripted input and short captures at both quality settings. The final packaged round averaged 141.8 FPS. An earlier package check averaged 112.8 FPS. These runs had different display conditions and are separate from the fixed benchmark above. The Low capture paused when the game window was in the background and completed when brought to the foreground. The [14.68-second practice recording](verification/audit/practice.wav) and [audio levels](verification/audit/mix.log) cover the internal stereo bus. The peak was −4.28 dBFS with zero full-scale samples. Physical speakers, headphones and every possible simultaneous effect combination remain untested.
- [Garage](verification/garage.png) · [Timber Yard](verification/pine.png) · [Red Mesa](verification/mesa.png) · [Neon Docks](verification/docks.png). The imagery uses real-time meshes, photographic-style panoramas and generated materials. Backgrounds have limited parallax. Collision remains planar and simplified. Low intentionally omits dynamic shadows and several light effects.
- [Certificate investigation](README.md#macos-certificate-diagnostic) distinguishes a restricted sandbox error from normal execution. No trust settings changed. The universal Mac build has an ad hoc signature and no notarization. Intel execution and distribution clearance for the supplied vehicle remain unverified.
