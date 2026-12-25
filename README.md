# Scratchpad · macOS Menu Bar Notepad

[简体中文](README.cn.md)

Scratchpad is a macOS menu bar notepad for quick notes. A global keyboard shortcut brings up an always-on-top window for writing Markdown and pasting screenshots while you work in other apps.

## Features

- Organize notes in tabs with Markdown and code syntax highlighting, automatic list continuation, and inline images.
- Preview Mermaid diagrams in a separate window that updates as you edit and works offline.
- Save notes automatically to `~/Library/Application Support/Scratchpad/tabs.plist` and restore your tabs and window position on launch.

## Usage

1. Press `Shift + Command + D` to show or focus the notes window. Press it while the window is focused to save and hide it.
2. Click `+` or press `Command + T` to add a tab, click the active tab’s name to rename it, or drag tabs to reorder them.
3. Press `Command + V` to paste an image or screenshot, and `Command + S` to save manually.
4. Place the cursor inside a fenced `mermaid` code block and press `Option + Command + M` to preview the diagram.

To change the global shortcut or appearance, open the Scratchpad menu bar icon. The **主题模式** (Theme Mode) submenu switches directly between **暗黑 / 明亮 / 默认 / 跟随系统** (Dark / Light / Default / Follow System) and remembers the choice; **设置…** (Settings) also exposes the same options. Click the shortcut field, press the new key combination, then click **保存** (Save).

## Build and run

Requires macOS 13 or later and Swift 5.9 or later with the macOS SDK from Xcode or Xcode Command Line Tools.

```sh
bash scripts/build-app.sh
open dist/Scratchpad.app
```

The script builds an ad-hoc signed app bundle for local use and includes the Mermaid renderer. Use `swift build` for a development build and `swift test` to run the tests.
