-- @noindex
--
-- Opens the VO Overview from another checkout, so edited code can be tried
-- without touching the registered one. Input: full path of that checkout's
-- ajsfx_VO_Overview.lua. Close that window by hand when done.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local path = H.need_input("the path of an ajsfx_VO_Overview.lua")
  if select(2, H.overview()) then
    error("close the registered Overview first: two would share the seam", 0)
  end
  local chunk, err = loadfile(path)
  if not chunk then error(err, 0) end
  H.say("launching " .. path)
  chunk()
end)
