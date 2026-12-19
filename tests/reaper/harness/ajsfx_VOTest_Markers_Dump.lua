-- @noindex
--
-- Every identified take marker in the project to a CSV (start, stop, line, id),
-- plus the ones worth a look: no line name, under 0.35s, over 8s. Read-only.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo, all = H.vo(), {}
  for _, it in ipairs(H.items()) do
    for _, m in ipairs(H.markers(vo, it.item)) do
      local asset, id = vo.ParseMarkerName(m.name)
      if id then
        all[#all + 1] = { pos = m.pos, len = m.length or 0, name = asset, id = id }
      end
    end
  end
  if #all == 0 then return "no identified take markers" end

  local rows, total = { "start,stop,asset,id" }, 0
  for _, m in ipairs(all) do
    total = total + m.len
    local name = m.name
    if name:find('[,"]') then name = '"' .. name:gsub('"', '""') .. '"' end
    rows[#rows + 1] = string.format("%.6f,%.6f,%s,%s", m.pos, m.pos + m.len, name, m.id)
  end
  local dest = H.out("csv", table.concat(rows, "\n"))

  table.sort(all, function(a, b) return a.len < b.len end)
  local out = { string.format("markers=%d mean=%.2fs median=%.2fs -> %s",
    #all, total / #all, all[#all // 2 + 1].len, dest) }
  local function dump(label, test)
    local list = {}
    for _, m in ipairs(all) do if test(m) then list[#list + 1] = m end end
    out[#out + 1] = string.format("%s: %d", label, #list)
    for i = 1, math.min(#list, 12) do
      local m = list[i]
      out[#out + 1] = string.format("  %8.2f  len %5.2f  %s ~%s", m.pos, m.len, m.name, m.id)
    end
  end
  dump("NO LINE NAME", function(m) return m.name == "" or m.name:match("_$") end)
  dump("UNDER 0.35s", function(m) return m.len < 0.35 end)
  dump("OVER 8s",     function(m) return m.len > 8.0 end)
  return out
end)
