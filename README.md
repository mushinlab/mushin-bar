# Mushin Bar

A small macOS menu bar toolkit with three tools: an app launcher, a short clipboard history, and a fix for text typed in the wrong keyboard layout.

![Mushin Bar](docs/screenshot.png)

## Features

- **App search.** Press ⌥Space, type a few letters, then press Enter or Space to open the app. If you type in the wrong layout, the query is still matched.
- **Clipboard history.** The last 4 things you copied, shown right of the app list. Copies from password managers are not kept.
- **Fix Layout.** Converts the selected text to your other layout, key by key (`Ghbdtn` → `Привет`). Run it from the button in the panel or from an optional hotkey.

The app lives only in the menu bar. It has no Dock icon and does not appear in ⌘Tab.

## Keys

| Key | Action |
| --- | --- |
| ⌥Space | Show or hide the panel (can be changed in Settings) |
| ↑ ↓ | Move through the current column |
| ← → | Switch between Fix Layout, apps and clipboard |
| Enter / Space / click | Open the app, copy the clipboard item, or fix the layout |
| Esc | Close the panel |

## Settings

Open Settings from the menu bar icon to:

- turn on Open at login;
- change the search hotkey;
- choose the two layouts for Fix Layout and give it its own hotkey;
- hide apps from search.

Fix Layout copies and pastes the selection for you, so it needs Accessibility access (System Settings → Privacy & Security → Accessibility).

## Install

1. Download `MushinBar-1.0.0.zip` from [Releases](https://github.com/mushinlab/mushin-bar/releases).
2. Unzip it and move **Mushin Bar.app** to `/Applications`.

The app is not notarized, so macOS blocks it on first launch. Allow it in System Settings → Privacy & Security → Open Anyway, or run:

```sh
xattr -dr com.apple.quarantine "/Applications/Mushin Bar.app"
```

Requires macOS 13 or later.

## Build from source

You need the Xcode command line tools (Swift 5.9 or later).

```sh
./build.sh            # builds build/Mushin Bar.app
./build.sh --install  # also installs it to /Applications and launches it
swift test            # runs the tests
```

`build.sh` signs the app with a local code signing certificate named `Mushin Bar Dev`. Signing with a fixed certificate means macOS keeps the Accessibility permission across rebuilds. To build without that certificate, change `--sign "Mushin Bar Dev"` to `--sign -` for ad-hoc signing.
