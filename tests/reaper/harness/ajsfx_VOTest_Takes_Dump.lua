-- @noindex
--
-- Every named take as a table: track, name, source file, source window and the
-- script line it claims. Read-only. This is the list an independent audit of
-- the audio works from. Answers with the file it wrote.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo    = H.vo()
  local cfg   = vo.LoadConfig()
  local lines, why = H.script_lines(vo, cfg)
  local index = vo.BuildNameIndex(lines)
  local out   = { "track\tname\tpath\tsrc_start\tsrc_len\tline_text" }
  for _, it in ipairs(H.items()) do
    if it.name ~= "" and not it.name:lower():find("%.wav$") then
      local base = vo.StripAltSuffix(it.name, cfg.alt_append_pattern) or it.name
      local at   = vo.ResolveItemName(index, base)
      local text = at and lines[at] and lines[at].text or ""
      out[#out + 1] = string.format("%s\t%s\t%s\t%.3f\t%.3f\t%s", it.track, it.name,
        it.path, it.from, it.to - it.from, (text:gsub("[\t\r\n]", " ")))
    end
  end
  local dest = H.out("tsv", table.concat(out, "\n"))
  return string.format("wrote %d take(s) to %s | script lines=%d%s | whisper_bin=%s | model=%s",
    #out - 1, dest, #lines, why and (" (" .. why .. ")") or "",
    tostring(cfg.whisper_bin), tostring(cfg.whisper_model))
end)
