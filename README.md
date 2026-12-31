<div align="center">

# 🏁 WRECKMATES

### Three drivers. One arena. Friends don't let friends finish in one piece.

![The Wreckmates garage, with a red 1970s coupe in front of a desert mesa](verification/v3/garage.png)

**Arena car combat for Mac and Windows. Fight two CPU drivers, or wreck your mates over Wi-Fi.**

**[⬇️ Download for Mac](https://github.com/devbathani/Wreckmates/releases/latest/download/Wreckmates-macOS.zip)** · **[⬇️ Download for Windows](https://github.com/devbathani/Wreckmates/releases/latest/download/Wreckmates-Windows.zip)**

[Install](#-download-and-play) · [How to play](#-how-to-play) · [Mac setup](#-setup-on-mac) · [Windows setup](#-setup-on-windows) · [Let an AI set it up](#-let-an-ai-set-it-up) · [License](#-license)

</div>

---

## 🔥 What is this?

Wreckmates is a free, open source car combat game. There are no laps and no finish line. Three cars roam an arena, grab weapons from mystery boxes and try to knock each other out. **Most knockouts when the clock hits zero wins.**

- **Solo or with friends:** battle two CPU drivers offline, or play with two other people on the same Wi-Fi.
- **Three arenas**, each with its own cover, layout and light.
- **Your car, your look:** choose the paint, wheels and rear wing.
- **No account and no internet needed** once it's set up.
- **Your own soundtrack:** drop MP3, Ogg or WAV files onto the game window.

| 🌲 Timber Yard | 🏜️ Red Mesa | 🌃 Neon Docks |
|:---:|:---:|:---:|
| ![Timber Yard arena](verification/v3/pine-start.png) | ![Red Mesa arena](verification/v3/mesa-start.png) | ![Neon Docks arena](verification/v3/docks-start.png) |

## 📦 Download and play

The quickest way in. There's nothing else to install.

| System | Download | Works on |
|---|---|---|
| 🍎 Mac | [**Wreckmates-macOS.zip**](https://github.com/devbathani/Wreckmates/releases/latest/download/Wreckmates-macOS.zip) (88 MB) | macOS 11 or later, Apple silicon or Intel |
| 🪟 Windows | [**Wreckmates-Windows.zip**](https://github.com/devbathani/Wreckmates/releases/latest/download/Wreckmates-Windows.zip) (66 MB) | 64-bit Windows 10 or 11 |

The apps aren't signed by a registered developer, so your computer will probably show a warning the first time. Only continue if you downloaded the game from this page.

**Mac:** unzip it and open **Wreckmates**. If macOS blocks it, close the message, open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.

**Windows:** right-click the zip, choose **Extract All**, then open **Wreckmates.exe**. If you see "Windows protected your PC", click **More info**, then **Run anyway**.

> [!NOTE]
> The Windows version is new and hasn't been tested on many PCs yet. If something breaks, please [open an issue](https://github.com/devbathani/Wreckmates/issues) with your Windows version and graphics card.

Want to run it from the code or change it? Use the [Mac](#-setup-on-mac) or [Windows](#-setup-on-windows) setup below. All versions are on the [Releases page](https://github.com/devbathani/Wreckmates/releases).

## 🎮 How to play

1. **Drive into a `?` box** to pick up a random weapon. You can hold one at a time.
2. **Press Space** to use it on someone.
3. **Stay alive.** You have 100 armor. If you're wrecked, you're back in five seconds with two seconds of protection.
4. **Get the most knockouts** before time runs out.

### Your weapons

| Weapon | What it does |
|---|---|
| 🚀 **Rocket** | One hit, one knockout. Hide behind cover to block it. |
| 💣 **Mine** | Drops behind you. Deals 60 damage and slows whoever finds it. |
| 🪚 **Chainsaw** | Spins blades around your car for six seconds. Touch a rival to wreck them. |

### Controls

| Action | Key |
|---|---|
| Accelerate | **W** or **↑** |
| Brake, then reverse | **S** or **↓** |
| Steer | **A** / **D** or **←** / **→** |
| Drift | Hold **Shift** while turning at speed |
| Use your weapon | **Space** |
| Get unstuck | Stop, then press **R** |
| Next music track | **N** |
| Menu | **Esc** (the match keeps going!) |
| Fullscreen | **F11** |

### Pick your fight

**Solo:** choose **Solo Practice**, pick an arena and a time, then **Start Battle**.

**With friends:** you need three computers on the same Wi-Fi. Macs and Windows PCs can play together.

1. One player chooses **Create Room**, checks that the address shown is their Wi-Fi one (click it to switch), then **Open Lobby**.
2. The other two choose **Join Room**, type the host's address, such as `192.168.1.20:7250`, then **Connect** and **Ready Up**.
3. The host picks the arena and time, then **Start Battle**.

If your computer asks about local network or firewall access, allow it on **private networks**. Play on Wi-Fi you trust, because rooms have no password.

## 🍎 Setup on Mac

This runs the game from its source code. Works on Apple silicon and Intel. Open **Terminal** and run:

```bash
git clone https://github.com/devbathani/Wreckmates.git
cd Wreckmates
bash play.sh
```

The first run downloads the [Godot 4.8](https://godotengine.org) game engine (about 70 MB) into the project folder, checks that the download is genuine, prepares the arenas and starts the game. **To play again, run `bash play.sh`.**

If your Mac offers to install the command line developer tools for `git`, accept, then run the commands again.

## 🪟 Setup on Windows

This runs the game from its source code. For 64-bit Windows 10 or 11. Open **PowerShell** and run:

```powershell
git clone https://github.com/devbathani/Wreckmates.git
cd Wreckmates
powershell -ExecutionPolicy Bypass -File play.ps1
```

It does the same as the Mac version. **To play again, run the last command from the `Wreckmates` folder.** `-ExecutionPolicy Bypass` lets this one script run and doesn't change your Windows settings.

No `git`? Install it, then open a new PowerShell window:

```powershell
winget install --id Git.Git -e
```

**Prefer not to use git?** On either system, choose **Code → Download ZIP** on GitHub, extract it, open a terminal in that folder and run only the last command.

## 🤖 Let an AI set it up

Paste this into an AI coding assistant that can run commands on your computer, such as Claude Code, Codex or Cursor:

```text
Set up and start the game Wreckmates on this computer.

Repository: https://github.com/devbathani/Wreckmates

1. Check whether this is macOS or Windows, and that git is installed. If git is
   missing, tell me how you plan to install it and ask before you do.
2. Clone the repository into a new folder called Wreckmates in my home folder.
   If that folder already exists, don't delete or overwrite it. Ask me first.
3. Read README.md and the setup script before running anything: play.sh on
   macOS, play.ps1 on Windows. Tell me in one or two sentences what it does.
4. From the Wreckmates folder, run the setup:
     macOS:   bash play.sh --setup
     Windows: powershell -ExecutionPolicy Bypass -File play.ps1 -Setup
   It downloads Godot 4.8 from the official GitHub release into the project's
   .tools folder, verifies its checksum and imports the game. Don't use a
   different Godot version, and don't use sudo or administrator rights.
5. If it fails, show me the exact error, fix the cause and run it again. Don't
   skip the checksum or turn off any security settings.
6. Start the game in the background so it stays open:
     macOS:   bash play.sh
     Windows: powershell -ExecutionPolicy Bypass -File play.ps1
7. Confirm the game window opened. Then tell me the controls, how to start a
   Solo Practice match, and the command to play again next time.
```

## 🩹 Pit stop: quick fixes

| Problem | Try this |
|---|---|
| Friends can't join | Check that everyone is on the same Wi-Fi, the address and port match, and any VPN is off. Guest Wi-Fi often blocks this, so use a normal network. |
| The host's address looks wrong | Click the address on the **Create Room** screen until the Wi-Fi one appears. |
| The game runs slowly | Press **Esc** and set Video to **Low**. |
| The download stopped partway | Run the setup command again. |

## 🔧 Under the hood

Wreckmates is written in GDScript with **Godot 4.8**. One player's computer runs the match and the others send only their controls.

| Folder | What's inside |
|---|---|
| `game/src` | Game code: rules, networking, CPU drivers, visuals and sound |
| `game/assets` | Cars, arenas, textures, sounds and music |
| `game/tests` | Automated tests |
| `tools` | Build, test and asset scripts |

After setup, run the tests on a Mac with `bash tools/test.sh`. The [developer notes](docs/DEVELOPMENT.md) cover building the apps, networking and what has been tested.

Bug reports, ideas and pull requests are welcome. New arenas and weapons especially.

## 📜 License

The code and original project work are under the [MIT License](LICENSE), so you can play it, change it and share it. **These files have their own terms and are not under MIT:**

| What | License | Credit |
|---|---|---|
| Car model | [CC BY-SA 4.0](game/assets/LICENSE-cars.txt) | [1972 Datsun 240K GT](https://sketchfab.com/3d-models/free-1972-datsun-240k-gt-b2303a552b444e5b8637fdf5169b41cb) by Karol Miklas |
| Engine sound (`drive.wav`) | [Pixabay Content License](game/assets/fx/LICENSE-drive.wav.txt) | [Original recording](https://pixabay.com/sound-effects/film-special-effects-interior-car-on-highway-with-high-rpm-engine-and-road-noise-339224/) by jadeallencook on Pixabay. Don't share it on its own. |
| Asphalt texture | [CC0](https://polyhaven.com/license) | [Asphalt 05](https://polyhaven.com/a/asphalt_05) by Amal Kumar, Poly Haven |

Some textures, sounds and music were made with AI tools. [CREDITS.md](CREDITS.md) has the full list. Datsun is a trademark of its owner, and this project isn't affiliated with or endorsed by them.

<div align="center">

**Now go wreck your mates.** 🏁

</div>
