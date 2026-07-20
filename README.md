<div align="center">

# 🏝️ Danyalgil Dynamic Island

### The iPhone's Dynamic Island, living on your Mac.

**Crafted by The Danyalgil Company**

![macOS](https://img.shields.io/badge/macOS-14%2B-blue?logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-5.9-orange?logo=swift&logoColor=white)
![Version](https://img.shields.io/badge/version-2.1-purple)
![License](https://img.shields.io/badge/license-MIT-green)

*Universal media controls • Glanceable notifications • Weather & calendar • Widgets • AirDrop through the notch*

</div>

---

## ✨ Features

| | |
|---|---|
| 🎵 **Universal media** | Album art, track info and controls for ANY app — YouTube Music in your browser, Spotify, Apple Music, YouTube… Works even on new macOS versions where Apple locked down media access. |
| 💬 **Glanceable notifications** | Slack, WhatsApp, Telegram, Messages, FaceTime, Mail and Gmail appear discreetly on the island. |
| 🌙 **Silent mode** | One click and nothing pops up during meetings and presentations. |
| 📅 **Calendar** | Today's and tomorrow's events, an alert 5 minutes before start, click to open Calendar. |
| 🌤️ **Weather** | Your city's temperature always in sight — no location permission needed. |
| ▦ **Widgets** | Clock, Wi-Fi, Bluetooth, battery, volume & brightness sliders and custom app shortcuts — keep your menu bar clean. |
| 📥 **Dropzone + AirDrop** | Drag files onto the notch and send them via AirDrop. |
| 🔋 **Indicators** | Charger connected, volume/brightness HUD, AirPods connected. |
| 🖥️ **Every Mac** | With a notch, the island anchors to it; without one, it becomes an elegant floating pill. |
| ⚡ **Native & light** | 100% Swift/SwiftUI, no Electron, minimal footprint. |
| 🔔 **Updates** | The island itself tells you when a new version lands on this page. |

## 📦 Installation

**1.** Download `DanyalgilDynamicIsland-instalador.zip` from the [Releases page](../../releases).

**2.** Unzip it and move **Danyalgil Dynamic Island.app** into **Applications**.

**3.** The app is not notarized by Apple yet, so allow the first launch — open Terminal and paste:

```bash
xattr -cr "/Applications/Danyalgil Dynamic Island.app"
open "/Applications/Danyalgil Dynamic Island.app"
```

*(no-Terminal alternative: right-click the app → Open → Open)*

**4.** Grant the permissions that unlock everything:

| Permission | Unlocks | Where |
|---|---|---|
| Full Disk Access | Notifications (Slack, WhatsApp…) | System Settings → Privacy & Security → Full Disk Access → **+** → Applications → Danyalgil Dynamic Island. Then relaunch the app. |
| Calendar | Calendar tab | The app asks on first launch — accept. |

**5.** Done! Hover over the notch (or the pill) and enjoy. The ✨ menu bar icon holds every option.

## 🕹️ Quick tips

Hover the notch to expand. Tabs: ♪ media • 📅 calendar • ▦ widgets • 📥 tray. The 🌙 button on top toggles silent mode. Drag any file onto the notch for the AirDrop tray. ✨ menu → "Add app to island…" creates your shortcuts.

Terminal tools can ping the island when they finish:

```bash
curl "http://127.0.0.1:9876/notify?app=Terminal&title=Done&color=green"
```

## 🔄 Updates

The app checks this page every 12 hours. When a new version ships, the island lets you know and the ✨ menu gets a "Download new version…" button that brings you right back here.

## 🛠️ Build from source

Requires macOS 14+ and Xcode:

```bash
git clone https://github.com/ricdanyalgil/danyalgil-dynamic-island.git
cd danyalgil-dynamic-island/DanyalgilDynamicIsland_1
./build_app.sh
```

---

<div align="center">

Made with 💜 by **The Danyalgil Company**

*Questions or ideas? Open an [issue](../../issues).*

</div>


## 🤝 Contributing

Contributions are very welcome! This project is young and there is a lot of fun work to do — new widgets, better animations, more notification sources, translations. Fork the repo, make your changes inside `DanyalgilDynamicIsland_1/` and open a pull request. Found a bug or have an idea? Open an [issue](../../issues). Every star ⭐ helps the project grow!
