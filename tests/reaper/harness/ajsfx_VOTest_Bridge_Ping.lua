-- @noindex
--
-- Proves script_run can execute, find the repo and report back.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo = H.vo()
  if type(vo.PlanPull) ~= "function" then error("vo.PlanPull missing", 0) end
  return "PONG: VO library loaded from " .. H.repo()
end)
