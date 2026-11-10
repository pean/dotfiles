-- Run by rex-new-window.sh: `rex do -C APP_CLIENT --all --for 5s rex-new-window.lua`
-- Opens a new app window, waits until it shows the session Rex made for it,
-- then switches it to REX_DEFAULT_SESSION and destroys that throwaway session.
-- Rex can't open a window on a given session yet (feature request "Session ID
-- arg for client.window.new"), hence the open/switch/destroy dance.
-- session.select acts on the app's key window, which only becomes the new
-- window once it is on screen; session_created arrives before that.
local target = assert(os.getenv("REX_DEFAULT_SESSION"), "REX_DEFAULT_SESSION not set")

local function window_titles()
  local r = rex.exec{ "/opt/homebrew/bin/aerospace", "list-windows", "--monitor", "all",
    "--app-bundle-id", "com.superlogical.rex", "--format", "%{window-title}" }
  return r and r.ok and r.stdout or ""
end

rex.on("session_created", function(ctx, ev)
  local s = ev.session
  if not s or s.session_id == target then return end
  -- Rex titles windows "<pane title> - <session label>".
  local suffix = " - " .. s.label .. "\n"
  for _ = 1, 100 do
    if (window_titles() .. "\n"):find(suffix, 1, true) then
      rex.client.queue("session.select", { session_id = target })
      rex.call("session.destroy", { session_id = s.session_id })
      rex.stop()
      return
    end
    rex.sleep(0.02)
  end
  rex.log("error", "rex-new-window: new window never showed " .. s.label)
  rex.stop(1)
end)

-- Open the window after the handler is listening, so the event can't be missed.
rex.after(0, function()
  rex.exec{ "osascript", "-e", 'tell application id "com.superlogical.rex" to activate' }
  rex.client.queue("client.window.new")
end)
