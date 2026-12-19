-- @noindex
--
-- Hand-places takes the matcher missed, by writing Pin rows into the project
-- sidecar. Input, one per line; blank lines and # lines are skipped:
--   <line name>|<source start>|<stop>|<source file, if not the only one>
--
-- The input is the whole truth: pins not in it are removed. Marks are kept.
-- The Overview must be closed, or it flushes its own copy back over these.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo   = H.vo()
  local text = H.need_input("the pins")
  if select(2, H.overview()) then error("close the Overview first", 0) end

  local _, proj = r.EnumProjects(-1, "")
  if not proj or proj == "" then error("project has never been saved", 0) end
  local sidecar = vo.ProjectFilePath(proj)
  local parsed, why = vo.ParseProjectFile(
    H.read(sidecar) or error("no sidecar at " .. sidecar, 0))
  if not parsed then error("cannot parse sidecar: " .. tostring(why), 0) end

  local sources, pins, errors = H.sources(), {}, {}
  for line in text:gmatch("[^\r\n]+") do
    line = H.trim(line)
    if line ~= "" and line:sub(1, 1) ~= "#" then
      local asset, from, to, src = line:match("^([^|]+)|([^|]+)|([^|]+)|?(.*)$")
      from, to = tonumber(from or ""), tonumber(to or "")
      if src == "" then src = #sources == 1 and sources[1] or nil end
      if not (asset and from and to) then
        errors[#errors + 1] = "unparseable: " .. line
      elseif not src then
        errors[#errors + 1] = "name the source file, the project has " ..
                              #sources .. ": " .. line
      elseif to <= from then
        errors[#errors + 1] = "stop is not after start: " .. line
      else
        pins[#pins + 1] = { asset = asset, source = src, start = from, stop = to }
      end
    end
  end
  if #errors > 0 then
    error("nothing written:\n" .. table.concat(errors, "\n"), 0)
  end

  local was = #parsed.pins
  H.write(sidecar, vo.SerializeProjectFile(parsed.entries, {
    scripts = parsed.scripts, appends = parsed.appends,
    pins = pins, view = parsed.view,
  }))
  return string.format("wrote %d pin(s), was %d, in %s", #pins, was, vo.Basename(sidecar))
end)
