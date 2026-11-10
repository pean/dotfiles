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
--   Panes
--     v  split right        -  split down        x  close pane
--     h/j/k/l  focus left/down/up/right          o  next pane
--     z  zoom pane          =  balance splits    b  pane to new tab
--     r  resize mode (hjkl/arrows, shift = bigger, enter/esc leaves)
--   Sessions
--     s  switch session     q  previous          w  next
--     R  rename session (shift+r)
--     f  session switcher     D  prune empty sessions (shift+d)
--   Scrollback
--     [  open scrollback in nvim (read-only): v/V to select, y to yank to
--        the system clipboard, :q to return
--     /  find in terminal (next/previous: see `rex keymap` / palette)
--     u  jump to previous prompt   d  jump to next prompt
--   ctrl+b ctrl+b  send a literal ctrl+b to the terminal
--
-- Rex has no built-in vi copy mode (requested, not shipped). `[` is the
-- workaround: it dumps the pane's scrollback to a file and opens it in nvim.

local prefix = "ctrl+b>"

local function p(key, action, args)
  rex.bind(prefix .. key, action, args)
end

-- Tabs
p("c", "client.tab.new")
p(",", "client.tab.rename")
p("shift+x", "client.tab.close")
p("n", "client.tab.next")
p("p", "client.tab.previous")
p("shift+n", "client.tab.move.forward")
p("shift+p", "client.tab.move.backward")

-- Panes
p("v", "pane.split", { direction = "right" })
p("-", "pane.split", { direction = "down" })
p("x", "pane.close")
p("h", "pane.focus.left")
p("j", "pane.focus.down")
p("k", "pane.focus.up")
p("l", "pane.focus.right")
p("o", "pane.focus_next")
p("z", "pane.zoom")
p("=", "pane.balance")
p("b", "pane.move_to_new_tab")

-- Sessions
p("s", "session.switch")
p("q", "session.previous")
p("w", "session.next")
p("shift+r", "session.rename")

-- Prompts and find
p("u", "client.prompt.previous")
p("d", "client.prompt.next")
p("/", "client.find.open")

-- Send a literal ctrl+b to the terminal
rex.bind(prefix .. "ctrl+b", "pane.send_key", { key = "ctrl+b" })

-- Resize mode: ctrl+b r, then hjkl or arrows
rex.mode("resize", { exclusive = true })
p("r", "client.mode.enter", { name = "resize" })
for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("resize/" .. key, "pane.resize", { direction = dir })
  rex.bind("resize/shift+" .. key, "pane.resize", { direction = dir, amount = 15 })
  rex.bind("resize/" .. dir, "pane.resize", { direction = dir })
  rex.bind("resize/shift+" .. dir, "pane.resize", { direction = dir, amount = 15 })
end
rex.bind("resize/=", "pane.balance")
rex.bind("resize/enter", "client.mode.exit")

-- Scrollback in nvim: capture the pane, open it read-only in a new tab.
-- Yanks go to the system clipboard. Quitting nvim closes the tab.
rex.action{
  name  = "scrollback",
  title = "Scrollback in Neovim",
  run   = function(ctx)
    local r, err = rex.exec({ "rex", "capture", "-b", ctx.block_id, "--trim", "--unwrap" })
    if not r or not r.ok then
      rex.log("error", "scrollback: " .. tostring(err or (r and r.stderr)))
      return
    end
    local path = os.tmpname()
    local f = assert(io.open(path, "w"))
    f:write(r.stdout)
    f:close()
    rex.session.new_window{
      layout = rex.layout.block{
        flavor  = "com.superlogical.terminal.shell",
        options = {
          shell   = "none",
          command = {
            "nvim", "-R", path,
            "-c", "set clipboard=unnamedplus nonumber",
            "-c", "normal! G",
          },
        },
      },
    }
  end,
}
p("[", "scrollback")

-- Floating popups -----------------------------------------------------------
-- Opens COMMAND (or an interactive shell) in a centered floating layer rooted
-- at the focused pane's cwd. The layer closes when the program exits.
local TERMINAL = "com.superlogical.terminal"

local function popup(ctx, command, bounds)
  local cwd
  if ctx.block_id then
    local r = rex.block.call(TERMINAL, "pwd", {})
    cwd = r and r.pwd
  end
  local res, err = rex.session.new_layer{
    bounds = bounds or { 0.1, 0.1, 0.8, 0.7 },
    focus  = true,
    layout = rex.layout.block{
      flavor  = "com.superlogical.terminal.shell",
      options = { command = command, cwd = cwd },
    },
  }
  if not res then rex.log("error", "popup: " .. tostring(err)) end
end

rex.action{
  name  = "popup_shell",
  title = "Popup: scratch shell",
  run   = function(ctx) popup(ctx, nil) end,
}
rex.action{
  name  = "popup_twine_worktree",
  title = "Popup: twine worktree (repo/branch picker)",
  run   = function(ctx) popup(ctx, { "twine", "worktree", "--mux", "rex" }, { 0.2, 0.15, 0.6, 0.6 }) end,
}
rex.action{
  name  = "popup_twine_session",
  title = "Popup: twine session (switch/create)",
  run   = function(ctx) popup(ctx, { "twine", "session", "--mux", "rex" }, { 0.2, 0.15, 0.6, 0.6 }) end,
}

p(";", "popup_shell")
p("t", "popup_twine_worktree")
p("shift+t", "popup_twine_session")

-- Session switcher (fzf, most recently accessed first). Mirrors tmux prefix+f.
rex.action{
  name  = "popup_session_switcher",
  title = "Popup: session switcher",
  run   = function(ctx)
    local script = os.getenv("HOME") .. "/.dotfiles/scripts/rex-session-switcher.sh"
    popup(ctx, { script, ctx.session_id }, { 0.2, 0.15, 0.6, 0.6 })
  end,
}
p("f", "popup_session_switcher")

-- Prune throwaway sessions: auto-named (adjective-noun), one pane, idle shell.
-- Shows a dry run first and asks before killing. The current session is kept.
rex.action{
  name  = "popup_prune_sessions",
  title = "Popup: prune empty sessions",
  run   = function(ctx)
    local script = os.getenv("HOME") .. "/.dotfiles/scripts/rex-prune-sessions.sh"
    local sh = string.format(
      'REX_SESSION=%q; export REX_SESSION; %q --dry-run && read -n1 -p "Kill these? [y/N] " a && echo && '
        .. '[ "$a" = y ] && %q; read -n1 -p "Press any key"',
      ctx.session_id, script, script)
    popup(ctx, { "bash", "-c", sh }, { 0.2, 0.15, 0.6, 0.6 })
  end,
}
p("shift+d", "popup_prune_sessions")

-- vim-tmux-navigator equivalent: ctrl+h/j/k/l moves between Rex panes, but is
-- passed through to nvim/vim when the focused pane runs one. The Neovim side
-- (config/nvim/lua/plugins/plugins.lua) runs `rex focus <dir>` at a split edge.
local vim_names = { vim = true, nvim = true, view = true, vimdiff = true }

local function pane_runs_vim(ctx)
  local ok, proc = pcall(rex.block.call, TERMINAL, "process", { block_id = ctx.block_id })
  local fg = ok and proc and proc.foreground
  return fg ~= nil and (vim_names[fg.argv0] or vim_names[fg.name]) == true
end

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("ctrl+" .. key, function(ctx)
    if pane_runs_vim(ctx) then return false end
    rex.session.focus_direction{ direction = direction }
    return true
  end)
end
