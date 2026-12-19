-- @noindex
--
-- Puts the CURRENT project back to its raw recording: deletes the role tracks
-- and every item on the recording track, then lays down one full-length item.
--
-- DESTRUCTIVE to every cut in the project. Confirm with the user and back up
-- the .rpp first. Marks and transcripts survive (they live beside the
-- project), so cutting again reproduces the session under the current rules.
--
-- The recording track is the parent of a role track, else the first track. The
-- source is whatever it plays, at position 0 for its full length.
-- Input (optional, used once), when the recording was laid out differently:
--   <wav>|<position>|<length>|<source offset>
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo    = H.vo()
  local spec  = H.input(true)
  local names = H.roles(vo.LoadConfig())

  local rec, roles = nil, {}
  for ti = 0, r.CountTracks(0) - 1 do
    local tr = r.GetTrack(0, ti)
    if names[H.track_name(tr):lower()] then
      roles[#roles + 1] = tr
      rec = rec or r.GetParentTrack(tr)
    end
  end
  rec = rec or r.GetTrack(0, 0)
  if not rec then error("no recording track", 0) end
  -- With no parent, the fallback can BE a role track, and those get deleted.
  if names[H.track_name(rec):lower()] then
    error("no recording track: the first track is " .. H.track_name(rec), 0)
  end

  local path, pos, len, offs
  if spec then
    path, pos, len, offs = spec:match("^([^|]+)|([^|]+)|([^|]+)|([^|]+)$")
    pos, len, offs = tonumber(pos or ""), tonumber(len or ""), tonumber(offs or "")
    if not (path and pos and len and offs) then
      error("input must be <wav>|<position>|<length>|<offset>, got: " .. spec, 0)
    end
  else
    local function source_on(tr)
      for i = 0, r.CountTrackMediaItems(tr) - 1 do
        local it = H.info(r.GetTrackMediaItem(tr, i))
        if it.path ~= "" then return it.path end
      end
    end
    path = source_on(rec)
    for _, tr in ipairs(roles) do path = path or source_on(tr) end
    if not path then error("no audio source found in this project", 0) end
  end
  -- Checked before anything is deleted.
  if not vo.FileExists(path) then error("source file missing: " .. path, 0) end
  local src  = r.PCM_Source_CreateFromFile(path)
  local full = src and r.GetMediaSourceLength(src) or 0
  if full <= 0 then error("source reports no length: " .. path, 0) end
  pos, len, offs = pos or 0, len or full, offs or 0

  r.Undo_BeginBlock()
  r.PreventUIRefresh(1)
  for i = #roles, 1, -1 do r.DeleteTrack(roles[i]) end
  while r.CountTrackMediaItems(rec) > 0 do
    r.DeleteTrackMediaItem(rec, r.GetTrackMediaItem(rec, 0))
  end
  r.SetMediaTrackInfo_Value(rec, "I_FOLDERDEPTH", 0)
  local item = r.AddMediaItemToTrack(rec)
  local take = r.AddTakeToMediaItem(item)
  local base = path:match("([^\\/]+)$") or path
  r.SetMediaItemTake_Source(take, src)
  r.SetMediaItemInfo_Value(item, "D_POSITION", pos)
  r.SetMediaItemInfo_Value(item, "D_LENGTH", len)
  r.SetMediaItemTakeInfo_Value(take, "D_STARTOFFS", offs)
  r.GetSetMediaItemTakeInfo_String(take, "P_NAME", base, true)
  r.PreventUIRefresh(-1)
  r.Undo_EndBlock("VO: reset session to raw recording", -1)
  r.UpdateArrange()

  return string.format("reset [%s] to 1 item: %s @%.3f len %.3f offs %.3f | " ..
    "deleted %d role track(s) | tracks now %d",
    H.track_name(rec), base, pos, len, offs, #roles, r.CountTracks(0))
end)
