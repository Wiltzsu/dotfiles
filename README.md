# dotfiles

My WezTerm config for macOS and Linux.

## Install

```sh
git clone git@github.com:Wiltzsu/dotfiles.git ~/dotfiles
ln -s ~/dotfiles/.wezterm.lua ~/.wezterm.lua
```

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
