# Wreckmates asset register

## Who owns what

The [MIT License](LICENSE) covers the code and the original project work. It does **not** cover the third-party files below.

| Files | License | Credit |
|---|---|---|
| Code, arenas, shaders, UI, icon, original textures, sounds and music | [MIT](LICENSE) | Dev Bathani |
| `game/assets/gt0.glb`, `gt1.glb`, `gt_shadow.glb` | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) | Karol Miklas, [details](game/assets/LICENSE-cars.txt) |
| `game/assets/fx/drive.wav` | [Pixabay Content License](https://pixabay.com/service/license-summary/) | jadeallencook, [details](game/assets/fx/LICENSE-drive.wav.txt) |
| `game/assets/pavement.jpg`, `pavement_nor_gl.png`, `pavement_rough.png` | [CC0](https://polyhaven.com/license) | Amal Kumar, Poly Haven |
| Godot Engine, inside the built apps | [MIT](https://godotengine.org/license) | Godot contributors |

## How each part was made

Credits are also available in **Credits** on the main menu, with the Godot Engine license and third-party notices. All input paths below are relative to the untouched sibling directory `../RacingGameAssets`.

## Car

- The supplied `carglb/source/car_glb.glb` contains glTF `asset.extras` identifying **Karol Miklas**, [(FREE) 1972 Datsun 240k GT](https://sketchfab.com/3d-models/free-1972-datsun-240k-gt-b2303a552b444e5b8637fdf5169b41cb), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
- The [Car.glb listing by abhijeetkushwah114](https://sketchfab.com/3d-models/carglb-838e060c52fc487bb8708b1dd8bc3a90) shows CC Attribution. We credit both, retaining the original embedded share-alike terms for the adapted models. The Datsun name and badges are trademarks of their owner, and this project is not affiliated with them. No clearance for the branding has been obtained.
- Blender measured 1,949,144 triangles across 70 meshes. The original has a display plane, overlapping coat geometry, a distant pivot and angled front wheels. `tools/car.py` strips display geometry, duplicate coat and decal geometry, recenters and rescales the shell, rebuilds paint, glass, alloy and lamp materials, and uses a straightened wheel assembly on four pivots. New game meshes `game/assets/gt0.glb`, `gt1.glb` and `gt_shadow.glb` are offered under CC BY-SA 4.0. All three are designed for negative Z forward in Godot. Approximate shell size is 1.885 m by 4.523 m with the roof 1.376 m above the ground. Wheel radius is 0.327 m. Near and far meshes contain 66,348 and 21,686 triangles respectively. The separate 998-triangle shadow mesh uses the body hull and four cylindrical tyres. The user-selectable wing and vehicle collision proxies are built at runtime.
- The suggested Low Poly Free Vehicles fallback was unnecessary and is excluded.

## Arenas

- `RacingGame_AssetPreview.blend` was inspected with auto-execution disabled. Its 125 meshes and 2,174,888 triangles are excluded from the game. The candidate `race-track-23mb-glb/source/track.glb` by cemalettinPRO contained 225,746 triangles across 56 meshes. The road spans about 600 by 366 m with about 20 m of elevation change. The reported Free Standard terms were not verified. No geometry or texture from that circuit is packaged.
- [Asphalt 05](https://polyhaven.com/a/asphalt_05) by Amal Kumar via Poly Haven, [CC0](https://polyhaven.com/license). The supplied material in `asphalt_05_1k.blend/` has diffuse, normal, roughness and displacement inputs. The arenas reference one shared copy of the diffuse JPEG and linear OpenGL normal and roughness maps. The runtime pavement shader uses a 6 m repeat. Displacement is omitted to preserve predictable flat collision.
- All three combat layouts, obstacles, barriers, props, pickup geometry, effects, shaders, UI and icon are original project work. Distant skies and the four-surface atlas were generated with built-in ImageGen. See [paths and full generation prompts](ART.md). The scenery uses panoramic backgrounds. Playable geometry is three-dimensional.

## Sound

The driving engine loop is cut and filtered from [Interior Car on Highway with High RPM Engine and Road Noise](https://pixabay.com/sound-effects/film-special-effects-interior-car-on-highway-with-high-rpm-engine-and-road-noise-339224/) by **jadeallencook** on Pixabay, under the [Pixabay Content License](https://pixabay.com/service/license-summary/). It is not covered by the MIT License. Do not distribute the original recording or `drive.wav` on its own. The tyre, pickup and collision sounds are synthesized. All four are made by `tools/smooth.py`.

Two original OpenAI Sound effects sessions supplied the idle and chainsaw motor, air, debris, mechanical and electronic cues, launcher, boost and ice effects. Short samples were selected, trimmed, downmixed, normalized and crossfaded in `tools/sound.py`. Runtime pitch, gain and spatial playback are controlled in `game/src/mixer.gd`. The v0.3 countdown uses a separately generated Sound drum sample. The knockout blast mixes that hit with the original explosion sample at a lower pitch. The chainsaw uses a pitch-modulated version of the original generated engine loop, `saw.wav`.

## Music

Copper Coast (90 seconds) and Night Signal (96 seconds) are original instrumental tracks created with OpenAI Sound. The game uses MP3 copies with gentle entrance and exit fades. The WAV exports are in the local build/Music folder. The effects and tracks are prepared by tools/mix-v3.sh. No commercial songs are bundled. Local playlist files stay on the driver's computer.
