-- @noindex
--
-- Times the pieces of the Overview's Reload, to find what makes REAPER pause.
-- Read-only. Run this before guessing.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo, out = H.vo(), {}
  local function time(label, fn)
    local t0 = r.time_precise()
    local ok, res = pcall(fn)
    out[#out + 1] = string.format("%-24s %8.1f ms%s", label, (r.time_precise() - t0) * 1000,
      ok and "" or "  FAILED: " .. tostring(res))
    return ok and res or nil
  end

  local items = time("CollectProjectSpans", vo.CollectProjectSpans) or {}
  out[#out + 1] = "  items: " .. #items
  local markers = time("CollectTakeMarkers", function() return vo.CollectTakeMarkers(items) end)

  local bytes, count, worst_b, worst_n = 0, 0, 0, 0
  time("read item chunks", function()
    for _, info in ipairs(items) do
      if info.item and not info.skip then
        local ok, chunk = r.GetItemStateChunk(info.item, "", false)
        if ok then
          local n = select(2, chunk:gsub("\nTKM ", ""))
          bytes, count = bytes + #chunk, count + n
          worst_b, worst_n = math.max(worst_b, #chunk), math.max(worst_n, n)
        end
      end
    end
  end)
  out[#out + 1] = string.format("  chunks: %.0f KB, worst %.0f KB | markers: %d, worst item %d",
    bytes / 1024, worst_b / 1024, count, worst_n)

  time("CountingMarkers", function()
    for _, group in pairs(markers or {}) do vo.CountingMarkers(group) end
  end)
  local read = 0
  time("read transcripts", function()
    for _, path in ipairs(vo.ProjectSourcePaths(items)) do
      if vo.ReadTranscript(path) then read = read + 1 end
    end
  end)
  out[#out + 1] = "  transcripts: " .. read
  return out
end)
