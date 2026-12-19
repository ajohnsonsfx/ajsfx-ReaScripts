-- @noindex
--
-- Makes a session look untouched by the tool: renames every take to its source
-- file and deletes every take marker, in one undo step. Cuts stay.
-- Input (used once): `apply`. DESTRUCTIVE; back up the .rpp first.
-- Without it, only reports what is there.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local mode = H.input(true)
  if mode and mode ~= "apply" then error("input must be `apply` or nothing", 0) end
  local apply = mode == "apply"
  local items, markers, renamed, names = 0, 0, 0, {}

  if apply then r.Undo_BeginBlock() r.PreventUIRefresh(1) end
  for _, it in ipairs(H.items()) do
    items = items + 1
    for t = 0, r.CountTakes(it.item) - 1 do
      local take = r.GetTake(it.item, t)
      if take then
        local n = r.GetNumTakeMarkers(take)
        markers = markers + n
        local _, nm = r.GetSetMediaItemTakeInfo_String(take, "P_NAME", "", false)
        names[nm] = true
        if apply then
          for m = n - 1, 0, -1 do r.DeleteTakeMarker(take, m) end
          local src  = r.GetMediaItemTake_Source(take)
          local base = (src and r.GetMediaSourceFileName(src, "") or ""):match("([^/\\]+)$")
          if base and nm ~= base then
            r.GetSetMediaItemTakeInfo_String(take, "P_NAME", base, true)
            renamed = renamed + 1
          end
        end
      end
    end
  end
  if apply then
    r.PreventUIRefresh(-1)
    r.Undo_EndBlock("VO: reset take names and markers", -1)
    r.UpdateArrange()
    return string.format("APPLIED: items=%d renamed=%d markers_deleted=%d",
      items, renamed, markers)
  end
  local distinct = 0
  for _ in pairs(names) do distinct = distinct + 1 end
  return string.format("PROBE: items=%d take_markers=%d distinct_names=%d",
    items, markers, distinct)
end)
