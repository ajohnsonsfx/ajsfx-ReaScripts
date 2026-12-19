-- @noindex
--
-- Reads the Overview seam's last answer WITHOUT posting anything. The byte
-- count is shown because the seam's result has a practical ceiling, and a
-- truncated answer is easier to recognise with its size on screen.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
local SECTION = "ajsfx_vo_remote"

H.run(function()
  local res = r.GetExtState(SECTION, "result")
  return string.format("serial=%s | pending=%q | bytes=%d\n%s",
    r.GetExtState(SECTION, "serial"), r.GetExtState(SECTION, "command"), #res, res)
end)
