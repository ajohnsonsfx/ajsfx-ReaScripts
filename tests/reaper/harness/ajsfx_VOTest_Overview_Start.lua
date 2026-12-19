-- @noindex
--
-- Opens the VO Overview if it is not already running. The action is a toggle,
-- so a blind fire would close a running window.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local cmd, running = H.overview()
  if running then return "already running" end
  r.Main_OnCommand(cmd, 0)
  return "started"
end)
