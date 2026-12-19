# Driving the VO tools through the Reaper MCP

Scripts that let Claude drive and measure a live REAPER session running
`VO/ajsfx_VO_Overview.lua`, without a mouse. They are for testing and
diagnosis, and are not published through ReaPack.

This repo is public. Scripts and this file name no real project, performer or
line. Anything from a real session stays in `io/`, which git ignores.

## Running one

`script_run("<folder>/ajsfx_VOTest_<Subject>_<Verb>.lua")`, where `<folder>` is
where this folder sits under REAPER's `Scripts` (normally a link named
`ajsfx-mcp-test`). `script_run` adds every script it runs to REAPER's action
list for good, so do not scatter throwaway scripts: extend one of these.

- **Input.** `script_run` passes no arguments. Write `io/<script name>.txt`
  first. Each script's header says what it takes. Where the header says "used
  once", the file is deleted after reading, so it cannot leak into a later run.
- **Output.** The answer comes back from `script_run`. Long output goes to
  `io/<script name>_Out.*` and the answer names the file.
- **Setup on a new machine.** Put the path of the repo checkout in
  `io/repo_path.txt`. REAPER sees a link's own path, so the scripts cannot find
  the repo by walking up from here.

## The scripts

| Script (`ajsfx_VOTest_…`) | What it does |
|---|---|
| `Bridge_Ping` | Checks that scripts run and the VO library loads |
| `Command_Send` / `Command_Read` | Sends the Overview a command / re-reads its last answer |
| `Overview_Start` / `_Stop` / `_Restart` | Opens, closes or reloads the Overview |
| `Overview_StartFromFolder` | Opens the Overview from another checkout |
| `ScriptCSV_Register` | Adds line CSVs to a new project sidecar |
| `Sources_Transcribe` | Transcribes the project's recordings; `force` redoes them |
| `Fixture_Build` | Builds a synthetic session in a new tab |
| `FixtureVerify_Build` | Builds the real-speech session in a new tab |
| `Session_ResetToRaw` | **Destructive.** Back to one uncut recording |
| `Session_ResetToFresh` | **Destructive** with `apply`. Clears take names and markers |
| `Takes_Pin` / `Takes_Move` | Hand-places missed takes / moves a take to a track |
| `Takes_Find` / `Takes_Dump` | Finds clips by name, marker or id / lists every named take |
| `TakeNames_Dump` / `TakeNames_Check` | Lists names and tracks / checks names against markers |
| `Markers_Dump` | Lists every take marker, and the odd ones |
| `Selected_Dump` / `Selected_Judge` | Shows the selected clips in full / what Verify would say |
| `Words_Dump` | Transcript words in a range, and the clips covering them |
| `Room_Measure` | Head and tail room per clip |
| `Levels_Measure` | Speech, room tone and floor levels, or any windows you name |
| `Leftovers_Check` | What the cut left on the recording track |
| `Settings_Dump` / `Settings_Set` | Reads / changes the live VO settings |
| `OverviewReload_Time` | Times the parts of a Reload |
| `Undo_Dump` | The next undo and redo |

`ajsfx_VOTest_Lib.lua` is shared code, not a script to run.

**Names** are `ajsfx_VOTest_<Subject>_<Verb>`: subject first so related scripts
sort together, and named for what the script does in general, never for the
session or bug it was written for.

Before anything destructive: ask the user, and back up the `.rpp`. Marks survive
a reset because they live in `<project>_vo.csv`, so reset, cut, pull reproduces
a session under the current rules.

## The Overview's command seam

The running Overview polls ExtState section `ajsfx_vo_remote`: write `command`,
poll `serial`, read `result`. `Command_Send` does this. Any unknown command,
such as `help`, answers with the current list (`REMOTE_HELP` in
`VO/ajsfx_VO_Overview.lua`).

- **Ask the window, don't rebuild the sheet.** `rows [needle]` gives the sheet
  as the Overview holds it. Rebuilding it from the library answers a different
  question the moment the two disagree, and that disagreement has twice been
  the bug.
- **Never re-send a command that timed out.** It may still be running, and
  would run twice. Poll with `Command_Read`.
- The first command after a restart can time out while the window initialises.
  If two do, the Overview has probably crashed: a Lua error stops it silently.
  `Overview_Start` answering "started" confirms it.
- Stop the Overview before editing a sidecar from outside. It holds its own
  copy and writes it over yours.

## Gotchas

- The Overview action is a toggle: firing it blind closes a running window.
  REAPER must also have its "terminate instances" answer remembered for that
  action, or the second fire opens a dialog and everything waits on it.
- A take's audio accessor is bounded by its item. Reading past the end returns
  silence, which looks like a clean measurement. `H.with_source_probe` measures
  any source time through a temporary full-length item.
- Project time is not source time: it is source time minus the take's start
  offset, plus the item's position.
- Never hard-code a dB threshold. Measure with `Levels_Measure` first.
- For room at a clip's edge use `vo.EffectiveRoom`. A plain scan for the first
  loud window misreads a neighbouring word's tail as this clip's speech.
- REAPER runs Lua 5.4, where `string.format("%d", 1.5)` is an error.
