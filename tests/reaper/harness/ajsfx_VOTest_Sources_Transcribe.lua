-- @noindex
--
-- Transcribes every audio source in the project that has no current
-- transcript: the Transcribe button of VO Sources, headless.
-- Input (optional, used once): `force` also redoes the current ones.
--
-- Answers "started" at once; the work outlives the call. Poll the status file
-- it names.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo    = H.vo()
  local mode  = H.input(true)
  if mode and mode ~= "force" then error("input must be `force` or nothing", 0) end
  local force = mode == "force"
  local status_path = H.io .. H.name .. "_Status.txt"
  local function status(text) H.write(status_path, text) end
  local function base(p) return p:match("([^\\/]+)$") or p end

  local cfg = vo.LoadConfig()
  -- The default is a hair over the length of a full read; a long recording on
  -- a slow backend would be killed mid-run.
  cfg.timeout_s = 5400
  if force then cfg.force_retranscribe = true end
  local ready, why = vo.IsBackendReady(cfg)
  if not ready then
    status("FAIL: " .. tostring(why))
    error(tostring(why), 0)
  end

  local todo, names, skipped = {}, {}, 0
  for _, path in ipairs(H.sources()) do
    if not force and vo.TranscriptState(path) == "yes" then
      skipped = skipped + 1
    else
      todo[#todo + 1] = { path = path, size = vo.FileSize(path) or 0 }
      names[#names + 1] = base(path)
    end
  end
  if #todo == 0 then
    local msg = string.format("DONE: nothing to do, %d already transcribed", skipped)
    status(msg)
    return msg
  end

  status("RUNNING: " .. table.concat(names, ", "))
  H.say(string.format("started %d file(s): %s | skipped %d | status: %s",
    #todo, table.concat(names, ", "), skipped, status_path))

  local write_fails = {}
  vo.TranscribeSources(cfg, todo, {
    on_progress = function(path, i, total, info)
      local where = vo.FormatWhisperProgress(info, info and info.duration)
      status(string.format("RUNNING: %d/%d %s%s", i, total, base(path),
        where and (" -- decoding " .. where) or ""))
    end,
    -- Per file as it finishes: a later failure must not discard an earlier run.
    on_source = function(path, words, i, total)
      local ok, err = vo.WriteTranscript(path, words,
        vo.TranscriptMeta(path, vo.TranscriptBackendMeta(cfg)))
      if not ok then
        write_fails[#write_fails + 1] = path .. ": " .. tostring(err)
      end
      status(string.format("RUNNING: %d/%d done, last=%s", i, total, base(path)))
    end,
    on_done = function(results, failures)
      local done = 0
      for _ in pairs(results) do done = done + 1 end
      local lines = { string.format("DONE: transcribed %d of %d file(s)", done, #todo) }
      for _, f in ipairs(failures or {}) do
        lines[#lines + 1] = base(f.path) .. ": " .. f.reason
      end
      for _, w in ipairs(write_fails) do lines[#lines + 1] = w end
      status(table.concat(lines, "\n"))
    end,
    on_cancel = function() status("CANCELLED: finished files were kept") end,
    on_error  = function(err) status("FAIL: " .. tostring(err)) end,
  })
end)
