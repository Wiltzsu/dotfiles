# dotfiles

My WezTerm and VSCodium config for macOS and Linux.

## Install

```sh
git clone git@github.com:Wiltzsu/dotfiles.git ~/dotfiles
ln -s ~/dotfiles/.wezterm.lua ~/.wezterm.lua
```

### VSCodium (Linux)

Install VSCodium from the distro package, not Flatpak (Flatpak keeps its config
under `~/.var/app/`). Then link the config and install the extensions:

```sh
ln -sf ~/dotfiles/vscodium/keybindings.json ~/.config/VSCodium/User/keybindings.json
ln -sf ~/dotfiles/vscodium/settings.json    ~/.config/VSCodium/User/settings.json
xargs -n1 codium --install-extension < ~/dotfiles/vscodium/extensions.txt
```

After adding an extension, refresh the list:

```sh
codium --list-extensions > ~/dotfiles/vscodium/extensions.txt
```

### VSCodium (macOS)

Back up the current settings if there are any, then link the shared settings and the macOS shortcuts:

```sh
cd ~/Library/Application\ Support/VSCodium/User
[ -e settings.json ] && mv settings.json settings.json.bak
[ -e keybindings.json ] && mv keybindings.json keybindings.json.bak
ln -s ~/dotfiles/vscodium/settings.json settings.json
ln -s ~/dotfiles/vscodium/keybindings.macos.json keybindings.json
```

Don't link the Linux `keybindings.json`. Its Alt shortcuts would override
Option+Left/Right, which jumps between words on macOS.

## Local settings

Machine-specific settings go in `~/.wezterm.local.lua`, which is not in this repo.
It returns a function that gets the config:

```lua
return function(config)
  -- e.g. extra hyperlink rules
end
```

## Highlights

- Alt on Linux does what Cmd does on macOS (copy, paste, tabs, zoom, search),
  so the shortcuts below are the same on both
- Theme follows the system light/dark mode (Tokyo Night when dark)
- Cmd+click opens links
- Copy mode (Cmd+Shift+C): Cmd+Left/Right jump to line start/end, Shift+Up/Down move 5 lines,
  y copies without the left margin, Shift+Y copies as one line
- Ctrl+- sends Ctrl+_ (nano Go To Line)
- Cmd++ zooms in on non-US keyboard layouts
