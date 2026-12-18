# thor-window-menu

Focused-window action menu for [niri](https://github.com/YaLTeR/niri) on the AYN Thor (dual-screen handheld), shown as a
[Noctalia](https://noctalia.dev) panel.

Open it from the Thor's QuickAccess ("...") button (e.g. `Mod+Q`) or bind it to any key. The menu adapts to the focused
window's screen and state.

## What it does

- Shows the window title, app, current screen and state (Windowed / Maximized / Floating).
- **Send to top** / **Send to bottom**, depending on where the window currently is.
- **Maximize** / **Restore** using niri's maximize-to-edges (no fullscreen).
- **Close window** sends niri's graceful `close-window` request.
- Touch works directly on the buttons; tapping outside closes the panel.
- Toggling the menu again (`Super+Q` / QuickAccess) closes it.

While the menu is open, keyboard and desktop-pad input are captured:

| Input | Action |
| --- | --- |
| Up / Down | Send the window to the other screen |
| Left / Right | Maximize / Restore |
| Enter (pad A) | Close the window |
| Escape | Close the menu |

The outputs are hardcoded for the Thor: `DSI-2` = top screen, `DSI-1` = bottom screen. Change `TOP_OUTPUT` /
`BOTTOM_OUTPUT` in `noctalia-plugin/thor-window-menu/menu.luau` for other connector names.

## Parts

- `thor-window-menu`: Python helper. Captures the focused window id before the Noctalia panel takes focus, then toggles
  the panel through `noctalia msg panel-toggle`.
- `noctalia-plugin/thor-window-menu/`: the Noctalia plugin (`plugin.toml`, `menu.luau`).

## Requirements

- niri (`niri msg --json` must work)
- Noctalia Shell with plugin API 42 or newer
- `python3` on `PATH`
- The helper on `PATH` (or call it by absolute path in the niri bind)

## Install

```sh
git clone https://github.com/theodotdot/thor-window-menu.git
cd thor-window-menu

install -Dm755 thor-window-menu ~/.local/bin/thor-window-menu
ln -s "$PWD/noctalia-plugin/thor-window-menu" ~/.local/share/noctalia/plugins/thor-window-menu
noctalia msg plugins enable theodotdot/thor-window-menu
```

If `~/.local/share/noctalia/plugins/thor-window-menu` already exists, replace the symlink (or copy the directory instead
of symlinking).

Bind it in niri, in `config.kdl`:

```kdl
Mod+Q repeat=false { spawn-sh "$HOME/.local/bin/thor-window-menu"; }
```

The Thor's QuickAccess ("...") button already emits `Mod+Q` with the niri InputPlumber profile, so that bind opens the
menu on the QuickAccess button. (With `RB` held, the desktop-mode d-pad sends `Super+arrows`; plain d-pad arrows and
A/Enter drive the menu while it is open.)

Check the plugin with:

```sh
noctalia plugins lint ~/.local/share/noctalia/plugins/thor-window-menu
```

## Usage

Point at a window and open the menu. The helper records that window's id, so clicking or using the pad/keyboard acts on
the same window even though the panel itself takes niri's keyboard focus while open. Close the panel with Escape, an
outside tap, the trigger again, or by choosing an action.

## License

MIT, see [LICENSE](LICENSE).
