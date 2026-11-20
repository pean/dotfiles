-- Rex configuration: https://www.superlogical.com/rex/docs/customize/config
-- Keys, actions and hosts only. Fonts and themes are app settings.
-- Apply changes with `rex config reload`; inspect with `rex keymap`.
--
-- CHEAT SHEET (tmux-style prefix: ctrl+b, then the key)
--
--   Tabs
--     c  new tab            ,  rename tab        X  close tab (shift+x)
--     n  next tab           p  previous tab
--     N  move tab forward   P  move tab backward
--     1-9  go to tab N
--   Panes
--     v  split right        -  split down        x  close pane
--     h/j/k/l  focus left/down/up/right          o  next pane
--     z  zoom pane          =  balance splits    b  pane to new tab
--     r  resize mode (hjkl/arrows, shift = bigger, enter/esc leaves)
--   Sessions
--     s  switch session     q  previous          w  next
--     R  rename session (shift+r)
--     f  session switcher     D  prune empty sessions (shift+d)
--   Popups
--     ;  scratch shell      t  twine worktree    T  twine session (shift+t)
--   Scrollback
--     [  copy mode (vi keys: v/V select, y yank, / search, q leave)
--     /  find in terminal (next/previous: cmd+g / shift+cmd+g)
--     u  jump to previous prompt   d  jump to next prompt
--   ctrl+b ctrl+b  send a literal ctrl+b to the terminal
--   ctrl+h/j/k/l   move between panes, passed through to (n)vim

local TERMINAL = "com.superlogical.terminal"
local SHELL = TERMINAL .. ".shell"
local SCRIPTS = os.getenv("HOME") .. "/.dotfiles/scripts/"
local DIRECTIONS = { h = "left", j = "down", k = "up", l = "right" }

local function p(key, action, args)
  rex.bind("ctrl+b>" .. key, action, args)
end

-- Tabs
p("c", "client.tab.new")
p(",", "client.tab.rename")
p("shift+x", "client.tab.close")
p("n", "client.tab.next")
p("p", "client.tab.previous")
p("shift+n", "client.tab.move.forward")
p("shift+p", "client.tab.move.backward")
for i = 1, 9 do
  p(tostring(i), "client.tab.goto", { index = i })
end

-- Panes
p("v", "pane.split", { direction = "right" })
p("-", "pane.split", { direction = "down" })
p("x", "pane.close")
for key, dir in pairs(DIRECTIONS) do
  p(key, "pane.focus." .. dir)
end
p("o", "pane.focus_next")
p("z", "pane.zoom")
p("=", "pane.balance")
p("b", "pane.move_to_new_tab")

-- Sessions
p("s", "session.switch")
p("q", "session.previous")
p("w", "session.next")
p("shift+r", "session.rename")

-- Scrollback, prompts and find
p("[", "pane.copy_mode.enter")
p("u", "client.prompt.previous")
p("d", "client.prompt.next")
p("/", "client.find.open")

p("ctrl+b", "pane.send_key", { key = "ctrl+b" })

-- Resize mode: ctrl+b r, then hjkl or arrows
rex.mode("resize", { exclusive = true })
p("r", "client.mode.enter", { name = "resize" })
for key, dir in pairs(DIRECTIONS) do
  for _, k in ipairs({ key, dir }) do
    rex.bind("resize/" .. k, "pane.resize", { direction = dir })
    rex.bind("resize/shift+" .. k, "pane.resize", { direction = dir, amount = 15 })
  end
end
rex.bind("resize/=", "pane.balance")
rex.bind("resize/enter", "client.mode.exit")

-- Floating popups -----------------------------------------------------------
-- Each opens a command (nil = interactive shell) in a centered floating layer
-- rooted at the focused pane's cwd. The layer closes when the program exits.
local WIDE   = { 0.1, 0.1, 0.8, 0.7 }
local PICKER = { 0.2, 0.15, 0.6, 0.6 }

local function popup(key, name, title, bounds, command)
  rex.action{
    name  = name,
    title = "Popup: " .. title,
    run   = function(ctx)
      local cwd
      if ctx.block_id then
        local r = rex.block.call(TERMINAL, "pwd", {})
        cwd = r and r.pwd
      end
      local cmd = type(command) == "function" and command(ctx) or command
      local res, err = rex.session.new_layer{
        bounds = bounds,
        focus  = true,
        layout = rex.layout.block{ flavor = SHELL, options = { command = cmd, cwd = cwd } },
      }
      if not res then rex.log("error", name .. ": " .. tostring(err)) end
    end,
  }
  p(key, name)
end

popup(";", "popup_shell", "scratch shell", WIDE, nil)
popup("t", "popup_twine_worktree", "twine worktree (repo/branch picker)", PICKER,
  { "twine", "worktree", "--mux", "rex" })
popup("shift+t", "popup_twine_session", "twine session (switch/create)", PICKER,
  { "twine", "session", "--mux", "rex" })
-- fzf over sessions, most recently accessed first. Mirrors tmux prefix+f.
popup("f", "popup_session_switcher", "session switcher", PICKER, function(ctx)
  return { SCRIPTS .. "rex-session-switcher.sh", ctx.session_id }
end)
-- Throwaway sessions: auto-named (adjective-noun), one pane, idle shell.
-- Shows a dry run and asks before killing. The current session is kept.
popup("shift+d", "popup_prune_sessions", "prune empty sessions", PICKER, function(ctx)
  return { "env", "REX_SESSION=" .. ctx.session_id, SCRIPTS .. "rex-prune-sessions.sh", "--interactive" }
end)

-- vim-tmux-navigator equivalent: ctrl+h/j/k/l moves between Rex panes, but is
-- passed through to nvim/vim when the focused pane runs one. The Neovim side
-- (config/nvim/lua/plugins/plugins.lua) runs `rex focus <dir>` at a split edge.
local vim_names = { vim = true, nvim = true, view = true, vimdiff = true }

local function pane_runs_vim(ctx)
  local ok, proc = pcall(rex.block.call, TERMINAL, "process", { block_id = ctx.block_id })
  local fg = ok and proc and proc.foreground
  return fg ~= nil and (vim_names[fg.argv0] or vim_names[fg.name]) == true
end

for key, direction in pairs(DIRECTIONS) do
  rex.bind("ctrl+" .. key, function(ctx)
    if pane_runs_vim(ctx) then return false end
    rex.session.focus_direction{ direction = direction }
    return true
  end)
end
