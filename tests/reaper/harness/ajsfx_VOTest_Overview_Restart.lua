-- @noindex
--
-- Closes the VO Overview if it is running, then opens it with the code on disk.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local cmd, running = H.overview()
  r.Main_OnCommand(cmd, 0)
  if not running then return "started (was not running)" end
  local t0 = r.time_precise()
  local function again()
    if r.time_precise() - t0 <= 0.8 then r.defer(again) return end
    r.Main_OnCommand(cmd, 0)
    H.say("restarted")
  end
  again()
end)
