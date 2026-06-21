# nubsot — `ns`

**Universal Linux screenshot CLI** — bind any key to capture a region or fullscreen, and it persists across reboots. Works on Hyprland, Sway, X11, GNOME, KDE, and more.

```bash
curl -fsSL https://raw.githubusercontent.com/subhradeepsarkae-ai/nubsot/main/install.sh | sh
```

## Features

- **One command** to bind a key and start taking screenshots — no config files to edit
- **Persists across reboots** — bind once, works forever (even after power off/on)
- **Auto-detects your environment** — Hyprland, Sway, X11, GNOME, KDE, Wayland, etc.
- **Clipboard integration** — screenshot is copied automatically (`wl-copy` / `xclip`)
- **Desktop notifications** — `notify-send` on capture
- **Saves to** `~/Pictures/Screenshots/ns_YYYY-MM-DD_HHMMSS.png`

## Usage

```bash
ns <key> --select              Bind key for region capture
ns <key> --full                Bind key for fullscreen capture
ns list                        List active bindings
ns remove <key>                Remove a binding
ns restore                     Re-apply all saved bindings
ns --select                    Take a region screenshot now
ns --full                      Take a fullscreen screenshot now
```

### Examples

```bash
ns ctrl+i --select              # Ctrl+I → region select
ns ctrl+o --full                # Ctrl+O → fullscreen
ns super+shift+s --select       # Super+Shift+S → region select
ns list                         # See what's bound
ns remove ctrl+i                # Unbind Ctrl+I
```

### Key format

Keys are written as `modifier+modifier+key` — lowercase. Supported modifiers: `ctrl`, `alt`, `super`, `shift`.

| Example | Result |
|---------|--------|
| `ctrl+i` | Ctrl + I |
| `super+shift+s` | Super + Shift + S |
| `alt+shift+3` | Alt + Shift + 3 |

## Installation

### Quick install (curl pipe)

```bash
curl -fsSL https://raw.githubusercontent.com/subhradeepsarkae-ai/nubsot/main/install.sh | sh
```

### Manual install

```bash
cp ns.sh ~/.local/bin/ns && chmod +x ~/.local/bin/ns
```

## Supported environments

| Environment | Screenshot tool | Keybinding | Persistence |
|-------------|----------------|------------|-------------|
| Hyprland | `grim` + `slurp` | `hyprctl` + `hyprland.conf` | Auto-added to hyprland.conf |
| Hyprland (ML4W) | `grim` + `slurp` | `custom.lua` via `hl.bind()` | Written to custom.lua |
| Sway | `grim` + `slurp` | `swaymsg` | Runtime only (PRs welcome) |
| X11 | `maim` / `import` | `xbindkeys` | Written to ~/.xbindkeysrc |
| GNOME | `gnome-screenshot` | `gsettings` | Persisted via dconf |
| KDE | `spectacle` | Manual | Manual instructions printed |

## How it works

1. **`ns ctrl+i --select`** parses the key combo, detects your environment, and applies the binding live
2. The binding is saved to `~/.config/nubsot/bindings.conf`
3. A helper script is generated at `~/.config/nubsot/helper.sh` — this is what the keybinding executes
4. For Hyprland, `~/.config/nubsot/hyprland.conf` is generated and automatically sourced from your `hyprland.conf`
5. On every reboot, your Hyprland config loads the nubsot file — bindings are restored automatically

## Uninstall

```bash
rm -f ~/.local/bin/ns
rm -rf ~/.config/nubsot
# Optional: remove source line from ~/.config/hypr/hyprland.conf
```

## License

MIT
