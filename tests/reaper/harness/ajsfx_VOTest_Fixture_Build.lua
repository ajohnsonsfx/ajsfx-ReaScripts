-- @noindex
--
-- Builds a synthetic VO session in a NEW project tab: generated tone bursts, a
-- matching transcript, the repo's sample script and a sidecar, so the Overview
-- opens fully mapped without running a transcriber.
-- Files go to io/vo_fixture and are overwritten.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper

H.run(function()
  local vo  = H.vo()
  local DIR = H.io .. "vo_fixture" .. H.sep
  r.RecursiveCreateDirectory(DIR, 0)
  local wav_path = DIR .. "vo_fixture_session.wav"
  local csv_path = DIR .. "vo_sample_script.csv"
  local rpp_path = DIR .. "vo_fixture.rpp"

  ------------------------------------------------------------------
  -- The messy session from MANUAL_TEST.md section 2, as bursts.
  ------------------------------------------------------------------
  local takes = {
    { words = { "take", "one" } },                                        -- slate
    { words = { "stand", "aside", "or", "I'll", "move", "you", "myself" } }, -- PLR_002
    { words = { "sorry", "again" } },                                     -- chatter
    { words = { "intruder", "in", "the", "courtyard" } },                 -- NPC_003
    { words = { "halt", "who", "goes", "there" } },                       -- NPC_001
    { words = { "halt", "who", "goes", "there" } },                       -- NPC_001 take 2
    { words = { "I", "have", "business", "with", "the", "captain" } },    -- PLR_001
    { words = { "open", "the", "north", "gate", "quickly" } },            -- NPC_002
  }

  local WORD_DUR, WORD_GAP, TAKE_GAP, LEAD = 0.35, 0.10, 1.50, 0.60
  local words, bursts = {}, {}
  local t = LEAD
  for _, take in ipairs(takes) do
    local burst = { t, nil }
    for _, w in ipairs(take.words) do
      words[#words + 1] = { t0 = t, t1 = t + WORD_DUR, text = w }
      t = t + WORD_DUR + WORD_GAP
    end
    burst[2] = t - WORD_GAP
    bursts[#bursts + 1] = burst
    t = t + TAKE_GAP
  end
  local TOTAL_S = t + 0.5

  ------------------------------------------------------------------
  -- 16-bit mono wav: -12 dBFS tone in each burst, -60 dBFS floor.
  ------------------------------------------------------------------
  local RATE = 24000
  local function le16(v)
    if v < 0 then v = v + 65536 end
    return string.char(v % 256, math.floor(v / 256) % 256)
  end
  local function le32(v)
    return string.char(v % 256, math.floor(v / 256) % 256,
                       math.floor(v / 65536) % 256, math.floor(v / 16777216) % 256)
  end
  local n = math.floor(TOTAL_S * RATE)
  local tone  = 32767 * (10 ^ (-12 / 20))
  local floor_a = 32767 * (10 ^ (-60 / 20))
  local chunks, cur = {}, {}
  local bi = 1
  for i = 0, n - 1 do
    local ts = i / RATE
    local v = floor_a * math.sin(2 * math.pi * 3000 * ts)
    while bi <= #bursts and ts >= bursts[bi][2] do bi = bi + 1 end
    if bi <= #bursts and ts >= bursts[bi][1] and ts < bursts[bi][2] then
      v = tone * math.sin(2 * math.pi * 440 * ts)
    end
    cur[#cur + 1] = le16(math.floor(v + 0.5))
    if #cur >= 8192 then chunks[#chunks + 1] = table.concat(cur); cur = {} end
  end
  chunks[#chunks + 1] = table.concat(cur)
  local data = table.concat(chunks)
  local f = assert(io.open(wav_path, "wb"), "cannot write wav")
  f:write("RIFF", le32(36 + #data), "WAVE",
          "fmt ", le32(16), le16(1), le16(1),
          le32(RATE), le32(RATE * 2), le16(2), le16(16),
          "data", le32(#data))
  f:write(data); f:close()

  ------------------------------------------------------------------
  -- Script CSV: copy of tests/fixtures/vo_sample_script.csv.
  ------------------------------------------------------------------
  local src = assert(io.open(H.repo() .. "tests/fixtures/vo_sample_script.csv", "rb"))
  local csv_text = src:read("a"); src:close()
  local cf = assert(io.open(csv_path, "wb")); cf:write(csv_text); cf:close()

  ------------------------------------------------------------------
  -- New tab, insert the wav, save the project.
  ------------------------------------------------------------------
  r.Main_OnCommand(40859, 0)          -- new project tab
  r.InsertTrackAtIndex(0, true)
  local track = r.GetTrack(0, 0)
  r.GetSetMediaTrackInfo_String(track, "P_NAME", "vo_fixture_session", true)
  r.SetOnlyTrackSelected(track)
  r.SetEditCurPos(0, false, false)
  r.InsertMedia(wav_path, 0)
  local item = r.GetTrackMediaItem(track, 0)
  if not item then error("InsertMedia produced no item") end
  -- 8: the tab takes the file name. Without it the tab stays unsaved and
  -- nothing finds its sidecar.
  r.Main_SaveProjectEx(0, rpp_path, 8)

  ------------------------------------------------------------------
  -- Transcript sidecar (hash-matched to the wav) and project sidecar.
  ------------------------------------------------------------------
  local okw, why = vo.WriteTranscript(wav_path, words,
    vo.TranscriptMeta(wav_path, { backend = "fixture", model = "none", language = "en" }))
  if not okw then error("WriteTranscript: " .. tostring(why)) end
  local state = vo.TranscriptState(wav_path)
  if state ~= "yes" then error("transcript state is " .. tostring(state)) end

  local meta = {
    scripts = { { path = csv_path,
                  mapping = { asset = "Filename", text = "Line Text", speaker = "Character" },
                  enabled = true } },
  }
  local sidecar = vo.ProjectFilePath(rpp_path)
  local pf = assert(io.open(sidecar, "wb"), "cannot write project sidecar")
  pf:write(vo.SerializeProjectFile({}, meta)); pf:close()

  return string.format("OK: %d words, %d bursts, wav %.1fs, transcript=%s\nrpp=%s\nsidecar=%s",
    #words, #bursts, TOTAL_S, state, rpp_path, sidecar)
end)
