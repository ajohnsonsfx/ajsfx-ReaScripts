-- @noindex
--
-- Moves the item with an exact take name onto a named track.
-- Input: <take name><TAB><track name>
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local name, track = H.need_input("<take name><TAB><track name>"):match("^(.-)\t(.+)$")
  if not name or name == "" then error("input must be <take name><TAB><track name>", 0) end
  local dest
  for i = 0, r.CountTracks(0) - 1 do
    local t = r.GetTrack(0, i)
    if H.track_name(t) == track then dest = t break end
  end
  if not dest then error("no track named " .. track, 0) end
  for _, it in ipairs(H.items()) do
    if it.name == name then
      r.Undo_BeginBlock()
      r.MoveMediaItemToTrack(it.item, dest)
      r.UpdateArrange()
      r.Undo_EndBlock("VO harness: move take", -1)
      return "moved " .. name .. " -> " .. track
    end
  end
  error("no take named " .. name, 0)
end)
