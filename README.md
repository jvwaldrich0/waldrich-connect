<div align="center">

<img src="data/icon.svg" alt="" width="96">

# Waldrich Connect

**A window of dark and light glass for KDE Connect, on KDE Plasma 6.**

![KDE Plasma 6](https://img.shields.io/badge/KDE_Plasma-6-1D99F3?logo=kde&logoColor=white)
![Qt 6](https://img.shields.io/badge/Qt-6-41CD52?logo=qt&logoColor=white)
[![GPL-3.0-or-later](https://img.shields.io/badge/license-GPL--3.0--or--later-green)](LICENSE)

<a href="docs/demo.mp4"><img src="docs/demo.webp" alt="23-second tour: a notification is answered, the music of the phone is changed, a text message is written, a file is dropped on the window, the window gets narrow, and the dark and light glass" width="100%"></a>

<img src="docs/dark.webp" alt="A phone in dark glass: its battery, the music it plays, its notifications and what can be sent to it" width="860">
<img src="docs/light.webp" alt="The text messages of the phone in light glass" width="860">

</div>

Made to sit next to [Vitro](https://github.com/jvwaldrich0/vitro), [Waldrich Calculator](https://github.com/jvwaldrich0/waldrich-calculator) and [Waldrich Disks](https://github.com/jvwaldrich0/waldrich-disks). It works with any Plasma theme, and follows your colors and accent.

[KDE Connect](https://kdeconnect.kde.org) keeps doing the work. This is only a window for it, so your paired devices are already there, and the original one still works.

- **Overview**: battery, network, music with its cover, notifications that you can answer, and the commands of the device.
- **Send** files, text, links and the clipboard. Files can also be dropped on the window.
- **Messages**: read, search, answer and start conversations, with attachments.
- **Control**: a touchpad and a keyboard for the device, and slides.
- **Settings**: what each device may do, with the options of each plugin.
- **Any width**: in a narrow window, the devices and the open one take turns.

## Install

You need KDE Connect, Qt 6.9 or later, KConfig 6, KWindowSystem 6, KCoreAddons 6, CMake and a C++20 compiler. On Arch Linux:

```sh
sudo pacman -S --needed base-devel git cmake kdeconnect qt6-declarative qt6-svg qt6-tools kconfig kwindowsystem kcoreaddons
git clone https://github.com/jvwaldrich0/waldrich-connect
cd waldrich-connect
./install.sh
```

It installs for your user only, in `~/.local`. `./install.sh --remove` takes it out.

## Keyboard

| Keys | |
|---|---|
| `Ctrl+1` to `Ctrl+4` | The pages of the device |
| `Ctrl+O` | Send files |
| `Ctrl+R` | Look for devices |
| `Ctrl+,` | This computer |
| `Alt+Left` | Back to the devices, in a narrow window |

## Status

Early, and developed on one machine: Arch Linux, Plasma 6.7, Qt 6.12, X11. It was tested with the real daemon of KDE Connect 26.12 and [made-up devices](tests/README.md). Wayland hasn't been verified yet. The buttons that some Android notifications have aren't here, because KDE Connect doesn't tell other apps about them. The interface is in English, Portuguese and Spanish; the languages are in `i18n/`.

## License

[GPL-3.0-or-later](LICENSE). See [AUTHORS](AUTHORS) for the projects it relies on.
