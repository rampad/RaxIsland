<div align="center">

# 🏝️ RaxIsland

**English · [Español](README.es.md)**

**A dynamic island for your Mac's notch, with a pixel-art pet that lives through your dev day.**

It tells you when a build finishes, when Claude Code is done or needs you, and when your Mac is struggling,
all without leaving the menu bar.

![RaxIsland panel open](docs/panel.png)

<img src="docs/estados.gif" alt="The pet in different moods" width="560">

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black?logo=apple)
![Swift](https://img.shields.io/badge/Swift-5.9-F05138?logo=swift&logoColor=white)
![No dependencies](https://img.shields.io/badge/dependencies-0-brightgreen)
![MIT License](https://img.shields.io/badge/license-MIT-blue)

[raxorin.com/raxisland](https://raxorin.com/en/raxisland/)

</div>

---

## ✨ What it does

- 🐱 **A pet that reacts.** Cat, ghost, frog, robot or octopus, in six colors. It gets to work while Claude answers, celebrates with confetti when you chain three good builds, fumes after three failures in a row, falls asleep when you step away and yawns late at night. Click it to give it a pat. ♥
- 🔔 **Alerts in the notch.** When a long command finishes, the island expands with the result. If several arrive, they queue up (`+2`). If you're already looking at the terminal, the alert is kept without interrupting you.
- 🤖 **Claude Code integration.** Shows the current turn with a timer and tells you when it's done or when Claude asks for permission.
- 💓 **System health at a glance.** A dot that beats faster the more CPU is in use, and a halo when the Mac is under strain. Open the panel to see CPU, memory pressure, battery and temperature.
- 🪶 **Lightweight.** Animations pause when the screen is off or locked, the mouse is tracked with events (no polling) and "Reduce motion" is respected.

<p align="center"><img src="docs/aviso.png" alt="Alert for a finished build" width="820"></p>

At rest, the island blends into the notch: the pet on one side and the heartbeat on the other.

<p align="center"><img src="docs/reposo.png" alt="RaxIsland at rest" width="820"></p>

## 📦 Install

You need macOS 14 or later and the Swift toolchain (`xcode-select --install` is enough, no Xcode needed).

```sh
git clone https://github.com/rampad/RaxIsland.git
cd RaxIsland
scripts/install.sh
```

This builds RaxIsland, installs it in `~/Applications/RaxIsland.app` and creates the `raxisland` command in `~/.local/bin`, no sudo. To remove it, run `scripts/install.sh --uninstall`.

> It also works on Macs without a notch: RaxIsland draws one as tall as the menu bar.

## 🚀 Usage

### From the terminal

```sh
raxisland run -- cargo build --release   # run it and get an alert when it ends (success or failure)
raxisland notify "Deploy ready" --kind success --body "v1.2 in production"
raxisland config                         # show which settings the CLI is using
```

### Automatic alerts for long commands (zsh)

Add this to `~/.zshrc`:

```sh
source ~/Applications/RaxIsland.app/Contents/Resources/raxisland.zsh
```

Any command that takes longer than 15 s (configurable in settings) will alert you when it finishes. Interactive programs such as `vim`, `ssh`, `less`, `htop`, REPLs and `npm run dev` are ignored automatically, and Ctrl-C doesn't count as a failure. To ignore more:

```sh
RAXISLAND_IGNORE+=(k9s)                    # programs
RAXISLAND_IGNORE_PATTERNS+=('make watch*') # full-command patterns
source ~/Applications/RaxIsland.app/Contents/Resources/raxisland.zsh
```

### Claude Code

Add these hooks to `~/.claude/settings.json`:

```json
{
  "hooks": {
    "UserPromptSubmit": [{ "hooks": [{ "type": "command", "timeout": 5,
      "command": "\"$HOME/Applications/RaxIsland.app/Contents/MacOS/RaxIsland\" claude-hook 2>/dev/null || true" }] }],
    "Stop": [{ "hooks": [{ "type": "command", "timeout": 5,
      "command": "\"$HOME/Applications/RaxIsland.app/Contents/MacOS/RaxIsland\" claude-hook 2>/dev/null || true" }] }],
    "Notification": [{ "hooks": [{ "type": "command", "timeout": 5,
      "command": "\"$HOME/Applications/RaxIsland.app/Contents/MacOS/RaxIsland\" claude-hook 2>/dev/null || true" }] }]
  }
}
```

The pet gets to work as soon as you send a message. It alerts you if the turn lasted longer than the minimum and when Claude needs permission.

### Settings

Hover over the notch and click ⚙︎, or open RaxIsland.app again. There you pick the pet's species, color and name, how long it takes to fall asleep, the minimum seconds before alerting, the sound, system alerts and whether RaxIsland opens at login.

> The app's interface is in Spanish for now.

## 🛠️ Development

```sh
scripts/build.sh     # build and package build/RaxIsland.app
scripts/test.sh      # Swift Testing tests + zsh hook tests
scripts/install.sh   # build and install the current version
```

```
Sources/RaxIsland/
├── main.swift          a single binary: the app or the CLI depending on the arguments
├── AppDelegate.swift   panel over the notch, mouse, screen off/locked
├── IslandModel.swift   state: island mode, mood, alert queue, tasks, streaks
├── NotchView.swift     notch shape, heartbeat, alert and open panel
├── PetView.swift       14×10 sprites and animations for each state
├── SystemMonitor.swift CPU, memory, battery, temperature, activity
├── CLI.swift           notify · run · shell-done · claude-hook · config
├── DevEvent.swift      cross-process alerts (DistributedNotificationCenter)
└── Settings.swift      settings window
```

The CLI and the app talk through `DistributedNotificationCenter`, so there's no server, port or dependencies. If RaxIsland isn't running, the CLI falls back to a regular macOS notification.

## 📄 License

MIT, see [LICENSE](LICENSE).
