-- @noindex
--
-- Closes the VO Overview if it is running. Do this before anything that edits
-- the project sidecar from outside: the window flushes its own copy over it.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local cmd, running = H.overview()
  if not running then return "not running" end
  r.Main_OnCommand(cmd, 0)
  return "stopped"
end)
