-- @noindex
--
-- Shared by every ajsfx_VOTest_ script: where things live, how a script takes
-- input (script_run passes no arguments), and how it answers.
--
--   io/<Script>.txt      input, written before the run
--   io/<Script>_Out.*    output too long for the answer
--   io/repo_path.txt     path of the ajsfx-ReaScripts checkout, needed when
--                        this folder is reached through a link

local r = reaper
local M = {}

M.sep = package.config:sub(1, 1)
local full = ({ r.get_action_context() })[2] or ""
M.here = full:match("^(.*[/\\])") or ""
M.name = full:match("([^/\\]+)%.lua$") or "unknown"
M.io   = M.here .. "io" .. M.sep

function M.say(text)
  r.SetExtState("reaper_mcp_script_result", "last_result", tostring(text), false)
end

function M.read(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local text = f:read("a")
  f:close()
  return text
end

function M.write(path, text)
  local f, err = io.open(path, "wb")
  if not f then error("cannot write " .. path .. ": " .. tostring(err), 0) end
  f:write(text)
  f:close()
  return path
end

function M.trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

function M.in_path() return M.io .. M.name .. ".txt" end

-- The input text, or nil when there is none. `once` deletes the file after
-- reading: used where a forgotten input would change what the NEXT run does.
function M.input(once)
  local path = M.in_path()
  local text = M.read(path)
  if not text then return nil end
  if once then
    local ok, err = os.remove(path)
    if not ok then error("cannot clear " .. path .. ": " .. tostring(err), 0) end
  end
  text = M.trim(text)
  return text ~= "" and text or nil
end

function M.need_input(what, once)
  return M.input(once) or
    error("write " .. what .. " to " .. M.in_path() .. " first", 0)
end

-- Writes a long result beside the inputs and returns its path.
function M.out(ext, text)
  return M.write(M.io .. M.name .. "_Out." .. ext, text)
end

function M.repo()
  local named = M.read(M.io .. "repo_path.txt")
  local root = named and (M.trim(named):gsub("\\", "/"):gsub("/+$", "")) .. "/"
               or (M.here .. "../../../")
  if not M.read(root .. "VO/lib/ajsfx_vo.lua") then
    error("no VO/lib/ajsfx_vo.lua under " .. root ..
          " -- put the checkout's path in " .. M.io .. "repo_path.txt", 0)
  end
  return root
end

function M.vo()
  local root = M.repo()
  package.path = root .. "VO/?.lua;" .. root .. "?.lua;" .. package.path
  return require("lib.ajsfx_vo")
end

-- Runs fn and answers with what it returns. A script that answers later
-- returns nil and calls M.say itself.
function M.run(fn)
  r.RecursiveCreateDirectory(M.io, 0)
  local ok, res = pcall(fn)
  if not ok then M.say("FAIL: " .. tostring(res))
  elseif res ~= nil then
    M.say(type(res) == "table" and table.concat(res, "\n") or res)
  end
end

-- The Overview's command id, and whether it is running. The action is a TOGGLE.
function M.overview()
  local cmd = r.NamedCommandLookup("_RS983a1777a1c73b70827e8397e1c2988a5f06b502")
  if cmd == 0 then error("VO Overview action not found in the action list", 0) end
  return cmd, r.GetToggleCommandState(cmd) == 1
end

--------------------------------
-- Project walking
--------------------------------

function M.track_name(tr)
  local _, n = r.GetSetMediaTrackInfo_String(tr, "P_NAME", "", false)
  return n
end

-- Everything the probes ask about one item.
function M.info(item)
  local tk = r.GetActiveTake(item)
  local tr = r.GetMediaItem_Track(item)
  local t = {
    item = item, take = tk, track = M.track_name(tr), tr = tr,
    pos = r.GetMediaItemInfo_Value(item, "D_POSITION"),
    len = r.GetMediaItemInfo_Value(item, "D_LENGTH"),
    muted = r.GetMediaItemInfo_Value(item, "B_MUTE") > 0.5,
    name = "", path = "", from = 0, to = 0, rate = 1, audio = false,
  }
  if tk then
    local _, nm = r.GetSetMediaItemTakeInfo_String(tk, "P_NAME", "", false)
    t.name = nm
    t.rate = r.GetMediaItemTakeInfo_Value(tk, "D_PLAYRATE")
    if t.rate <= 0 then t.rate = 1 end
    t.from = r.GetMediaItemTakeInfo_Value(tk, "D_STARTOFFS")
    t.to   = t.from + t.len * t.rate
    t.audio = not r.TakeIsMIDI(tk)
    local src = t.audio and r.GetMediaItemTake_Source(tk)
    t.path = src and r.GetMediaSourceFileName(src, "") or ""
  end
  return t
end

-- Every item, track by track in timeline order.
function M.items()
  local out = {}
  for ti = 0, r.CountTracks(0) - 1 do
    local tr = r.GetTrack(0, ti)
    for ii = 0, r.CountTrackMediaItems(tr) - 1 do
      out[#out + 1] = M.info(r.GetTrackMediaItem(tr, ii))
    end
  end
  return out
end

function M.selected()
  local out = {}
  for i = 0, r.CountSelectedMediaItems(0) - 1 do
    out[#out + 1] = M.info(r.GetSelectedMediaItem(0, i))
  end
  return out
end

-- Distinct audio files in the project, in project order.
function M.sources()
  local seen, out = {}, {}
  for _, it in ipairs(M.items()) do
    if it.path ~= "" and not seen[it.path] then
      seen[it.path] = true
      out[#out + 1] = it.path
    end
  end
  return out
end

-- Take markers with their lengths, which only the item chunk carries.
function M.markers(vo, item)
  local ok, chunk = r.GetItemStateChunk(item, "", false)
  return ok and vo.ParseTKMChunk(chunk) or {}
end

-- Lower-cased track name -> "track_selects" / "track_alts" / "track_review" /
-- "track_outs". Asked by NAME, not through vo.MarkFromTrack: that maps Review
-- to nil on purpose ("undecided" is the absence of a mark), so a role scan
-- walks straight past a track holding a whole session's takes.
function M.roles(cfg)
  local out = { selects = "track_selects", alts = "track_alts",
                review = "track_review", outs = "track_outs" }
  for _, k in ipairs({ "track_selects", "track_alts", "track_review", "track_outs" }) do
    if type(cfg[k]) == "string" and cfg[k] ~= "" then out[cfg[k]:lower()] = k end
  end
  return out
end

-- The project's script lines, through the loader the Overview uses. The second
-- value says why there are none.
function M.script_lines(vo, cfg)
  local _, proj = r.EnumProjects(-1, "")
  if not proj or proj == "" then return {}, "project has never been saved" end
  local text = M.read(vo.ProjectFilePath(proj))
  if not text then return {}, "no project sidecar" end
  local parsed, why = vo.ParseProjectFile(text)
  if not parsed then return {}, "cannot parse sidecar: " .. tostring(why) end
  local loaded = vo.LoadScripts(parsed.scripts or {}, M.read,
    { skip_values = cfg.skip_values, column_mapping = cfg.column_mapping })
  return loaded.lines or {}
end

-- A file's transcript words, or nil when it has none.
local word_cache = {}
function M.words(vo, path)
  if word_cache[path] == nil then
    local parsed = path ~= "" and vo.ReadTranscript(path)
    word_cache[path] = parsed and parsed.words or false
  end
  return word_cache[path] or nil
end

-- Calls fn(probe, at) with a level probe over the WHOLE source, where source
-- time t is probed at `at + t`. A take's accessor is bounded by its item, so
-- probing through a cut clip reads silence outside it -- which looks exactly
-- like a clean measurement. The temporary item is always removed.
function M.with_source_probe(vo, path, fn)
  local tr = r.GetTrack(0, 0) or error("no tracks", 0)
  local at = 100000.0
  local item = r.AddMediaItemToTrack(tr)
  local ok, res = pcall(function()
    local tk  = r.AddTakeToMediaItem(item)
    local pcm = r.PCM_Source_CreateFromFile(path) or error("cannot open " .. path, 0)
    r.SetMediaItemTake_Source(tk, pcm)
    r.SetMediaItemInfo_Value(item, "D_POSITION", at)
    r.SetMediaItemInfo_Value(item, "D_LENGTH", (r.GetMediaSourceLength(pcm)))
    r.SetMediaItemTakeInfo_Value(tk, "D_STARTOFFS", 0)
    local probe, destroy = vo.MakeTakeProbe(tk)
    if not probe then error("cannot probe " .. path, 0) end
    local fine, out = pcall(fn, probe, at)
    destroy()
    if not fine then error(out, 0) end
    return out
  end)
  r.DeleteTrackMediaItem(tr, item)
  r.UpdateArrange()
  if not ok then error(res, 0) end
  return res
end

-- The floor the cutter snaps against, MEASURED from the gaps between words.
-- Never assume a dB figure: -45 dB read one session's room tone as speech.
function M.noise_floor(vo, cfg, words, probe, at)
  local gaps, prev = {}, nil
  for _, w in ipairs(words) do
    if prev and (w.t0 - prev) > vo.Opt(cfg, "snap_min_silence") then
      gaps[#gaps + 1] = { from = at + prev, to = at + w.t0 }
    end
    prev = w.t1
  end
  return vo.MeasureNoiseFloor(gaps, probe, cfg)
end

return M
