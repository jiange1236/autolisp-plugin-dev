# Cross-Version Compatibility Patterns

Copy-ready patterns for writing AutoLISP that runs across AutoCAD 2014-2026. Loaded on demand by SKILL.md when writing cross-version code.

## Golden rule

Write to the **oldest** target version. Use feature detection for newer capabilities. Never test `ver` by string guessing when a capability check works.

```lisp
;; IMPORTANT: (getvar "ACADVER") returns a DECIMAL STRING, e.g.
;;   "19.1s"=2014, "23.1s"=2020, "24.3s"=2024, "25.0s"=2025.
;; The string MAY carry a vendor suffix in parentheses -- real-world example
;; measured on a compatible CAD kernel: "23.1s (LMS Tech)".
;; So: NEVER compare with (= (getvar "ACADVER") "23.1s") -- it fails on clones.
;; Always atof it (atof stops at the trailing 's' or the space).
;; Do NOT wcmatch "R24*" etc -- that is the DWG format code (DXF $ACADVER),
;; not the system variable.
(defun alp:acad-ver () (atof (getvar "ACADVER")))

;; Version thresholds for >= comparisons:
;; 18.2=2012  19.0=2013  19.1=2014  20.0=2015  20.1=2016
;; 21.0=2017  22.0=2018  23.0=2019  23.1=2020  24.0=2021
;; 24.1=2022  24.2=2023  24.3=2024  25.0=2025  26.0=2026
```

Capability detection (`atoms-family`) is still preferred over version numbers whenever a function's existence is the real question.

> **Portability: never call `command` indirectly.** `(apply 'command args)` and
> `(vl-catch-all-apply 'command args)` are rejected by some CAD kernels with
> `bad function: COMMAND` — measured on a compatible kernel that reports
> `23.1s (LMS Tech)`. Build the form and `eval` it instead
> (`(eval (cons 'command args))`), or call `(command ...)` directly. The same
> applies to `-PURGE`, `ZOOM`, and any other cleanup you might be tempted to
> wrap in a catch-all: put those on the user's manual steps list instead of in
> a routine that must not fail.

---

## 1. command vs command-s (the single most important decision)

Baseline test showed agents routinely get the version and semantics wrong. **Facts:**
- `command-s` introduced **2012** (not 2013).
- Subroutine execution: all tokens evaluated up front, one complete command per call, **PAUSE not allowed**, non-interactive, faster.
- Safe inside `*error*` handlers; `command` is not (without extra setup).

```lisp
;; WRONG for 2014+ targets: (command-s "._line" "0,0" PAUSE "")
;; WRONG: splitting one command across two calls
;;   (command-s "._line") (command-s "2,2" "12.25,9" "")

;; CORRECT: complete command, all tokens supplied
(command-s "._circle" "5,4" "_d" 2.75)

;; Use command-s in an error handler (2012+)
(defun my_err (s)
  (prompt "\nERROR: mycmd failed or was cancelled")
  (setvar "clayer" old_clayer)
  (command-s "._undo" "_e")
  (setq *error* old_err))
```

If you must use `command` inside `*error*` (2012+), call `*push-error-using-command*` when overriding `*error*`, and `*pop-error-mode*` when restoring. Local symbols on the stack are out of scope in the handler unless you also use `*push-error-using-stack*`.

For **pre-2012** or interactive routines needing PAUSE, keep `command` and restore state in the handler with `setvar` only.

---

## 2. INSERT on 2020+

2020 changed INSERT from the old dialog to the block palette. Baseline agents half-remembered this.

```lisp
;; pre-2020 works: (initdia) (command "insert")
;; 2020+ fix A - force legacy command version:
(initcommandversion 2) (initdia) (command "insert")
;; 2020+ fix B - explicit classic command:
(command "classicinsert")
```

Capability-friendly approach: detect 2020+ with `(>= (atof (getvar "ACADVER")) 23.1)` and branch (2020 = `23.1s`), or just use `classicinsert` if available with `vl-catch-all-apply`. Do NOT use `R24` — that is a DWG format code, not the `ACADVER` system variable value.

---

## 3. osnap `qui` mode (2016) — semantics frequently inverted

**2016 removed support for `qui`.** Passing `qui` returns `nil` even with other modes. Do NOT "add qui for silence on 2016+" — that is backwards. *Verified on a 2020-class kernel: `"nea"` returns the point, `"nea,qui"` returns `nil`.*

**`osnap` also reads the display list, not the database.** A freshly `entmake`'d entity is not drawn yet, so `osnap` silently returns `nil` until you call `(entupd ename)`. Never rely on `osnap` for off-screen geometry — use `vlax-curve-getClosestPointTo`.

