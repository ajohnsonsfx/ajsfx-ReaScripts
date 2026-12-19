-- @noindex
--
-- The VO settings as the tool will use them, defaults included. Read-only.
-- Input (optional, used once): part of a key name, to show only those.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo     = H.vo()
  local cfg    = vo.LoadConfig()
  local needle = H.input(true)
  local out    = {}
  for _, field in ipairs(vo.CONFIG_SCHEMA) do
    if not needle or field.key:find(needle, 1, true) then
      out[#out + 1] = string.format("%s = %s", field.key, tostring(vo.Opt(cfg, field.key)))
    end
  end
  table.sort(out)
  return #out > 0 and out or "no setting matches " .. needle
end)
