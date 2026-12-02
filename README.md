# Icon Groups for Rainmeter

A desktop icon groups launcher for Rainmeter featuring translucent liquid-glass squircles, animated popup grids, per-folder accent tinting, and a WinForms Settings UI.

| Before | After |
| :---: | :---: |
| ![Desktop Before](Docs/desktop-before.png) | ![Desktop After](Docs/desktop-after.png) |

## Why I wanted to make it

A friend of mine called my desktop ugly and cluttered and I agreed.

## Features

### Desktop Folder Groups & Popups
* **Expandable Glass Popups:** Click any folder group to expand its shortcuts into a frosted Liquid Glass panel with smooth open/close animations.
* **Paginated Grid & Free Layout:**
  * **Paginated Grid:** Fixed `3x3` (9), `4x4` (16), or `5x5` (25) frames with a frosted `< 1 / N >` pager pill and mouse-wheel page turning when shortcuts exceed the frame.
  * **Free Layout:** `3 Cols`, `4 Cols`, or `5 Cols` displaying all shortcuts at once.
* **Dynamic Size Scaling:** Independent **Folder Icon Size** and **Popup Size** sliders (`60%–150%`, default `100%`) with live desktop folder scaling.
* **Multi-Monitor Edge Clamping:** Automatically detects monitor work areas and flips or clamps popups so they never clip off-screen.
* **Quick Hide / Show:** Toggle visibility of all desktop folder groups in one click from `Launcher.ini`.

### Appearance & Customization
* **Per-Folder Styling:** Customize each folder's glass accent tint and custom folder icon, or use the automatic 2×2 shortcut preview / Stacked Glass Deck.
* **Global Appearance Controls:** Configure Liquid Glass opacity, folder icon styles, shortcut hover feedback, single-click selection styles, and open/close animations.
* **Full Unicode Support:** Generated `Folder.ini` skins are saved as UTF-16 LE with BOM so symbols like `®` and `™` render and launch cleanly.

### Settings Manager & Shortcut Management
* **Single-Instance Settings UI:** Built-in WinForms manager (`FolderManager.ps1`) with dark/light theme support, instant cross-folder search, and zero console flash via `RunHidden.js`.
* **Drag-and-Drop Reordering:** Rearrange shortcuts inside a folder (or folders in **All Folders**) with live insertion indicators, drag shortcuts onto sidebar folders to move them, or drop files and Windows folders directly from Explorer.
* **Auto-Loading New Folders:** Newly created folders automatically rescan, load onto your desktop at an open grid position, and preserve their desktop coordinates when renamed.
* **Broken Shortcut Detection & Recovery:** Moved or uninstalled targets display a dimmed icon with a red `!` badge in both the desktop popup and Settings, with a **Broken Shortcut** dialog offering **Relocate...** and **Remove Shortcut**.

| Settings Overview | Folder View | Appearance Settings |
| :---: | :---: | :---: |
| ![Settings UI](Docs/settings-ui.png) | ![Folder View](Docs/settings-ui-folder.png) | ![Style Settings](Docs/style-settings.png) |

## Requirements

- Windows 10 / 11
- [Rainmeter](https://www.rainmeter.net/)

## Installation

### Option 1: `.rmskin` Package (Recommended)

1. Download the latest `.rmskin` file from the **Releases** page.
2. Double-click the `.rmskin` file to install it in Rainmeter (`IconGroups\Launcher.ini` loads automatically).
3. Click **Open folder browser** on the launcher skin to start configuring folders.

### Option 2: Manual Installation

1. Unload any active `IconGroups` skins.
2. Copy the `IconGroups` folder into your Rainmeter skins directory:

   ```text
   %USERPROFILE%\Documents\Rainmeter\Skins\
   ```

3. Open **Manage Rainmeter**, click **Refresh all**, and load `IconGroups\Launcher.ini`.
4. Click **Open folder browser** to manage folders and shortcuts.

## Screenshots and screen recordings

### Popup animations

https://github.com/user-attachments/assets/9b8c69e9-0c02-4f7b-a9f2-09082804df3e

## Icon Hover animations

https://github.com/user-attachments/assets/0739f51d-e346-4b3f-8b32-0e34620c5609

## Icon Click animations

https://github.com/user-attachments/assets/12c6d134-09a8-4923-ab91-25df8d0559b2

### Drag & Drop shortcuts

https://github.com/user-attachments/assets/60a4a450-50d7-4ddd-bb9f-df77362198b6

### Folder tint color options

https://github.com/user-attachments/assets/8062b525-322e-4c9c-a8d2-fabbd581699e

## Regenerating folders from `Data.json`

Rebuild all `Folder.ini` files from `@Resources\Data.json` (keeps existing icons):

```pwsh
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "$HOME\Documents\Rainmeter\Skins\IconGroups\@Resources\Scripts\FolderManager.ps1" -Action ResetLayout
```

Rebuild all `Folder.ini` files and re-extract shortcut icons:

```pwsh
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "$HOME\Documents\Rainmeter\Skins\IconGroups\@Resources\Scripts\FolderManager.ps1" -Action Initialize
```

## Release process

Pushing a version tag triggers GitHub Actions to build the `.rmskin` package and publish a GitHub Release:

```bash
git tag v1.0.0
git push origin v1.0.0
```
