-- @noindex
--
-- Registers line CSVs in a NEW project sidecar: what "Add script" does, but
-- before the Overview is running. Uses the tool's own writer.
-- Input (optional, used once): CSV paths, one per line. Without it, every
-- *.csv in the project's SourceScripts folder.
--
-- Refuses to touch an existing sidecar: that file holds the user's marks.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
local MAPPING = { asset = "LineID", text = "Text", speaker = "Speaker" }

H.run(function()
  local vo = H.vo()
  local _, proj = r.EnumProjects(-1, "")
  if not proj or proj == "" then error("project has never been saved", 0) end
  local sidecar = vo.ProjectFilePath(proj)
  if vo.FileExists(sidecar) then
    error("sidecar already exists, refusing to overwrite: " .. sidecar, 0)
  end

  local csvs = {}
  for line in (H.input(true) or ""):gmatch("[^\r\n]+") do
    local p = H.trim(line)
    if p ~= "" and p:sub(1, 1) ~= "#" then csvs[#csvs + 1] = p end
  end
  if #csvs == 0 then
    local dir, i = proj:match("^(.*[/\\])[^/\\]*$") .. "SourceScripts", 0
    while true do
      local f = r.EnumerateFiles(dir, i)
      if not f then break end
      if f:lower():match("%.csv$") then csvs[#csvs + 1] = dir .. H.sep .. f end
      i = i + 1
    end
    table.sort(csvs)
  end
  if #csvs == 0 then error("no CSVs found for " .. proj, 0) end

  local scripts, names = {}, {}
  for _, p in ipairs(csvs) do
    if not vo.FileExists(p) then error("no such script CSV: " .. p, 0) end
    scripts[#scripts + 1] = { path = p, mapping = MAPPING, enabled = true }
    names[#names + 1] = p:match("([^\\/]+)$")
  end
  H.write(sidecar, vo.SerializeProjectFile({}, { scripts = scripts }))
  return string.format("wrote %s with %d script(s): %s",
    sidecar, #scripts, table.concat(names, ", "))
end)
