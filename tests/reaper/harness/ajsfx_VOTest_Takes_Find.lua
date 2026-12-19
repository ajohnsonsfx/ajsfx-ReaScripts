-- @noindex
--
-- Every clip whose name or take markers contain some text, with its markers,
-- fades and the transcript words under it. Read-only.
-- Input: the text, or ~id for one take marker's id.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo     = H.vo()
  local needle = H.need_input("the text to find, or ~id")
  local id     = needle:match("^~(%w+)$")
  local out    = {}
  for _, it in ipairs(H.items()) do
    local marks = H.markers(vo, it.item)
    local hit = not id and it.name:find(needle, 1, true) ~= nil
    for _, m in ipairs(marks) do
      local _, mid = vo.ParseMarkerName(m.name)
      if id then hit = hit or mid == id
      else hit = hit or tostring(m.name):find(needle, 1, true) ~= nil end
    end
    if hit then
      local function v(k) return r.GetMediaItemInfo_Value(it.item, k) end
      out[#out + 1] = string.format(
        "[%s] %q%s\n  pos %.3f len %.3f  src %.3f..%.3f  fades %.3f/%.3f (auto %.3f/%.3f)",
        it.track, it.name, it.muted and "  MUTED" or "", it.pos, it.len, it.from, it.to,
        v("D_FADEINLEN"), v("D_FADEOUTLEN"), v("D_FADEINLEN_AUTO"), v("D_FADEOUTLEN_AUTO"))
      for _, m in ipairs(marks) do
        out[#out + 1] = string.format("  marker %.3f..%.3f  %s",
          m.pos, m.pos + (m.length or 0), tostring(m.name))
      end
      local said = {}
      for _, w in ipairs(vo.WordsWithin(H.words(vo, it.path) or {}, it.from, it.to)) do
        said[#said + 1] = w.text or "?"
      end
      out[#out + 1] = "  words: " .. (#said > 0 and table.concat(said, " ") or "(none)")
    end
  end
  return #out > 0 and out or "nothing matches " .. needle
end)
