# Danyalgil Dynamic Island 2.4.2

Version 2.4.2 makes the VS Code bridge quieter and keeps hover interactions reliable across changing panel sizes.

- Ignores npm lifecycle output such as `package@version build` and `package@version test` instead of presenting it as a choice.
- Terminal Bridge 1.0.6 is reloaded across every open VS Code window after installation.
- The island always collapses after the pointer leaves, even when expansion resized the panel underneath the mouse.
- New clean, product-focused screenshots and an updated integration section in the README.

## Highlights

- Signed with the Danyalgil & Danyalgil, Lda. Developer ID Application certificate.
- Notarized and accepted by Apple, with tickets stapled to both the app and DMG.
- Fixes “Always allow” by navigating the terminal selector and confirming with Enter.
- Decodes spaces correctly instead of displaying `+` in terminal questions.
- Ignores npm lifecycle output such as `package@version build/test` instead of presenting it as a choice.
- Automatic, Light and Dark modes with a persistent menu-bar preference.
- Roomier dashboard with grouped navigation, clearer section titles and adaptive cards.
- A permanent VS Code terminal tab with a polished empty state.
- Checks for updates automatically, verifies the ZIP checksum and code signature, installs in place and relaunches itself.
- Stays at the top-center of the primary monitor across extended-display and resolution changes.
- Lets terminal integrations present options or a text field and receive the answer without returning to VS Code.
- Keeps Foco, Tarefas and Cronômetro on one clean line in Portuguese.
- New Pomodoro, task list and stopwatch productivity center.
- Meeting reminder at T−5 and one-click Join action from T−2.
- Automatic conference-link detection for Meet, Zoom, Teams, Webex and more.
- Guided WhatsApp, Slack and Telegram notification connections.
- Camera and microphone activity indicators without content capture.
- Notification pause options for 15 minutes, 1 hour and 12 hours.
- Configurable hover-to-open delay: Instant, 1 second or 3 seconds.
- Redesigned media, calendar, notification and control layouts.
- Clean sound, brightness, Wi-Fi and Bluetooth cards with correct icons.
- Full English and Portuguese interface with automatic or manual selection.
- Reorganized menu bar with persistent feature settings.
- Automatic launch at login, enabled by default and adjustable from the menu bar.

## Installation

Download `DanyalgilDynamicIsland.dmg`, open it and drag the app into Applications.

The island opens automatically when you sign in to your Mac. You can change this at any time from the menu bar.

This release is signed with the Danyalgil & Danyalgil, Lda. Developer ID, notarized by Apple and distributed with stapled tickets on both the app and DMG. If an older download is blocked, right-click the app and choose Open, or run:

```bash
xattr -cr "/Applications/Danyalgil Dynamic Island.app"
open "/Applications/Danyalgil Dynamic Island.app"
```

## Privacy

Messaging integrations mirror notifications already delivered by macOS. The app never asks for WhatsApp, Slack or Telegram credentials. Camera and microphone indicators do not record content.
