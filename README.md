<p align="center">
  <img src="docs/icon.png" width="128" alt="Ebbly icon">
</p>

<h1 align="center">Ebbly</h1>

<p align="center">
  A small macOS menu bar app that shows what is running, how much memory each app really uses,
  and quits apps one by one, by group, or all at once.
</p>

<p align="center">
  <img src="docs/screenshot-light.png" width="384" alt="Ebbly in light mode">
  <img src="docs/screenshot-dark.png" width="384" alt="Ebbly in dark mode">
</p>

## Why

Ebbly was built on an 8 GB MacBook Air that kept freezing under load. Activity Monitor shows
dozens of helper processes; Ebbly shows each app once, with the memory of all its helpers added
up (Chrome, Electron apps, Claude and the like), so you can see what to quit.

## Features

- **Real memory per app.** Each app's footprint includes its child helper processes.
- **Memory ring.** System memory in use, green / orange / red.
- **Automatic groups.** Apps are grouped as Development, Browsers, Communication, Office, Media,
  Utilities or Other, from known bundle IDs and each app's declared category. One click quits a group.
- **"No windows" group.** Apps whose windows you closed but that are still running in the background.
- **Lock.** Locked apps are never touched by group quits or "Quit all".
- **Quit one, a selection, or everything.** Right-click a row for Force quit or Bring to front.
- **English and Turkish.** Follows the system language by default; switchable in Settings.
- **Launch at login**, no Dock icon, about 75 MB of memory.

## Requirements

- macOS 14 Sonoma or later, Apple silicon
- To build: Xcode Command Line Tools (`xcode-select --install`). Xcode itself is not needed.

## Build and install

```bash
git clone https://github.com/uaxda/ebbly.git
cd ebbly
./build.sh
open ~/Applications/Ebbly.app
```

`build.sh` draws the icon, compiles with `swiftc`, signs ad-hoc and copies the app to
`~/Applications`. Run it again after any change.

## Permissions and privacy

Ebbly asks for no permissions. It reads the list of running apps, process memory
(`proc_pid_rusage`) and which apps have windows (`CGWindowListCopyWindowInfo`, without window
titles, so no Screen Recording permission). Quitting uses `NSRunningApplication.terminate()`,
the same as choosing Quit from the app's menu: apps with unsaved work will ask you first.
Ebbly makes no network requests and collects nothing.

## Why it is not on the App Store

App Store apps must run in the App Sandbox. Tested inside the sandbox, Ebbly could still list
apps, read their windows and read system memory, but it could **not** read other apps' memory
and could **not** quit them. Without those, it would be a different app.

## Project layout

```
Sources/App.swift      Menu bar entry point
Sources/Model.swift    Running apps, categories, memory and window metrics
Sources/Views.swift    SwiftUI interface
Sources/Strings.swift  English and Turkish UI text
tools/make-icon.swift  Draws the app icon
build.sh               Build, sign and install
```

## Status

A personal project shared as is. Issues and pull requests are welcome, but there is no
promise of maintenance.

## License

[MIT](LICENSE)
