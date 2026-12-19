-- @noindex
--
-- What the words under the selected clip say, and what Verify would decide:
-- vo.JudgeLine's raw verdict against the project's script lines. Read-only.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo  = H.vo()
  local cfg = vo.LoadConfig()
  local it  = H.selected()[1] or error("nothing selected", 0)
  local words = H.words(vo, it.path) or error("no transcript for " .. it.path, 0)
  local under, said = vo.WordsWithin(words, it.from, it.to), {}
  for _, w in ipairs(under) do said[#said + 1] = w.text or "?" end

  local lines, why = H.script_lines(vo, cfg)
  if #lines == 0 then error("no script lines: " .. (why or "scripts are empty"), 0) end
  -- The line its take marker claims, used when the clip has no name.
  local marked
  for _, m in ipairs(H.markers(vo, it.item)) do
    local asset, id = vo.ParseMarkerName(m.name)
    if id then marked = asset break end
  end
  local named = vo.NamedAssetOf(it.name, marked, lines, cfg)
  local v     = vo.JudgeLine(under, lines, named, cfg, vo.VERIFY_THRESH)

  local out = {
    string.format("%q  src %.2f..%.2f", it.name, it.from, it.to),
    string.format("words (%d): %s", #under, table.concat(said, " ")),
    "named line: " .. tostring(named) .. " | marker: " .. tostring(marked),
    "verdict: " .. tostring(v.verdict),
  }
  if v.best then
    out[#out + 1] = string.format("best: %s (%.3f)", tostring(v.best.asset), v.best.score or -1)
  end
  local rest = {}
  for k, val in pairs(v) do
    if type(val) ~= "table" and k ~= "verdict" then
      rest[#rest + 1] = k .. "=" .. tostring(val)
    end
  end
  table.sort(rest)
  out[#out + 1] = table.concat(rest, " ")
  return out
end)
