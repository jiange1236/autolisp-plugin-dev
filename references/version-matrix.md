# AutoLISP Version Matrix (2009 - 2026)

Source of truth: Autodesk "What's New or Changed with AutoLISP" (GUID-037BF4D4-755E-4A5C-8136-80E85CCEDF3E) and AutoCAD compatibility docs. Loaded on demand by SKILL.md.

## How to read this

Function changes are rare. Between 2014 and 2026 there were only **four** releases with function-level changes: 2014, 2016, 2021, 2025. The rest are platform/behavior changes that still break plugins. Both kinds are listed below.

Legend: **NEW** = function added · **CHANGED** = behavior/signature changed · **OBSOLETE** = still works, discouraged · **PLATFORM** = no function change, but environment behavior changed.

**Reading the version from code**: `(getvar "ACADVER")` is a decimal string, and it **may carry a vendor suffix** — measured on a compatible CAD kernel as `"23.1s (LMS Tech)"`. Always use `(atof (getvar "ACADVER"))`; never `(= ... "23.1s")`. On compatible/non-Autodesk kernels prefer capability detection (`atoms-family`) over version branching, because the version string imitates AutoCAD while feature coverage may differ.

---

## 2026 — no function changes

Nothing new or changed.

## 2025 — NEW

- `acet-load-expresstools` — initializes Express Tools functions. **Windows only.**

## 2024 — PLATFORM (major for LT)

- **No new or changed functions.**
- **AutoCAD LT for Windows now supports AutoLISP and DCL**, with significant limits:
  - Most `VL*`, `VLA*`, `VLAX*`, `VLR*` supported, but no third-party automation libraries.
  - NOT supported: `vlax-create-object`, `vlax-get-object`, `vlax-get-or-create-object`, `vlax-import-type-library`, `vla-GetInterfaceObject`, and VLA* functions creating/modifying 3D solids, surfaces, helix, material, multiline objects.
  - `entmake`/`entmakex`/`entmod` limited to objects LT supports.
  - AutoLISP functions exposed by custom ObjectARX/.NET programs unavailable.
  - ActiveX: `PreferencesProfiles` object exists but methods/properties removed.
  - No 3D mesh/surface/solid creation; limited 3D modification.
  - No Visual LISP IDE / VLIDE / VLISP commands; no VS Code debugging in LT.
  - MNL files not auto-loaded with same-named CUIx (load explicitly via `load`).
  - Compiled LSP supported, but compilation only possible in full AutoCAD.
- **Detect LT**: `(getvar "PROGRAM")` returns `"acadlt"`. Guard LT-only-unsafe code with this.

```lisp
(if (/= (strcase (getvar "PROGRAM") T) "acadlt")
  (progn (vl-load-com) (princ "\nFull AutoCAD feature path here."))
  (prompt "\nThis feature requires AutoCAD (not LT)."))
```

## 2023 — PLATFORM

- No new or changed functions.
- AutoLISP available on **AutoCAD web**, subscribers only.

## 2022 — no changes

## 2021 — NEW + CHANGED + OBSOLETE (biggest release)

**NEW**
- **AutoCAD AutoLISP Extension for VS Code** — edit/debug LISP on Windows and macOS. Requires `LISPSYS` = 1 or 2. `LISPSYS` = 0 uses legacy engine + Visual LISP IDE. **See the LISPSYS table below — the values differ in compiled-file encoding.**
- **DCL support on macOS** — DCL dialogs can display on Mac; all tiles supported, but not all tile attributes.

**CHANGED — 31 functions updated for Unicode strings/codes**
`ascii`, `chr`, `load`, `open` (**new optional encoding argument**; omitted = legacy MBCS), `read-char`, `read-line`, `strlen`, `substr`, `vl-directory-files`, `vl-file-copy`, `vl-file-delete`, `vl-file-directory-p`, `vl-file-rename`, `vl-file-size`, `vl-file-systime`, `vl-filename-mktemp`, `vl-list->string`, `vl-mkdir`, `vl-string->list`, `vl-string-elt`, `vl-string-mismatch`, `vl-string-position`, `vl-string-search`, `vl-string-subst`, `vl-string-translate`, `vl-vbaload`, `vlisp-compile`, `write-char`, `write-line`.

**OBSOLETE**
- **Visual LISP IDE (Windows)** — retired, to be removed in a future release. Use VS Code extension. `LISPSYS` must be 0 to use VLIDE.

**Impact for Chinese users**: pre-2021 uses MBCS/ANSI codepage; from 2021 strings are Unicode. A routine handling Chinese filenames/paths must branch on version or explicitly pass encoding to `open` on 2021+.

### LISPSYS — official values (AutoCAD 2021+, system variable GUID-1853092D)

`LISPSYS` controls the default AutoLISP environment and the editor launched by `VLISP`. Default = 1. Changing it requires an AutoCAD restart.

