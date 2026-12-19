-- @noindex
--
-- Changes VO settings through the tool's own save, so they are what the
-- Settings window shows. These are the user's live settings: the answer gives
-- the old values, so put them back after a test.
-- Input (used once): `key = value`, one per line. Times are in seconds. Run
-- Settings_Dump for the keys. Nothing is saved if any line is wrong.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo    = H.vo()
  local text  = H.need_input("`key = value` lines", true)
  local cfg   = vo.LoadConfig()
  local kinds = {}
  for _, f in ipairs(vo.CONFIG_SCHEMA) do kinds[f.key] = f.kind or "string" end

  local changed = {}
  for line in text:gmatch("[^\r\n]+") do
    local key, raw = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
    if not key then error("cannot read: " .. line, 0) end
    local value = raw
    if not kinds[key] then
      error("no such setting: " .. key, 0)
    elseif kinds[key] == "number" then
      value = tonumber(raw) or error(key .. " needs a number, got: " .. raw, 0)
    elseif kinds[key] == "bool" then
      if raw ~= "true" and raw ~= "false" then
        error(key .. " needs true or false, got: " .. raw, 0)
      end
      value = raw == "true"
    end
    changed[#changed + 1] = { key = key, was = vo.Opt(cfg, key) }
    cfg[key] = value
  end
  vo.SaveConfig(cfg)

  local now, out = vo.LoadConfig(), {}
  for _, c in ipairs(changed) do
    out[#out + 1] = string.format("%s: %s -> %s",
      c.key, tostring(c.was), tostring(vo.Opt(now, c.key)))
  end
  return out
end)
