-- @noindex
--
-- What did the cut leave behind? Seconds and clip lengths per track, then every
-- clip off the role tracks, longest first, with its peak level and markers: a
-- loud one is an unclaimed read, a quiet one is room tone. Read-only.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
local SHOWN = 40

H.run(function()
  local vo    = H.vo()
  local roles = H.roles(vo.LoadConfig())
  local per, order, left = {}, {}, {}
  for _, it in ipairs(H.items()) do
    local s = per[it.tr]
    if not s then
      s = { name = it.track, n = 0, total = 0, muted = 0, b = { 0, 0, 0, 0 } }
      per[it.tr] = s
      order[#order + 1] = s
    end
    s.n, s.total = s.n + 1, s.total + it.len
    if it.muted then s.muted = s.muted + 1 end
    local b = it.len < 1 and 1 or it.len < 3 and 2 or it.len < 10 and 3 or 4
    s.b[b] = s.b[b] + 1
    if it.audio and not roles[it.track:lower()] then left[#left + 1] = it end
  end
  local out = {}
  for _, s in ipairs(order) do
    out[#out + 1] = string.format(
      "%-16s items=%d total=%.1fs muted=%d | <1s:%d 1-3s:%d 3-10s:%d >10s:%d",
      s.name, s.n, s.total, s.muted, s.b[1], s.b[2], s.b[3], s.b[4])
  end

  table.sort(left, function(a, b) return a.len > b.len end)
  out[#out + 1] = string.format("%d clip(s) off the role tracks%s", #left,
    #left > SHOWN and ", longest " .. SHOWN .. ":" or ":")
  for i = 1, math.min(#left, SHOWN) do
    local it, peak = left[i], -150
    local probe, destroy = vo.MakeTakeProbe(it.take)
    if probe then
      local t, stop = it.pos, it.pos + it.len
      while t < stop do
        peak = math.max(peak, probe(t, math.min(t + 0.1, stop)) or -150)
        t = t + 0.1
      end
      destroy()
    end
    out[#out + 1] = string.format("  %7.2fs @%9.2f  peak %4.0f dB  markers=%d  [%s] %s%s",
      it.len, it.pos, peak, r.GetNumTakeMarkers(it.take), it.track, it.name,
      it.muted and "  MUTED" or "")
  end
  return out
end)