| Value | Editor | Unicode support | Compiled LSP encoding |
| --- | --- | --- | --- |
| `0` | Visual LISP IDE (Windows only) | **Partial** — no full Unicode | **ASCII/MBCS** (reproduces 2020-and-earlier behavior) |
| `1` | VS Code (AutoLISP Extension) | Full Unicode | **Unicode** |
| `2` | VS Code (AutoLISP Extension) | Full Unicode | **ASCII/MBCS** |

**Critical compatibility rule (official)**: a file compiled with `LISPSYS=1` (Unicode format) **cannot be loaded in AutoCAD 2020 or earlier**. Before compiling a file that must also load in older releases, set `LISPSYS` to `0` or `2` — this limits Unicode support but keeps backward compatibility.

**Runtime Unicode check**: `(getvar "LISPSYS")` = 1 means the full-Unicode engine is active. The official compatibility doc phrases this as "0 and 2 = MBCS (legacy environment), 1 = Unicode" when talking about compiled format. Use the value, not the AutoCAD version, when the real question is character encoding.

## 2020 — PLATFORM

- No new or changed functions.
- **INSERT command now shows the block palette**; `CLASSICINSERT` shows the legacy dialog. Fix LISP that relied on the old insert dialog:

```lisp
; old (breaks on 2020+): (initdia) (command "insert")
; fix option A: force command version 2
(initcommandversion 2) (initdia) (command "insert")
; fix option B: use classicinsert directly
(command "classicinsert")
```

## 2019 — PLATFORM

- No new or changed functions.
- `LOCALE` system variable now returns a 2+ letter ISO code (e.g. `EN`) instead of 3-letter language/sublanguage code (e.g. `ENU`).

## 2018 — no changes

## 2017 — PLATFORM

- No new or changed functions.
- `CDATE`, `DATE` and related date/time system variables no longer store values to the nearest millisecond/hundredth — minimum unit is now the **second**. Use `MILLISECS` (milliseconds since workstation start) if sub-second intervals matter.
- Also affected: `TDCREATE`, `TDINDWG`, `TDUCREATE`, `TDUPDATE`, `TDUSRTIMER`, **`TDUUPDATE`**.
- **EPDFSHX → PDFSHX**: the `EPDFSHX` sysvar introduced in 2016 Update 1 was renamed to `PDFSHX`. `getvar "EPDFSHX"` now returns nil; `setvar`/`command` on it errors. Update any such statements.

**Official millisecond-restoration snippet** (from the compatibility doc):
```lisp
(defun CDate (/ ms)
  (if (<= (atof (getvar "ACADVER")) 22.0)
    (rtos (getvar "CDATE") 2 8)
    (progn
      (setq ms (itoa (getvar "MILLISECS")))
      (strcat (rtos (getvar "CDATE") 2 6) (substr ms (- (strlen ms) 2))))))
```

## 2016 — CHANGED + OBSOLETE

**CHANGED**
- `osnap` — **no longer accepts the `qui` mode**. Passing `qui` returns `nil` even if other modes are specified. (Common misconception: `qui` was ADDED in 2016 — false; it was REMOVED.) *Empirically reproduced on a 2020-class kernel: `(osnap pt "nea")` returns the point, `(osnap pt "nea,qui")` returns `nil`.*

**OBSOLETE**
- `getcfg` / `setcfg` — still available for compatibility, may be removed in future. Replace with `vl-registry-read` / `vl-registry-write`.

**PLATFORM**
- **Digital signatures for AutoLISP files** became available. A signed VLX file **cannot be loaded in AutoCAD 2015 or earlier**.
- From 2014 onward, when `SECURELOAD` = 1 or 2, custom code must work in safe mode: only files from `TRUSTEDPATHS` may load.

## 2015 — no changes

## 2014 — NEW + CHANGED

**NEW**
- `findtrustedfile` — searches AutoCAD trusted file paths for a file.
- `showHTMLModalWindow` — modal window with HTML document; used with the new JavaScript API.

**CHANGED**
- `findfile` — now also searches the new trusted application paths.

## 2013 — NEW + OBSOLETE

**NEW**
- `vlax-machine-product-key` — returns AutoCAD Windows registry path under HKLM.

**OBSOLETE**
- `vlax-product-key` — returns AutoCAD registry path. Prefer the new function.

## 2012 — NEW (error handling)

- `command-s` — executes a command and its input as a **subroutine**. Faster than `command` and usable inside `*error*` handlers. Constraints: one complete command per call, all tokens pre-evaluated, **no PAUSE**, non-interactive.
- `*pop-error-mode*` — ends a prior `*push-error-using-command*` / `*push-error-using-stack*`.
- `*push-error-using-command*` — marks that a custom `*error*` handler uses `command`.
- `*push-error-using-stack*` — marks that a custom `*error*` handler uses variables from the AutoLISP stack.

## 2011 — NEW

- `dumpallproperties`, `getpropertyvalue`, `ispropertyreadonly`, `setpropertyvalue` — entity property access.

## 2010 — CHANGED

- `help` — updated to support HTML documentation.

## 2009 — NEW

- `initcommandversion` — forces the next command to run with a specified version.
