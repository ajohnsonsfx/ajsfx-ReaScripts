-- @noindex
--
-- How much room each delivered clip leaves, two ways. Changes nothing (it adds
-- a temporary item per source file to measure with, and removes it).
--
--   by sound   vo.EffectiveRoom, the function Tighten plans from, over a
--              MEASURED floor. Near zero means a word may be clipped.
--   by words   clip edge to its first / last transcript word. Trust this one
--              when the floor sits below the recording's real room tone and
--              everything reads as 0 ms by sound.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
local STEP, REACH, ALARM = 0.010, 0.600, 0.020

-- The count in the band is the metric: how many edges need no hand edit.
local function stats(t, lo, hi)
  if #t == 0 then return "n/a" end
  table.sort(t)
  local band, clipped = 0, 0
  for _, v in ipairs(t) do
    if v < 0 then clipped = clipped + 1
    elseif v >= lo and v <= hi then band = band + 1 end
  end
  return string.format("min %.0f median %.0f max %.0f ms | %d of %d in %d-%d ms | %d CLIPPED",
    t[1], t[(#t + 1) // 2], t[#t], band, #t, lo, hi, clipped)
end

H.run(function()
  local vo    = H.vo()
  local cfg   = vo.LoadConfig()
  local roles = H.roles(cfg)
  local floors, rows, alarm = {}, {}, 0
  local heads, tails = {}, {}

  for _, path in ipairs(H.sources()) do
    local words = H.words(vo, path)
    if words then
      floors[path] = H.with_source_probe(vo, path, function(probe, at)
        return H.noise_floor(vo, cfg, words, probe, at)
      end)
    end
  end

  for _, it in ipairs(H.items()) do
    if roles[it.track:lower()] and it.audio then
      local h, t, wh, wt
      local probe, destroy = vo.MakeTakeProbe(it.take)
      if probe and floors[it.path] then
        -- Never let the two profiles meet in the middle of a short take.
        local n = math.max(1, math.floor(math.min(REACH, it.len / 2) / STEP + 0.001))
        local hw, tw = {}, {}
        for k = 0, n - 1 do
          hw[#hw + 1] = probe(it.pos + k * STEP, it.pos + (k + 1) * STEP) or -150
          tw[#tw + 1] = probe(it.pos + it.len - (k + 1) * STEP,
                              it.pos + it.len - k * STEP) or -150
        end
        h = vo.EffectiveRoom(hw, STEP, { floor_db = floors[it.path] }) * 1000
        t = vo.EffectiveRoom(tw, STEP, { floor_db = floors[it.path] }) * 1000
        if math.min(h, t) < ALARM * 1000 then alarm = alarm + 1 end
      end
      if destroy then destroy() end

      local first, last
      for _, w in ipairs(H.words(vo, it.path) or {}) do
        local a = w.anchor or w.t0
        if a and a >= it.from and a <= it.to then first, last = first or w, w end
      end
      if first then
        wh = ((first.anchor or first.t0) - it.from) * 1000
        wt = (it.to - (last.t1 or last.t0)) * 1000
        heads[#heads + 1], tails[#tails + 1] = wh, wt
      end
      local function f(v) return v and string.format("%.0f", v) or "" end
      rows[#rows + 1] = table.concat({ it.track, f(h), f(t), f(wh), f(wt),
        string.format("%.3f", it.from), string.format("%.3f", it.to), it.name }, "\t")
    end
  end
  if #rows == 0 then return "no clips on role tracks" end

  local dest = H.out("tsv", "track\tsound_head_ms\tsound_tail_ms\tword_head_ms\t" ..
    "word_tail_ms\tsrc_start\tsrc_end\tname\n" .. table.concat(rows, "\n"))
  local out = { string.format("%d clip(s) -> %s", #rows, dest),
    next(floors) and string.format("by sound: %d under %.0f ms", alarm, ALARM * 1000)
                 or "by sound: no floor could be measured",
    "by words, head: " .. stats(heads, 30, 150),
    "by words, tail: " .. stats(tails, 80, 350) }
  for path, db in pairs(floors) do
    out[#out + 1] = string.format("floor %.1f dB  %s", db, vo.Basename(path))
  end
  return out
end)
