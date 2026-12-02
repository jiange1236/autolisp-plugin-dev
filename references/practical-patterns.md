# Practical Code Patterns & Decision Heuristics

Battle-tested patterns distilled from CAD books (铁道版《AUTOLISP@DCL基础篇》《AutoLISP 实用编程四例》《AutoCAD Visual LISP 教程》), cross-checked in cad-dev-framework. Loaded on demand by SKILL.md when writing actual code.

## Design heuristics (choose before coding)

1. **Change entity attributes** → `entget` → `subst` the group code → `entmod` → (complex entities) `entupd`.
2. **Build a dialog** → preview layout with `VIEWDCL.LSP` first, then write LISP control, then `(load)` integration test; isolate each error domain.
3. **Dialog active** → no command-line input / no display changes outside the dialog (`CMDACTIVE > 7`); all graphics work after `done_dialog`. See dcl-activex.md.
4. **DCL value in/out** → `set_tile`/`get_tile` strings only: integer `itoa`, real `rtos`, reverse `atoi`/`atof`.
5. **Path strings** → escape backslashes `(load "D:\\lisp\\cth")`; `load_dialog` search order: working dir → drawing dir → support path → program dir.
6. **Use `command`** → `(setvar "cmdecho" 0)` before, restore after, end with `(princ)`.
7. **Write DCL** → lowercase objects/attributes, `;` after assignments, unique `key`, at least one OK/Cancel, list items separated by `\n`.
8. **Choose drawing route** → simple interactive: `command`; batch/stable: `entmake` or VLA; readability: VLA (`vl-load-com` first).
9. **Iterate selection set** → `ssget` with filter list; `repeat` + `ssname` + `sslength`.
10. **Distribute** → ship both LSP source + VLX package; resident tools in `acad.lsp`/`acaddoc.lsp`, occasional commands via APPLOAD; declare minimum version + dependencies.

## Pattern A — Iterate selection set, batch modify (e.g. text height)

```lisp
(defun c:cth (/ ss i en ed)
  (setq ss (ssget '((0 . "TEXT"))))          ; filter avoids accidental selection
  (setq i 0)
  (repeat (sslength ss)
    (setq en (ssname ss i)
          ed (entget en))
    (setq ed (subst (cons 40 5.0) (assoc 40 ed) ed))  ; group code 40 = height
    (entmod ed)
    (setq i (1+ i)))
  (princ))
```

General form: swap `(0 . "TEXT")` / group code `40` / value `5.0` for the target. Common group codes: `0`=type, `8`=layer, `40`=text height, `10`/`11`=start/end point, `5`=handle.

> For polylines/blocks, follow `entmod` with `(entupd en)` or a `regen` so the display refreshes.

## Pattern B — Interactive point picking + polar parametric drawing

```lisp
(setq p1 (getpoint "\nStart point: ")
      p2 (getpoint p1 "\nEnd point: ")
      ang (angle p1 p2)
      len (distance p1 p2)
      p3 (polar p1 ang (/ len 2)))            ; midpoint
(command "._line" p1 p2 "")
```

`angle`/`getangle` are **always radians internally** (display format does not change this); `getangle` is relative to current UCS X axis, `getorient` is absolute.

## Pattern C — `entmake` direct entity creation

```lisp
(entmake (list '(0 . "LINE") (cons 10 p1) (cons 11 p2) (cons 8 "G_AXIS_COLU")))
```

Fast and stable (no command echo, no version-dependent prompt sequence), but you must write the group-code list yourself. Good for batch generation (e.g. the AXGRID axis lines on dedicated layers).

## Pattern D — VLA object operations

```lisp
(vl-load-com)
(setq doc (vla-get-ActiveDocument (vlax-get-acad-object))
      ms  (vla-get-ModelSpace doc))
(vla-addCircle ms (vlax-3d-point p) 5.0)
(vla-put-Layer (vla-addLine ms (vlax-3d-point p1) (vlax-3d-point p2)) "G_AXIS_COLU")
```

Object-oriented, most readable, strongest feature set. After modifying a VLA object call `(vla-update obj)`. Remember: `vl-load-com` first; AutoCAD LT 2024+ lacks many VLA*/3D functions (check `(getvar "PROGRAM")`).

## Pattern E — DCL standard skeleton (dia5a pattern)

```lisp
(defun c:mycmd ()                 ; main command
  (setvar "cmdecho" 0)
  (dcl_mycmd)                     ; dialog control
  (princ))

(defun dcl_mycmd (/ dcl_id result)
  (setq dcl_id (load_dialog "mydlg"))
  (if (< dcl_id 0) (exit))
  (new_dialog "mydlg" dcl_id)
  (set_tile "edit_p" (rtos (getvar "plinewid")))   ; getvar -> rtos -> set_tile
  (set_tile "edit_s" (itoa (getvar "savetime")))   ; getvar -> itoa -> set_tile
  (action_tile "accept" "(ok_mycmd)(done_dialog 1)")  ; ONE string
  (action_tile "cancel" "(done_dialog 0)")
  (setq result (start_dialog))
  (unload_dialog dcl_id)
  (princ))

(defun ok_mycmd ()                ; data write-back (AFTER dialog closes)
  (setvar "plinewid" (atof (get_tile "edit_p")))
  (setvar "savetime" (atoi (get_tile "edit_s"))))
```

Note the strict split: `dcl_mycmd` only handles tiles; `ok_mycmd` does the actual `setvar` work. Keep all graphics work out of the dialog-active phase.

### Companion DCL file

```
mydlg : dialog {
  label = "Settings";
  : edit_box { key = "edit_p"; label = "Pline width:"; }
  : edit_box { key = "edit_s"; label = "Save time:"; }
  ok_cancel;
}
```

## Related pitfalls

- `entmod` without `entupd` → display may not refresh (complex entities).
- `rtos` without explicit mode/precision → round-off in annotation programs; use `(rtos area 2 2)`.
- `getpoint`/`polar` work in **current UCS**; use `trans` to convert.
- Entity names (ename) change between sessions; use handle `(handent "5...")` for persistent references.
- `ssget` without a filter → accidental selection of wrong object types; always filter.
- `vlax-curve-*` helpers (`getArea`, `getDistAtParam`, `getClosestPointTo`, `getPointAtParam`) are the go-to for measurement/annotation; official name is `getClosestPointTo` (some CHM TOCs mislabel it `isClosePointTo` — trust the body text).
