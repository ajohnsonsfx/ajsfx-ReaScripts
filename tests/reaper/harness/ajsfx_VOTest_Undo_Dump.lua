-- @noindex
--
-- The next undo and the next redo. Answers "did one Ctrl+Z take the whole
-- pass" without having to remember the state before it. Read-only.
local H = dofile((({ reaper.get_action_context() })[2]:match("^(.*[/\\])")) .. "ajsfx_VOTest_Lib.lua")
local r = reaper
H.run(function()
  return "NEXT UNDO: " .. (r.Undo_CanUndo2(0) or "(nothing)") ..
         "\nNEXT REDO: " .. (r.Undo_CanRedo2(0) or "(nothing)")
end)
