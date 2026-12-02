# Headless Batch Processing (AutoCAD Core Console)

Run AutoLISP against DWG files **without opening the AutoCAD GUI**. Loaded on demand by SKILL.md when the task involves batch editing, survey/report of drawings, or CI-style drawing checks.

## What Core Console is (official facts)

`accoreconsole.exe` is a version of AutoCAD **without a GUI**, based on the AutoCAD "core" (`accore.dll`). Designed for batch processing drawings and repetitive tasks that need no user interaction. Located at `C:\Program Files\Autodesk\AutoCAD <year>\accoreconsole.exe`.

**Official syntax:**
```
AcCoreConsole.exe [/i <drawing>] /s <script> [/product <name>] [/l <locale>]
                  [/isolate <dir>] [/readonly] [/p[rofile] <name>] [/loadmodule <file>]
```
Example: `accoreconsole.exe /i "Floor Plan.dwg" /s "cleanup.scr" /product ACAD /l en-US`

| Switch | Meaning |
| --- | --- |
| `/i` | DWG file to open |
| `/s` | script file to execute after opening |
| `/product` | product to use (e.g. `ACAD` when toolsets are installed) |
| `/l` | language (e.g. `en-US`) |
| `/readonly` | open the DWG read-only |
| `/p` | profile name |
| `/isolate` | isolation folder |

Source: https://help.autodesk.com/view/OARX/2025/FRA/?guid=AUTOCAD_CORE_CONSOLE

## Hard limitations (official — design around these)

- **ActiveX API is NOT available** in Core Console for AutoLISP or any language. Do not write `vlax-*`/`vla-*` dependent code for headless runs — use native `entget`/`entmod`/`command-s` instead. (This differs from GUI AutoCAD and from LT 2024+, where a core subset of ActiveX works.)
- **Any command that opens a dialog or palette is unavailable.** Use the command-line variant: `-LAYER` not `LAYER`, `-HATCHEDIT` not `HATCHEDIT`, `CHPROP`/`CHANGE` instead of the Properties palette.
- Supported APIs: full set of AutoLISP (minus ActiveX), .NET assemblies, ObjectARX — but .NET/ARX code must not touch UI libraries.
- Some commands are simply unsupported (`CUI`, `PROPERTIES`, `QUICKCALC`, `RIBBON`, etc.). Test unfamiliar commands.
- **Trust paths matter**: LISP loaded from a folder outside `TRUSTEDPATHS` may be **silently skipped** with no error when `SECURELOAD=1`. Fix in the script: set `SECURELOAD` to 0 (inside the console process only) or add the folder to trusted paths.
- Express Tools is not preloaded — load it explicitly in the script if needed.
- Startup sequence differs from GUI AutoCAD; `acaddoc.lsp` auto-load is not reliable — explicitly `(load "path/to/file.lsp")` from the script.

## Standard workflow: survey → write → run → check

Use this loop for any headless edit request (adapted from xy425yi/claude-cad-skill, battle-tested on real construction documents):

1. **Survey** — before editing, inventory the drawing: `(ssget "X" '((0 . "INSERT")))` for blocks, layer list, handles of target objects. Identify objects **by handle**, not by name or position.
2. **Write** — produce a short AutoLISP script using native functions (`command-s` / `entmod`). Avoid ActiveX.
3. **Run** — `accoreconsole.exe /i input.dwg /s job.scr`, where `job.scr` is:
   ```
   (load "D:\\work\\edit.lsp")
   (c:MYEDIT)
   QUIT
   Y
   ```
   For a batch over many drawings, drive the console from PowerShell (see `scripts/build.ps1` for the pattern).
4. **Check** — re-open/read back the result, verify the expected entities/values, and (if plotting) plot to PDF and inspect. **A save is not proof the edit landed.**

## Backup and safety (non-negotiable)

- **Copy the DWG to a timestamped `*.bak.dwg` before every edit run.** Never edit the only copy.
- Keep one clean process per job (Core Console exits after each run) — avoids residual state.
- Never use a headless run to "test" on the original file. Work on copies, promote only after the check step passes.
- Log `dwg name`, script name, start time, exit code, and verification result.

## Scratch files

Write temporary `.lsp`, `.scr`, and test outputs to a dedicated folder (e.g. `%LOCALAPPDATA%\Temp\alc-batch`), not next to the source drawings. Clean up after a successful job; keep them on failure for diagnosis.

## Minimal working example

`edit.lsp`:
```lisp
(defun c:MYEDIT (/ ss i en ed)
  (setq ss (ssget "X" '((0 . "TEXT") (8 . "NOTES"))))
  (if ss
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq en (ssname ss i) ed (entget en))
        (setq ed (subst (cons 40 3.0) (assoc 40 ed) ed))
        (entmod ed)
        (setq i (1+ i)))))
  (princ (strcat "\nUpdated " (itoa i) " text entities."))
  (princ))
```

`job.scr`:
```
(load "D:\\work\\edit.lsp")
(c:MYEDIT)
QUIT
Y
```

Command:
```
"C:\Program Files\Autodesk\AutoCAD 2024\accoreconsole.exe" /i "D:\work\A-101.dwg" /s "D:\work\job.scr" /product ACAD /l en-US
```

> Note: Core Console writes result text using the local code page on some versions (Windows-1252). If parsing output programmatically, decode accordingly — do not assume UTF-8.

## When NOT to use headless

- Interactive routines needing point picks, object selection by the user, or DCL dialogs — those require the GUI.
- Anything needing ActiveX/COM, dynamic blocks via .NET, or third-party ARX that isn't console-capable.
- Quick one-off edits on a single open drawing — GUI `command-s` is simpler.

## Sources
- Autodesk Core Console official docs (syntax, limitations): https://help.autodesk.com/view/OARX/2025/FRA/?guid=AUTOCAD_CORE_CONSOLE
- xy425yi/claude-cad-skill (survey→write→run→check loop, backup discipline): https://github.com/xy425yi/claude-cad-skill
- Autodesk forum notes on SECURELOAD / trusted paths behavior in Core Console.
