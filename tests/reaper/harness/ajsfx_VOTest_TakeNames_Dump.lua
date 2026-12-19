-- @noindex
--
-- Every item's take name, track and position to a file; answers with the track
-- layout and how many names are used more than once. Read-only.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local rows, counts, dupes = {}, {}, 0
  for _, it in ipairs(H.items()) do
    rows[#rows + 1] = string.format("%s\t%s\t%.3f\t%.3f", it.track, it.name, it.pos, it.len)
    if it.name ~= "" then
      counts[it.name] = (counts[it.name] or 0) + 1
      if counts[it.name] == 2 then dupes = dupes + 1 end
    end
  end
  local dest = H.out("tsv", table.concat(rows, "\n"))
  local out  = { string.format("%d item(s) -> %s | %d name(s) used more than once",
                               #rows, dest, dupes) }
  for ti = 0, r.CountTracks(0) - 1 do
    local tr = r.GetTrack(0, ti)
    out[#out + 1] = string.format("  %d [%s] folder=%.0f items=%d", ti + 1, H.track_name(tr),
      r.GetMediaTrackInfo_Value(tr, "I_FOLDERDEPTH"), r.CountTrackMediaItems(tr))
  end
  return out
end)
