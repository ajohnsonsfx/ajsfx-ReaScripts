-- @noindex
--
-- Transcript words with the gap before each, and which clips cover them.
-- Read-only. Input (optional, used once):
--   nothing      6s either side of the first selected clip
--   time         the source windows of items touching the time selection
--   <from> <to> [part of the source file name]   a range of source time
--   <at> [part of the source file name]          what covers that moment
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
local MAX = 120

H.run(function()
  local vo    = H.vo()
  local mode  = H.input(true)
  local items = H.items()
  local out   = {}

  local function range(path, from, to, clip)
    out[#out + 1] = string.format("%s  %.3f..%.3f", vo.Basename(path), from, to)
    for _, it in ipairs(items) do
      if it.path == path and it.from <= to and it.to >= from then
        local names = {}
        for _, m in ipairs(H.markers(vo, it.item)) do names[#names + 1] = tostring(m.name) end
        out[#out + 1] = string.format("  clip [%s] %q src %.3f..%.3f {%s}%s", it.track,
          it.name, it.from, it.to, table.concat(names, " | "), it.muted and " MUTED" or "")
      end
    end
    local words = H.words(vo, path)
    if not words then out[#out + 1] = "  no transcript" return end
    local prev, shown, worst, worst_at = nil, 0, 0, 0
    for _, w in ipairs(words) do
      local t0, t1 = w.t0 or 0, w.t1 or 0
      if t1 >= from and t0 <= to then
        local gap = prev and t0 - prev or 0
        if gap > worst then worst, worst_at = gap, t0 end
        shown = shown + 1
        if shown <= MAX then
          out[#out + 1] = string.format("  %9.3f..%9.3f  gap %5.2f  %s%s", t0, t1, gap,
            tostring(w.text), clip and t1 > clip.from and t0 < clip.to and "  << in clip" or "")
        end
        prev = t1
      end
    end
    out[#out + 1] = string.format("  %d word(s)%s, biggest gap %.2fs at %.3f", shown,
      shown > MAX and (", first " .. MAX .. " shown") or "", worst, worst_at)
  end

  if not mode then
    local it = H.selected()[1] or error("nothing selected, and no input", 0)
    range(it.path, it.from - 6, it.to + 6, it)
  elseif mode == "time" then
    local a, b = r.GetSet_LoopTimeRange(false, false, 0, 0, false)
    if b <= a then error("no time selection", 0) end
    for _, it in ipairs(items) do
      if it.audio and it.pos < b and it.pos + it.len > a then
        range(it.path, it.from, it.to, it)
      end
    end
    if #out == 0 then return "no items in the time selection" end
  else
    local from, to, part = mode:match("^([%d%.]+)%s+([%d%.]+)%s*(.*)$")
    if not from then
      from, part = mode:match("^([%d%.]+)%s*(.*)$")
      to = from
    end
    from, to = tonumber(from or ""), tonumber(to or "")
    if not (from and to) then error("cannot read a source time from: " .. mode, 0) end
    for _, path in ipairs(H.sources()) do
      if part == "" or vo.Basename(path):find(part, 1, true) then range(path, from, to) end
    end
    if #out == 0 then error("no source file matches " .. part, 0) end
  end
  return out
end)
