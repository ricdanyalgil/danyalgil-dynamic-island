<div align="center">

# 🏝️ Danyalgil Dynamic Island

### The iPhone's Dynamic Island, living on your Mac.

*Crafted by The Danyalgil Company*

[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-0A84FF?logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Swift 5.9](https://img.shields.io/badge/Swift-5.9-F05138?logo=swift&logoColor=white)](https://swift.org/)
[![Version 2.4.1](https://img.shields.io/badge/version-2.4.1-8B5CF6)](../../releases/latest)
[![English + Portuguese](https://img.shields.io/badge/languages-EN%20%7C%20PT-22C55E)](#languages)
[![MIT License](https://img.shields.io/badge/license-MIT-white)](LICENSE)

[Download the latest release](../../releases/latest) · [View the product page](https://ricdanyalgil.github.io/danyalgil-dynamic-island/) · [Report an issue](../../issues)

**Universal media controls • Glanceable notifications • Weather & calendar • Widgets • AirDrop through the notch**

</div>

---

## See it on a real Mac

<p align="center">
  <img src="docs/screenshots/media-on-mac.png" alt="Universal media controls in Danyalgil Dynamic Island" width="960">
</p>

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/productivity-on-mac.png" alt="Pomodoro productivity center on macOS"></td>
    <td width="50%"><img src="docs/screenshots/controls-on-mac.png" alt="Clean sound, brightness, Wi-Fi, Bluetooth, weather and clock controls"></td>
  </tr>
  <tr>
    <td align="center"><strong>Focus, tasks and stopwatch</strong></td>
    <td align="center"><strong>Clean system controls</strong></td>
  </tr>
</table>

<details>
  <summary><strong>See the island at rest</strong></summary>
  <br>
  <img src="docs/screenshots/mac-desktop.png" alt="Danyalgil Dynamic Island in its compact state on macOS">
</details>

## Why Danyalgil Dynamic Island?

Most notch utilities stop at decoration. Danyalgil Dynamic Island turns that space into a compact control center that stays out of the way until you need it.

| Experience | What it does |
|---|---|
| 💻 **VS Code terminals** | Shows active project sessions and lets you answer terminal questions — including Allow once, Always allow, Deny and custom text — without leaving the island. |
| 🌓 **Adaptive appearance** | Automatic, Light and Dark modes with semantic colors, cleaner cards and a notch-safe light theme. |
| 🎵 **Universal media** | Artwork, track details, progress and playback controls for Apple Music, Spotify, browsers, YouTube and more. |
| 📅 **Calendar & meetings** | Warns 5 minutes before an event and reveals a one-click **Join** action 2 minutes before Meet, Zoom, Teams, Webex and other online meetings. |
| ✅ **Productivity center** | Pomodoro focus/break sessions, a persistent task list and a stopwatch. Running timers remain visible in the compact island. |
| 💬 **Messaging apps** | Guided notification connections for WhatsApp, Slack and Telegram, with individual on/off controls. |
| 🔕 **Notification control** | Pause island notifications for 15 minutes, 1 hour or 12 hours, then resume whenever you like. |
| 🎛️ **Clean controls** | Sound, brightness, Wi-Fi, Bluetooth, battery, clock, weather and custom app shortcuts. |
| 🟢 **Privacy indicators** | Detects when another app is using the camera or microphone and shows a visual mic activity indicator — without capturing content. |
| 📥 **Dropzone + AirDrop** | Drop files on the notch and send them with AirDrop. |
| 🌙 **Silent mode** | Temporarily keeps messages and popups out of sight during focused work or meetings. |
| ⚡ **Native and light** | Built with Swift and SwiftUI. No Electron, no browser runtime. |

## What is new in 2.4.1

- Terminal prompts now decode spaces correctly, use friendly labels and reliably select “Always allow”.
- New Automatic, Light and Dark appearance modes, selectable from the menu bar.
- A roomier, cleaner dashboard with grouped navigation, section titles and adaptive cards.
- The VS Code terminal section is always available and now includes a polished empty state.
- Automatic background update checks, verified downloads, in-place installation and automatic relaunch.
- The island remains anchored to the primary display when monitors or resolutions change.
- Interactive terminal questions with choices and typed answers directly in the island.
- Productivity tabs now stay on one clean line in both English and Portuguese.
- Redesigned notification cards with clear hierarchy and actions.
- 5-minute meeting reminders and a persistent Join action from T−2 until the event ends.
- Conference-link detection for Google Meet, Zoom, Teams, Webex, Jitsi, Whereby and more.
- Pomodoro, tasks and stopwatch in a dedicated productivity tab.
- Camera and microphone activity indicators.
- Guided WhatsApp, Slack and Telegram notification connections.
- Notification snooze controls for 15 minutes, 1 hour and 12 hours.
- Configurable hover delay: Instant, 1 second or 3 seconds.
- A cleaner control center with correct Wi-Fi, Bluetooth, sound and brightness icons.
- Full English and Portuguese interface with Automatic or manual language selection.
- A reorganized menu bar with feature groups and persistent preferences.
- Automatic launch at login, enabled by default and adjustable from the menu bar.

## Installation

1. Download **`DanyalgilDynamicIsland.dmg`** from the [latest release](../../releases/latest).
2. Open the DMG and drag **Danyalgil Dynamic Island** into **Applications**.
3. Right-click the app and choose **Open** on first launch.

Release builds are signed with **Developer ID Application: Danyalgil & Danyalgil, Lda.**, notarized by Apple and distributed with a stapled notarization ticket. macOS should therefore open the app normally after it is copied to Applications. For troubleshooting an older download, right-click the app and choose **Open** or run:

```bash
xattr -cr "/Applications/Danyalgil Dynamic Island.app"
open "/Applications/Danyalgil Dynamic Island.app"
```

## Permissions

The app asks only for permissions required by the features you use.

| Permission | Used for |
|---|---|
| **Calendar** | Today/tomorrow events, meeting reminders and Join links. |
| **Full Disk Access** | Mirroring macOS Notification Center items from WhatsApp, Slack, Telegram, Mail and supported apps. |
| **Bluetooth** | Reading and controlling Bluetooth from the controls tab. |
| **Location** | Displaying the current Wi-Fi network name when macOS requires location authorization. |

Camera and microphone indicators read device activity state. They do not record video, audio, chats or credentials.

## Menu bar settings

The ✨ menu keeps advanced controls out of the main interface:

- Toggle meeting alerts, privacy indicators and productivity tools.
- Connect and independently enable WhatsApp, Slack and Telegram.
- Pause notifications for 15 min, 1 h or 12 h.
- Choose Instant, 1 s or 3 s hover-to-open delay.
- Select Automatic, English or Português.
- Choose Automatic, Light or Dark appearance.
- Keep **Open at Login** enabled so the island is ready as soon as you sign in to your Mac.
- Add custom application shortcuts.
- Check for updates and open privacy settings.

## Languages

The interface is available in:

- 🇬🇧 English
- 🇵🇹 Português

Choose **Automatic (macOS)** or select a language manually from ✨ → **Language / Idioma**. The preference changes the interface immediately and is remembered across launches.

## Terminal integration

For automatic VS Code session and question integration, download
`Danyalgil-Dynamic-Island-Terminal-Bridge-1.0.5.vsix` from the
[latest release](../../releases/latest), then install it with:

```bash
code --install-extension Danyalgil-Dynamic-Island-Terminal-Bridge-1.0.5.vsix --force
```

Run **Developer: Restart Extension Host** once from the VS Code Command Palette.
The bridge stays on `127.0.0.1`, never sends terminal content over the internet,
and deliberately ignores password, passphrase, secret and token prompts.

Build tools and scripts can send a notification to the island through the local-only event server:

```bash
curl "http://127.0.0.1:9876/notify?app=Terminal&title=Build%20complete&color=green"
```

Terminal tools can also wait for a choice or a typed response directly in the island. The helper prints the answer to standard output, so the calling tool can continue without bringing VS Code to the foreground:

```bash
ANSWER=$(scripts/notch-notify --prompt "Deploy where?" "Staging" "Production")
BRANCH=$(scripts/notch-notify --input "Branch name" "feature/my-change")
```

Use `--select` instead of `--prompt` when custom text should not be allowed. Integrations can also call `GET /prompt` directly with URL-encoded `title`, `options` (a JSON string array), `input`, `body`, and `placeholder` parameters. The request remains open until the question is answered or cancelled.

## Build from source

Requirements: macOS 14+, Xcode and Swift 5.9+.

```bash
git clone https://github.com/ricdanyalgil/danyalgil-dynamic-island.git
cd danyalgil-dynamic-island
./build_app.sh
```

The script produces:

- `Danyalgil Dynamic Island.app`
- `DanyalgilDynamicIsland.dmg`
- `DanyalgilDynamicIsland-instalador.zip`

## Contributing

Ideas, fixes and translations are welcome. Open an [issue](../../issues) or submit a pull request. Please keep the experience native, lightweight and privacy-conscious.

---

<div align="center">

Crafted with 💜 by **The Danyalgil Company**

[Latest release](../../releases/latest) · [Product page](https://ricdanyalgil.github.io/danyalgil-dynamic-island/) · [License](LICENSE)

</div>
