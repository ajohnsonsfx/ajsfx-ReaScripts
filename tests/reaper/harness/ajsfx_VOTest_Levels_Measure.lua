-- @noindex
--
-- What speech and room tone actually read on each recording, and the floor the
-- cutter measures from it. Run it before trusting any edge statistic.
-- Input (optional, used once): source-time windows to measure as well, one per
-- line, `<from> <to> <label>`. Speech sits tens of dB above room, so this tells
-- a word that was said from one the recogniser made up.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo, out, windows = H.vo(), {}, {}
  local cfg = vo.LoadConfig()
  for line in (H.input(true) or ""):gmatch("[^\r\n]+") do
    local a, b, label = line:match("^%s*([%d%.]+)%s+([%d%.]+)%s*(.*)$")
    a, b = tonumber(a or ""), tonumber(b or "")
    if not (a and b and b > a) then error("cannot read a window from: " .. line, 0) end
    windows[#windows + 1] = { a, b, label }
  end

  for _, path in ipairs(H.sources()) do
    out[#out + 1] = vo.Basename(path)
    local words = H.words(vo, path) or {}
    H.with_source_probe(vo, path, function(probe, at)
      local function db(a, b) return probe(at + a, at + b) or -150 end
      local shown, gaps, prev = 0, {}, nil
      for _, w in ipairs(words) do
        if shown < 4 and w.t1 - w.t0 > 0.25 then
          local mid = (w.t0 + w.t1) / 2
          out[#out + 1] = string.format("  speech @%.1f  %.1f dB", w.t0, db(mid - 0.05, mid + 0.05))
          shown = shown + 1
        end
        if prev and w.t0 - prev > 0.5 then gaps[#gaps + 1] = { prev, w.t0 } end
        prev = w.t1
      end
      table.sort(gaps, function(a, b) return a[2] - a[1] > b[2] - b[1] end)
      for i = 1, math.min(4, #gaps) do
        local g = gaps[i]
        local mid = (g[1] + g[2]) / 2
        out[#out + 1] = string.format("  room   @%.1f  %.1f dB (%.1fs gap)",
          g[1], db(mid - 0.05, mid + 0.05), g[2] - g[1])
      end
      if #words == 0 then
        out[#out + 1] = "  no transcript, so no speech or floor figures"
      else
        local floor = H.noise_floor(vo, cfg, words, probe, at)
        out[#out + 1] = floor and string.format("  measured floor: %.1f dB", floor)
                              or "  no gap long enough to measure a floor"
      end
      for _, w in ipairs(windows) do
        out[#out + 1] = string.format("  %.2f..%.2f  %.1f dB  %s", w[1], w[2], db(w[1], w[2]), w[3])
      end
    end)
  end
  return #out > 0 and out or "no audio in the project"
end)
