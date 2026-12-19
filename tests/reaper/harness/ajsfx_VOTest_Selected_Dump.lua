-- @noindex
--
-- Items in full: track, name, position, source window, and every take marker
-- with how much of it the clip covers. Read-only.
-- Input (optional, used once):
--   nothing      the selected items
--   neighbours   the first selected item and two either side, with the gaps
--   time         items touching the time selection
--   <from> <to>  items touching that range of project time
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo   = H.vo()
  local mode = H.input(true)
  local list, out = {}, {}

  if not mode then
    list = H.selected()
  elseif mode == "neighbours" then
    local sel = H.selected()[1] or error("nothing selected", 0)
    local n, at = r.CountTrackMediaItems(sel.tr), 0
    for i = 0, n - 1 do
      if r.GetTrackMediaItem(sel.tr, i) == sel.item then at = i end
    end
    for i = math.max(0, at - 2), math.min(n - 1, at + 2) do
      list[#list + 1] = H.info(r.GetTrackMediaItem(sel.tr, i))
    end
  else
    local a, b
    if mode == "time" then
      a, b = r.GetSet_LoopTimeRange(false, false, 0, 0, false)
    else
      a, b = mode:match("^([%d%.]+)%s+([%d%.]+)$")
      a, b = tonumber(a or ""), tonumber(b or "")
    end
    if not (a and b and b > a) then error("no time range in: " .. mode, 0) end
    out[1] = string.format("range %.3f..%.3f", a, b)
    for _, it in ipairs(H.items()) do
      if it.pos < b and it.pos + it.len > a then list[#list + 1] = it end
    end
  end
  if #list == 0 then return "no items" end

  for i, it in ipairs(list) do
    out[#out + 1] = string.format(
      "%s[%s] %q%s\n  pos %.6f len %.6f  src %.6f..%.6f  rate %.4f\n  %s",
      r.IsMediaItemSelected(it.item) and "* " or "  ", it.track, it.name,
      it.muted and "  MUTED" or "", it.pos, it.len, it.from, it.to, it.rate, it.path)
    local marks = H.markers(vo, it.item)
    if #marks == 0 then out[#out + 1] = "    no take markers" end
    for _, m in ipairs(marks) do
      local ml = m.length or 0
      local ov = math.max(0, math.min(m.pos + ml, it.to) - math.max(m.pos, it.from))
      local _, id = vo.ParseMarkerName(m.name)
      out[#out + 1] = string.format("    %.6f..%.6f  %3.0f%% inside, %3.0f%% of clip  %s  %s",
        m.pos, m.pos + ml, ml > 0 and ov / ml * 100 or 0,
        it.to > it.from and ov / (it.to - it.from) * 100 or 0,
        id and "take" or (vo.IsNoteMarker(m.name) and "note" or "no id"), tostring(m.name))
    end
    -- What decides whether a marker snapped to one edge also touches the next.
    if mode == "neighbours" and list[i + 1] then
      out[#out + 1] = string.format("  -- source gap to next: %.17g", list[i + 1].from - it.to)
    end
  end
  return out
end)
