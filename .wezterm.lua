-- Universal WezTerm config for macOS and Linux
local wezterm = require 'wezterm'
local act = wezterm.action
local config = wezterm.config_builder()

local is_mac = wezterm.target_triple:find('darwin') ~= nil

-- Main modifier: Cmd on macOS, Alt on Linux (the key in Cmd's place on a PC
-- keyboard; Super is taken by the desktop, plain Ctrl by the shell). Alt combos
-- bound below no longer reach the shell (e.g. Alt+F forward-word).
local mod = is_mac and 'CMD' or 'ALT'

-- Font: Ubuntu Sans Mono, with fallbacks if a machine does not have it
config.font = wezterm.font_with_fallback {
  'JetBrains Mono',
  'Ubuntu Sans Mono',
  'Ubuntu Mono',
  'DejaVu Sans Mono',
}
config.font_size = 12.0

-- Blinking bar cursor that switches on/off sharply (the default fades)
config.default_cursor_style = 'BlinkingBar'
config.cursor_blink_ease_in = 'Constant'
config.cursor_blink_ease_out = 'Constant'

-- Crisper text on non-Retina screens: subpixel rendering, like iTerm's sharp look
config.freetype_render_target = 'HorizontalLcd'

-- Theme follows the system light/dark mode (macOS Appearance, or the Linux
-- desktop setting via the XDG portal; defaults to light if it can't be read)
local dark = wezterm.gui.get_appearance():find('Dark') ~= nil

-- Based on the iTerm Default profile
local light_colors = {
  background = '#fafafa',
  foreground = '#000000',
  cursor_bg = '#101010',
  cursor_fg = '#fafafa',
  cursor_border = '#101010',
  selection_bg = '#b4d5fe',
  -- Selected text keeps its own color (paths, prompt) instead of turning black
  selection_fg = 'none',
  ansi = { '#14191e', '#b43c2a', '#107c10', '#8a6000', '#2744c7', '#c040be', '#0069a8', '#8a8a8a' },
  -- Darker than the iTerm originals so they stay readable on the light background
  brights = { '#686868', '#c2413b', '#15803d', '#9a6b00', '#4f5bd5', '#b03ab0', '#0a6fb0', '#6e6e6e' },
}

if dark then
  config.color_scheme = 'Tokyo Night'
else
  config.colors = light_colors
  -- Bold text keeps its normal color instead of switching to the pale bright
  -- one (e.g. the green user@host in server prompts)
  config.bold_brightens_ansi_colors = 'No'
end

-- Quick select (Cmd+Shift+S): matches get a soft highlight and their letter
-- a bright yellow box with black text, readable on both themes (the defaults
-- put dark text on a dark background)
config.colors = config.colors or {}
-- Slightly lighter than Tokyo Night's #c0caf5, so Claude Code's lavender
-- commands stand out from normal text
if dark then config.colors.foreground = '#d5dcf9' end
config.colors.quick_select_label_bg = { Color = '#facc15' }
config.colors.quick_select_label_fg = { Color = '#000000' }
config.colors.quick_select_match_bg = { Color = dark and '#3d59a1' or '#bfdbfe' }
config.colors.quick_select_match_fg = { Color = dark and '#ffffff' or '#000000' }

-- Tab bar: same font as the terminal (instead of the default Roboto), wider
-- tabs so longer titles fit, and the strip behind the tabs in the terminal
-- background instead of grey
local term_bg = dark and '#1a1b26' or light_colors.background
config.window_frame = {
  font = wezterm.font { family = 'JetBrains Mono', weight = 'Bold' },
  font_size = 12.0,
  active_titlebar_bg = term_bg,
  inactive_titlebar_bg = term_bg,
  -- Title text and window buttons on Linux (WezTerm draws the title bar
  -- itself on Wayland): the defaults are near-white, unreadable on the light
  -- background
  active_titlebar_fg = dark and '#c0caf5' or '#1c1917',
  inactive_titlebar_fg = dark and '#787c99' or '#737373',
  button_fg = dark and '#a9b1d6' or '#525252',
  button_bg = term_bg,
  button_hover_fg = dark and '#c0caf5' or '#1c1917',
  button_hover_bg = dark and '#292e42' or '#e5e5e5',
}
config.colors.tab_bar = {
  inactive_tab_edge = term_bg,
  new_tab = { bg_color = term_bg, fg_color = dark and '#a9b1d6' or '#525252' },
  new_tab_hover = { bg_color = dark and '#292e42' or '#e5e5e5', fg_color = dark and '#c0caf5' or '#1c1917' },
}
config.tab_max_width = 40

-- Path of a pane's foreground program. Cheap, unlike process_info below.
local function process_name(pane_id)
  local pane = wezterm.mux.get_pane(pane_id)
  return pane and pane:get_foreground_process_name() or ''
end

-- Full foreground process info (with arguments), cached for about 5 seconds.
-- The lookup reads all of /proc on the thread that also handles typing, and
-- tab titles are redrawn often (Claude Code animates its title), so calling it
-- on every redraw makes typing lag. Only used for ssh tabs.
local process_cache = {}
local function process_info(pane_id)
  local now = os.time()
  local entry = process_cache[pane_id]
  if not entry or now - entry.time >= 5 then
    local pane = wezterm.mux.get_pane(pane_id)
    entry = { time = now, info = pane and pane:get_foreground_process_info() }
    process_cache[pane_id] = entry
  end
  return entry.info
end

-- Host an ssh command connects to, from its arguments (skips options and
-- their values, drops user@). Nil if the process is not ssh.
local ssh_opts_with_value = 'BbcDEeFIiJLlmOoPpQRSWw'
local function ssh_host(pane_id)
  if process_name(pane_id):match('[^/]*$') ~= 'ssh' then return nil end
  local info = process_info(pane_id)
  if not info or info.name ~= 'ssh' then return nil end
  local i = 2
  while i <= #info.argv do
    local arg = info.argv[i]
    if arg:sub(1, 1) == '-' then
      -- "-p 2222" takes the next argument, "-p2222" does not
      if #arg == 2 and ssh_opts_with_value:find(arg:sub(2, 2), 1, true) then i = i + 1 end
    else
      return arg:gsub('^.*@', '')
    end
    i = i + 1
  end
end

-- WezTerm has no minimum tab width setting, so short titles are padded with
-- spaces up to this many cells
local tab_min_width = 20

-- Tab title: "ssh: host" when the tab runs ssh, so the tab shows the server
-- even if the remote shell never sets a title; otherwise the normal title
-- Claude Code marks an idle session (waiting for input) with "✳", which macOS
-- draws as a green emoji; show a green ball instead

-- True when the pane runs Claude Code. The executable is a versioned file
-- (e.g. claude/versions/2.1.353), so check the folder too.
local function is_claude(pane_id)
  local name = process_name(pane_id)
  return name:match('[^/]*$') == 'claude' or name:find('/claude/versions/', 1, true) ~= nil
end

wezterm.on('format-tab-title', function(tab, _, _, _, _, max_width)
  local host = ssh_host(tab.active_pane.pane_id)
  local title = host and ('ssh: ' .. host) or tab.active_pane.title
  -- "✳" may come with an emoji variation selector (U+FE0F) after it. Lua
  -- patterns work on bytes, so "?" can't make the 3-byte selector optional;
  -- strip it with a plain find instead.
  local rest = title:match('^✳%s*(.*)$')
  if not rest and title:find('✳\u{FE0F}', 1, true) == 1 then
    rest = title:sub(#'✳\u{FE0F}' + 1):gsub('^%s+', '')
  end
  local prefix = rest and '● ' or ''
  title = rest or title
  title = wezterm.truncate_right(title, max_width - 2 - wezterm.column_width(prefix))
  local text = ' ' .. prefix .. title .. ' '
  local pad = tab_min_width - wezterm.column_width(text)
  local tail = title .. ' ' .. (pad > 0 and string.rep(' ', pad) or '')

  -- Tab colors. One rule for every kind of tab: inactive tabs are a pale
  -- color, the active tab a darker shade of the same color with bold text.
  -- Bastion SSH = purple, production SSH = red, staging SSH = yellow, Claude
  -- Code = orange, local shell = grey.
  local colors
  if host and host:find('bastion') then
    colors = { '#7e22ce', '#ffffff', '#e9d5ff' }
  elseif host and not host:find('staging') then
    colors = { '#b91c1c', '#ffffff', '#fecaca' }
  elseif host then
    colors = { '#facc15', '#1c1917', '#fef08a' }
  elseif is_claude(tab.active_pane.pane_id) then
    colors = { '#fb923c', '#1c1917', '#fed7aa' }
  else
    colors = { '#525252', '#ffffff', '#d4d4d4' }
  end
  local bg = tab.is_active and colors[1] or colors[3]
  local fg = tab.is_active and colors[2] or '#1c1917'
  -- Green ball for a waiting Claude Code: light on white-text tabs, dark on
  -- dark-text tabs, so it shows on every background
  local ball = fg == '#ffffff' and '#86efac' or '#15803d'

  local out = {
    { Background = { Color = bg } },
    { Foreground = { Color = fg } },
    { Attribute = { Intensity = tab.is_active and 'Bold' or 'Normal' } },
  }
  if rest then
    table.insert(out, { Text = ' ' })
    table.insert(out, { Foreground = { Color = ball } })
    table.insert(out, { Text = '●' })
    table.insert(out, { Foreground = { Color = fg } })
  end
  table.insert(out, { Text = ' ' .. tail })
  return out
end)

-- Window title: same as WezTerm's default ("[3/4] title" with several tabs),
-- but Claude Code's idle "✳" becomes "●". The title bar draws the "✳" as a
-- large, cut-off emoji. The title is plain text, so the ball can't be colored.
wezterm.on('format-window-title', function(tab, _, tabs)
  local title = tab.active_pane.title
  local rest = title:match('^✳%s*(.*)$')
  if not rest and title:find('✳\u{FE0F}', 1, true) == 1 then
    rest = title:sub(#'✳\u{FE0F}' + 1):gsub('^%s+', '')
  end
  if rest then title = '● ' .. rest end
  if #tabs > 1 then
    title = string.format('[%d/%d] %s', tab.tab_index + 1, #tabs, title)
  end
  return title
end)

config.keys = {
  -- Switch tabs: Cmd+Left/Right on macOS, Ctrl+Shift+Left/Right on Linux
  { key = 'LeftArrow', mods = mod, action = act.ActivateTabRelative(-1) },
  { key = 'RightArrow', mods = mod, action = act.ActivateTabRelative(1) },
  -- Move the current tab left/right: Cmd+Shift+Left/Right on macOS,
  -- Alt+Shift+Left/Right on Linux (WezTerm can't drag tabs with the mouse)
  { key = 'LeftArrow', mods = mod .. '|SHIFT', action = act.MoveTabRelative(-1) },
  { key = 'RightArrow', mods = mod .. '|SHIFT', action = act.MoveTabRelative(1) },
  -- Scroll the view one row: Cmd+Up/Down on macOS, Ctrl+Shift+Up/Down on Linux
  { key = 'UpArrow', mods = mod, action = act.ScrollByLine(-1) },
  { key = 'DownArrow', mods = mod, action = act.ScrollByLine(1) },
}

-- Copy the selection without its shared left margin (Claude Code indents its
-- output, which would otherwise end up in pasted commands). The first line is
-- left out of the margin check, since a selection often starts mid-line.
local function selection_lines(window, pane)
  local text = window:get_selection_text_for_pane(pane)
  if text == '' then return nil end
  local lines, min = {}, nil
  for line in (text .. '\n'):gmatch('(.-)\n') do
    table.insert(lines, line)
    if #lines > 1 and line:find('%S') then
      local n = #line:match('^ *')
      if not min or n < min then min = n end
    end
  end
  lines[1] = lines[1]:gsub('^ +', '')
  if min and min > 0 then
    for i = 2, #lines do lines[i] = lines[i]:sub(min + 1) end
  end
  return lines
end

local function copy_without_margin(window, pane)
  local lines = selection_lines(window, pane)
  if lines then window:copy_to_clipboard(table.concat(lines, '\n'), 'Clipboard') end
end

-- Join every selected line into one (for long commands Claude Code wrapped)
local function copy_as_one_line(window, pane)
  local lines = selection_lines(window, pane)
  if not lines then return end
  local parts = {}
  for _, line in ipairs(lines) do
    line = line:gsub('^%s+', ''):gsub('%s+$', '')
    if line ~= '' then table.insert(parts, line) end
  end
  window:copy_to_clipboard(table.concat(parts, ' '), 'Clipboard')
end

-- Copy Mode like iTerm's Cmd+Shift+C (Alt+Shift+C on Linux).
-- Clear any old search pattern so copy mode does not reopen the last search
table.insert(config.keys, { key = 'C', mods = mod .. '|SHIFT',
  action = act.Multiple { act.ActivateCopyMode, act.CopyMode 'ClearPattern' } })
-- Cmd+C copies the selection without the margin (see copy_without_margin)
table.insert(config.keys, { key = 'c', mods = mod, action = wezterm.action_callback(copy_without_margin) })
-- Cmd++ zoom in on the Finnish layout (default is Cmd+=, a US-layout key)
table.insert(config.keys, { key = '+', mods = mod, action = act.IncreaseFontSize })
-- Ctrl+- sends Ctrl+_ to the app (nano: Go To Line) instead of shrinking the
-- font; Cmd+- still shrinks it
table.insert(config.keys, { key = '-', mods = 'CTRL', action = act.SendString '\x1f' })

-- On Linux, give Alt the rest of the Cmd shortcuts macOS has by default
if not is_mac then
  for _, k in ipairs {
    { key = 'v', action = act.PasteFrom 'Clipboard' },
    { key = 't', action = act.SpawnTab 'CurrentPaneDomain' },
    { key = 'w', action = act.CloseCurrentTab { confirm = true } },
    { key = 'n', action = act.SpawnWindow },
    { key = 'f', action = act.Search 'CurrentSelectionOrEmptyString' },
    { key = 'k', action = act.ClearScrollback 'ScrollbackAndViewport' },
    { key = '-', action = act.DecreaseFontSize },
    { key = '0', action = act.ResetFontSize },
  } do
    k.mods = 'ALT'
    table.insert(config.keys, k)
  end
end

-- In copy mode, Cmd+Left/Right jump to start/end of the line (instead of
-- switching tabs), so v + Cmd+Right selects the rest of the row
local copy_mode = wezterm.gui.default_key_tables().copy_mode
table.insert(copy_mode, { key = 'LeftArrow', mods = mod, action = act.CopyMode 'MoveToStartOfLineContent' })
table.insert(copy_mode, { key = 'RightArrow', mods = mod, action = act.CopyMode 'MoveToEndOfLineContent' })
-- Shift+Up/Down move 5 lines at a time (copy mode has no 5j-style counts)
local five = function(dir)
  local steps = {}
  for _ = 1, 5 do table.insert(steps, act.CopyMode(dir)) end
  return act.Multiple(steps)
end
table.insert(copy_mode, { key = 'DownArrow', mods = 'SHIFT', action = five 'MoveDown' })
table.insert(copy_mode, { key = 'UpArrow', mods = 'SHIFT', action = five 'MoveUp' })
-- Cmd+Up/Down jump to the top/bottom of the scrollback (Alt on Linux)
table.insert(copy_mode, { key = 'UpArrow', mods = mod, action = act.CopyMode 'MoveToScrollbackTop' })
table.insert(copy_mode, { key = 'DownArrow', mods = mod, action = act.CopyMode 'MoveToScrollbackBottom' })
-- Closing search (Cmd+F) or copy mode also clears the search pattern, so an old
-- search does not reappear the next time copy mode opens
local search_mode = wezterm.gui.default_key_tables().search_mode
local close_keys = { ['Escape'] = true, ['mapped:\27'] = true, ['q'] = true, ['mapped:q'] = true,
  ['mapped:c'] = 'CTRL', ['mapped:g'] = 'CTRL', ['c'] = 'CTRL', ['g'] = 'CTRL' }
local clear_and_close = act.Multiple { act.CopyMode 'ClearPattern', act.CopyMode 'Close' }
for _, tbl in ipairs { copy_mode, search_mode } do
  for i, k in ipairs(tbl) do
    local want = close_keys[k.key]
    if want == true and (k.mods == 'NONE' or k.mods == nil) or (want and want == k.mods) then
      tbl[i].action = clear_and_close
    elseif tbl == copy_mode and (k.key == 'y' or k.key == 'mapped:y') then
      -- y copies without the margin, then closes (inside the callback, so the
      -- selection is read before copy mode closes)
      tbl[i].action = wezterm.action_callback(function(window, pane)
        copy_without_margin(window, pane)
        window:perform_action(clear_and_close, pane)
      end)
    end
  end
end
-- Shift+Y in copy mode copies the selection as one line, then closes
table.insert(copy_mode, { key = 'Y', mods = 'SHIFT', action = wezterm.action_callback(function(window, pane)
  copy_as_one_line(window, pane)
  window:perform_action(clear_and_close, pane)
end) })
config.key_tables = { copy_mode = copy_mode, search_mode = search_mode }

-- Plain clicks/drags go to apps that want the mouse (Claude Code selects its own
-- text without the margin); hold Shift to select in tmux/vim.
config.mouse_bindings = {
  -- Cmd+click opens the link under the mouse (also in apps that grab the mouse)
  { event = { Down = { streak = 1, button = 'Left' } }, mods = mod, mouse_reporting = true,
    action = act.Nop },
  { event = { Up = { streak = 1, button = 'Left' } }, mods = mod, mouse_reporting = true,
    action = act.OpenLinkAtMouseCursor },
  -- Elsewhere Alt+drag is block selection on Linux, so Alt+click opens the link
  -- only when nothing was dragged (macOS does this for Cmd+click by default)
  { event = { Up = { streak = 1, button = 'Left' } }, mods = mod,
    action = act.CompleteSelectionOrOpenLinkAtMouseCursor 'ClipboardAndPrimarySelection' },
}

config.hyperlink_rules = wezterm.default_hyperlink_rules()
-- Cmd+click on a CVE ID opens its Ubuntu security page
table.insert(config.hyperlink_rules, {
  regex = [[\bCVE-\d{4}-\d+\b]],
  format = 'https://ubuntu.com/security/$0',
})

-- Quick select (Ctrl+Shift+Space) also labels CVE and USN IDs, on top of the
-- built-in patterns (URLs, paths, git hashes, IPs, numbers)
config.quick_select_patterns = {
  [[\bCVE-\d{4}-\d+\b]],
  [[\bUSN-\d+-\d+\b]],
  -- Bare domains like example.fi or www.example.com
  [[\b(?:[a-z0-9-]+\.)+(?:fi|com|net|org|io|dev|app|social|eu|se)\b]],
}
-- Cmd+Shift+S opens quick select too (Alt+Shift+S on Linux); Cmd+Shift+Space
-- is taken by 1Password Quick Access
table.insert(config.keys, { key = 'S', mods = mod .. '|SHIFT', action = act.QuickSelect })

-- Machine-specific settings (e.g. work link rules) live in ~/.wezterm.local.lua,
-- outside this repo. It returns a function that gets the config.
local ok, local_config = pcall(dofile, wezterm.home_dir .. '/.wezterm.local.lua')
if ok and type(local_config) == 'function' then local_config(config) end

return config
