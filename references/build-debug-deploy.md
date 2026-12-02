# Build, Debug, Deploy, Diagnose AutoLISP Plugins

Loaded on demand by SKILL.md.

## File types

| Extension | Meaning |
| --- | --- |
| `.lsp` | Source AutoLISP, plain text |
| `.fas` | Compiled single LSP file (fast-load) |
| `.vlx` | Visual LISP application — bundles multiple LSP + DCL + resources, can have namespace |
| `.dcl` | Dialog definition file |
| `.mnl` | Menu-associated LISP, auto-loads with same-named CUIx |
| `.prj` | Visual LISP project file (source list for compilation) |

## Loading

```lisp
(load "path/to/file.lsp")          ; AutoLISP load
(load "path/to/file.fas")          ; compiled
(autoload "file" '("cmd1" "cmd2")) ; lazy load commands on first use
```

At AutoCAD startup: APPLOAD dialog, `acad.lsp`, `acaddoc.lsp`, Startup Suite, or CUIx `.mnl`.

**Platform boundary (official)**: AutoLISP is **not available in AutoCAD LT for Mac**. AutoCAD LT for Windows supports it from 2024. MNL auto-loading with a same-named CUIx does not happen in LT — load via `(load ...)` from another LISP file.

**Path escaping**: LISP strings treat `\` as an escape character — always double it: `(load "D:\\lisp\\cth")`. Single backslashes silently break loading.

**`acad.lsp` vs `acaddoc.lsp`** (controlled by `ACADLSPASDOC`):
- `ACADLSPASDOC=0` (traditional): `acad.lsp` loads only in the first drawing of a session — good for performance.
- `ACADLSPASDOC=1`: `acad.lsp` loads in every document.
- `acaddoc.lsp`: always loads per document — preferred for tools that must be available in every drawing.
- **Never add an untested routine to `acad.lsp`** — a load error there breaks every drawing startup.

**`load_dialog` search order** (when no path given): current working directory → drawing file directory → AutoCAD support file search path → AutoCAD program directory. Returns `-1` if none found. Best practice: put `.lsp`/`.dcl`/`.sld` together in the support path or use absolute paths.

> LT 2024 note: MNL files are NOT auto-loaded with same-named CUIx; load explicitly from another LISP.

## Debug / IDE by version

- **2014-2020 (and LISPSYS=0)**: Visual LISP IDE — command `VLIDE`. Tools: console, watch, breakpoints, step, Apropos, inspect.
- **2021+**: AutoCAD AutoLISP Extension for VS Code — requires `LISPSYS` = 1 or 2. `LISPSYS` = 0 keeps legacy engine + VLIDE. VLIDE retired (to be removed in future).
- **LT 2024+**: no VLIDE, no VS Code debugging. Use `(princ)`/`(alert)` tracing only.

Debug helpers:
```lisp
(princ (strcat "\nval=" (rtos x 2 4)))  ; print to command line
(alert (vl-prin1-to-string data))        ; modal inspect
(vl-bt)                                  ; stack trace in VLIDE
!var                                     ; inspect a variable at the command prompt
```

**DCL-specific debugging**: preview layout with `VIEWDCL.LSP` before wiring LISP; DCL syntax errors are written to `ACAD.DCE` in the working directory (open with Notepad). Reload quickly with `(load "...")` after edits.

## Undo grouping (professional pattern)

```lisp
(command "._undo" "_be")   ; begin
;; ... modifications ...
(command "._undo" "_e")    ; end — one U rolls back everything
```

Or use `*error*` to close the group on failure — see compat-patterns.md §8.

## Compile (FAS/VLX)

Visual LISP IDE: File → Build → Application, or use `vlisp-compile`.

```lisp
(vlisp-compile 'st "source.lsp" "output.fas")
; 'st = standard, 'opt = optimized, 'l = link
```

**Compilation compatibility (official)**: `LISPSYS` controls compiled encoding. A file compiled with `LISPSYS=1` is **Unicode format and cannot load in AutoCAD 2020 or earlier**. To keep backward compatibility, set `LISPSYS` to `0` or `2` before compiling (MBCS format, limits Unicode support). `VLISP`/`MAKELISPAPP` use the current `LISPSYS` value. See version-matrix.md LISPSYS table.

Batch compilation on Windows: `powershell -File scripts/build.ps1 -Source <dir> -Out <dir>`
The script uses accoreconsole / VLISP where available; falls back to reporting what needs the IDE.

Packaging a VLX project (`.prj`):
```
;; myapp.prj
source1.lsp
source2.lsp
dialogs.dcl
```

## Deploy

1. Put `.vlx`/`.fas`/`.lsp` (+ `.dcl`) in a support folder on AutoCAD's support path.
2. Add folder to Options → Files → Support File Search Path, or use `(setenv "ACAD" ...)`.
3. Load via APPLOAD / `acaddoc.lsp` / Startup Suite.
4. Test on a **clean profile** — developer machines often have paths that users don't.

## Diagnose — `(alp:diag)`

Load `scripts/diagnose.lsp` in the target AutoCAD, run `(alp:diag)`. It reports:
- AutoCAD version (`ACADVER`, `ACADMAJVER`), product (`PROGRAM`), platform
- `LISPSYS` setting and available editor
- Whether `vl-load-com` / ActiveX functions exist
- Support path presence for the plugin folder
- Common failure signatures mapped to fixes

### Symptom → fix map

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| "no function definition: VLAX-GET-ACAD-OBJECT" | `vl-load-com` not called | call `(vl-load-com)` first |
| "no function definition: COMMAND-S" | Target < 2012 | use `command` |
| Command runs but no dialog (2020+) | INSERT behavior | `initcommandversion 2` or `classicinsert` |
| `osnap` returns nil | 2016+ `qui` passed | remove `qui` |
| Chinese filename fails | pre-2021 MBCS vs 2021 Unicode | branch on version / encoding arg |
| Plugin loads on AutoCAD but not LT | unsupported VLA*/3D | check `(getvar "PROGRAM")`, guard code |
| `vlide` not found on 2021+ | VLIDE retired | set `LISPSYS=0` or use VS Code extension |
| UNDO doesn't roll back fully | no undo group | wrap with `undo be`/`undo e` |
| `*error*` loses local vars | `command` in handler | use `command-s` (2012+) or `*push-error-using-stack*` |
| "bad argument type" on string | Unicode width change (2021) | review `substr`/`strlen` indexing |
