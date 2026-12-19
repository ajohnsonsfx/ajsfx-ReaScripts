-- @noindex
--
-- The speech fixture: a real voice recording (io/verify_fixture/
-- verify_session.wav, not in the repo) with the repo's sample script, for
-- testing Verify against a real transcriber.
-- Input (optional, used once):
--   build    (default) open it in a NEW project tab and write its sidecar.
--            Then run Sources_Transcribe in that tab.
--   sidecar  only rewrite the sidecar
--   status   report the transcript's state and first words
-- Close the Overview before the first two.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo   = H.vo()
  local mode = H.input(true) or "build"
  local DIR  = H.io .. "verify_fixture" .. H.sep
  local wav  = DIR .. "verify_session.wav"
  local csv  = DIR .. "vo_sample_script.csv"
  local rpp  = DIR .. "verify_fixture.rpp"
  if not vo.FileExists(wav) then error("speech wav missing: " .. wav, 0) end

  if mode == "status" then
    local words, texts = H.words(vo, wav) or {}, {}
    for i = 1, math.min(#words, 24) do texts[i] = words[i].text end
    return string.format("state=%s | words=%d | %s",
      tostring(vo.TranscriptState(wav)), #words, table.concat(texts, " "))
  elseif mode ~= "build" and mode ~= "sidecar" then
    error("input must be build, sidecar or status", 0)
  end
  if select(2, H.overview()) then
    error("close the Overview first: it would flush its own sidecar over this one", 0)
  end

  H.write(csv, H.read(H.repo() .. "tests/fixtures/vo_sample_script.csv")
               or error("sample script missing from the repo", 0))
  if mode == "build" then
    r.Main_OnCommand(40859, 0)          -- new project tab
    r.InsertTrackAtIndex(0, true)
    local track = r.GetTrack(0, 0)
    r.GetSetMediaTrackInfo_String(track, "P_NAME", "verify_session", true)
    r.SetOnlyTrackSelected(track)
    r.SetEditCurPos(0, false, false)
    r.InsertMedia(wav, 0)
    if not r.GetTrackMediaItem(track, 0) then error("InsertMedia produced no item", 0) end
    -- 8: the tab takes the file name. Without it the tab stays unsaved and
    -- nothing finds its sidecar.
    r.Main_SaveProjectEx(0, rpp, 8)
  end
  local sidecar = H.write(vo.ProjectFilePath(rpp), vo.SerializeProjectFile({}, {
    scripts = { { path = csv, enabled = true,
                  mapping = { asset = "Filename", text = "Line Text", speaker = "Character" } } },
  }))
  return "OK " .. mode .. " | rpp=" .. rpp .. " | sidecar=" .. sidecar
end)