```lisp
;; old (pre-2016) silent snap: (osnap pt "nea,qui")
;; 2016+: drop qui entirely
(osnap pt "nea")
```

---

## 4. getcfg / setcfg → registry (2016 obsolete)

Baseline agents answered `getenv`/`setenv` — wrong. The official replacement is the registry functions.

```lisp
;; obsolete: (getcfg "AppData/...") (setcfg "AppData/..." val)
;; replacement, available in all versions:
(vl-registry-read "HKEY_CURRENT_USER\\Software\\MyApp" "MyKey")
(vl-registry-write "HKEY_CURRENT_USER\\Software\\MyApp" "MyKey" val)
```

---

## 5. Unicode and Chinese paths (2021 boundary)

2021 changed 31 functions to Unicode; `open` gained an optional encoding argument. Omitted argument = legacy MBCS behavior.

```lisp
;; 2021+: explicit UTF-8 encoding for Chinese filenames
(setq fp (open path "r" "UTF-8"))
;; pre-2021: no encoding arg; files are MBCS/ANSI codepage
;; Cross-version: branch on capability, or normalize paths to ASCII where possible
```

For string functions (`strlen`, `substr`, `vl-string-*`, etc.), a Chinese string counts Unicode characters on 2021+ but MBCS bytes before. Do not assume fixed-width indexing across versions.

Capability check:

```lisp
;; Prefer the runtime engine state over the version number: LISPSYS=1 is the
;; full-Unicode engine (0/2 are MBCS/legacy). Official: AutoCAD 2021+ only.
(defun alp:unicode-p ()
  (and (>= (atof (getvar "ACADVER")) 24.0)  ; 2021+
       (= (getvar "LISPSYS") 1)))
```

---

## 6. AutoCAD LT detection (2024+)

**Only reliable check is `(getvar "PROGRAM")` → `"acadlt"`.** Baseline agents guessed nonexistent `ISLT`.

```lisp
(defun alp:is-lt () (= (strcase (getvar "PROGRAM") T) "acadlt"))
(if (alp:is-lt)
  (prompt "\nLT build: VLA*/3D features unavailable.")
  (progn (vl-load-com) (princ "\nFull AutoCAD feature path here.")))
```

Guard `vlax-create-object`, `vlax-import-type-library`, 3D VLA* calls, and VLIDE access when LT.

---

## 7. LISPSYS / editor choice (2021+)

- `LISPSYS` **0** = Visual LISP IDE + MBCS (partial Unicode); reproduces 2020-and-earlier behavior; Windows only.
- `LISPSYS` **1** = VS Code extension + **full Unicode** + compiled files use **Unicode** charset.
- `LISPSYS` **2** = VS Code extension + full Unicode runtime + compiled files use **ASCII/MBCS**.
- Changing `LISPSYS` requires restarting AutoCAD. VLIDE retired in 2021; don't assume `(vlide)` works on 2021+ (set `LISPSYS=0` first).
- **Backward compatibility**: a file compiled with `LISPSYS=1` cannot load in AutoCAD 2020 or earlier. Compile with 0/2 if older releases must load it.
- AutoCAD LT 2024+: no VLIDE and no VS Code debugging at all. AutoCAD LT for Mac: no AutoLISP at all.

---

## 8. Safe error handler template (multi-version)

```lisp
(defun c:mycmd (/ old_err old_clayer *undo-started*)
  (setq old_err *error*
        old_clayer (getvar "clayer"))
  (defun *error* (msg)
    (if (and msg (not (wcmatch (strcase msg) "*CANCEL*,*QUIT*")))
      (princ (strcat "\nError: " msg)))
    (if *undo-started* (command-s "._undo" "_e"))
    (setvar "clayer" old_clayer)
    (setq *error* old_err)
    (princ))
  (command-s "._undo" "_be")
  (setq *undo-started* T)
  ;; ... main work ...
  (command-s "._undo" "_e")
  (setq *undo-started* nil *error* old_err)
  (princ))
```

Note: if targeting pre-2012, replace `command-s` with `command` and add `*push-error-using-command*`.

---

## 9. vl-load-com guard

Any `vlax-`/`vla-`/`vlr-` call requires `(vl-load-com)` first. Just call it once at load time — it is harmless if already loaded:

```lisp
(vl-load-com)
```

There is no `members` function and no `*atoms*` variable in AutoLISP — do not use a guard like `(members 'vl-load-com *atoms*)`. Note also: `vl-load-com` is **not available on AutoCAD for Mac**, and Core Console has no ActiveX API at all (see headless-batch.md).
