-- @noindex
--
-- Does every delivered clip's NAME agree with its MARKER and its track, and is
-- any name claimed twice? The marker is the take's identity; the name is what
-- ships. The two disagreeing is silent mis-delivery. Read-only.
--
-- Review names are <prefix><line>_s<score>, so there the test is containment.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  local vo      = H.vo()
  local cfg     = vo.LoadConfig()
  local roles   = H.roles(cfg)
  local pattern = cfg.alt_append_pattern or "_alt{n}"
  local mismatch, nomark, role_bad, dupes = {}, {}, {}, {}
  local by_name, counts = {}, {}

  for _, it in ipairs(H.items()) do
    local kind = roles[it.track:lower()]
    if kind and it.take then
      local nm, stripped = it.name, vo.StripAltSuffix(it.name, pattern)
      counts[it.track] = (counts[it.track] or 0) + 1
      by_name[nm] = (by_name[nm] or 0) + 1

      local n, assets, hit = r.GetNumTakeMarkers(it.take), {}, false
      for i = 0, n - 1 do
        local _, mname = r.GetTakeMarker(it.take, i)
        local asset = vo.ParseMarkerName(mname)
        assets[#assets + 1] = asset
        if kind == "track_review" then
          hit = hit or (asset ~= "" and nm:find(asset, 1, true) ~= nil)
        else
          hit = hit or asset == (stripped or nm)
        end
      end
      if n == 0 then
        nomark[#nomark + 1] = string.format("  [%s] %s", it.track, nm)
      elseif not hit then
        mismatch[#mismatch + 1] = string.format("  [%s] named %s, marked %s",
          it.track, nm, table.concat(assets, ", "))
      end
      if kind == "track_selects" and stripped then
        role_bad[#role_bad + 1] = "  alt name on " .. it.track .. ": " .. nm
      elseif kind == "track_alts" and not stripped and vo.Opt(cfg, "suffix_alt_names") then
        role_bad[#role_bad + 1] = "  plain name on " .. it.track .. ": " .. nm
      end
    end
  end

  for nm, c in pairs(by_name) do
    if c > 1 then dupes[#dupes + 1] = string.format("  %dx %s", c, nm) end
  end
  table.sort(dupes)
  local head = {}
  for tn, c in pairs(counts) do head[#head + 1] = tn .. "=" .. c end
  table.sort(head)
  local rep = { #head > 0 and table.concat(head, " ") or "no clips on role tracks" }
  local function section(title, list)
    rep[#rep + 1] = string.format("%s: %d", title, #list)
    for i = 1, math.min(#list, 12) do rep[#rep + 1] = list[i] end
    if #list > 12 then rep[#rep + 1] = "  ... and " .. (#list - 12) .. " more" end
  end
  section("NAME/MARKER MISMATCH", mismatch)
  section("NO TAKE MARKER", nomark)
  section("DUPLICATE NAMES", dupes)
  section("NAME/TRACK DISAGREE", role_bad)
  return rep
end)
