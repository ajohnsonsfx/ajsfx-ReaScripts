-- @noindex
--
-- Posts one command to the VO Overview's remote seam and waits for the answer.
-- Input: the command. Send `help` for the list.
--
-- If this times out, do NOT send again: the command may still be running, and
-- a second send runs it twice. Poll with Command_Read.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
local SECTION, TIMEOUT = "ajsfx_vo_remote", 600.0

H.run(function()
  local command = H.need_input("the command")
  local before  = r.GetExtState(SECTION, "serial")
  r.SetExtState(SECTION, "command", command, false)

  local started = r.time_precise()
  local function poll()
    if r.GetExtState(SECTION, "serial") ~= before then
      H.say(r.GetExtState(SECTION, "result"))
    elseif r.time_precise() - started > TIMEOUT then
      H.say("FAIL: no answer after " .. TIMEOUT .. "s -- is VO Overview open?")
    else
      r.defer(poll)
    end
  end
  poll()
end)
