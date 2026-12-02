# DCL Dialogs and ActiveX/COM with AutoLISP

Loaded on demand by SKILL.md. Covers the two "power features" most likely to break across versions.

## Part A — DCL (Dialog Control Language)

### Functions Restricted While a Dialog Is Active (CRITICAL)

**Official rule (Autodesk, "About Functions Restricted When a Dialog Box is Open"):** While a dialog is active — during the `start_dialog` call — you **cannot call any function that requires user input on the AutoCAD command line, or that affects the display outside the dialog box** (e.g. in the graphics window). This includes text-writing functions `print`, `princ`, `prin1`. If such a function is called between `start_dialog` and `done_dialog`, AutoCAD terminates **all** dialogs and shows `AutoCAD rejected function`.

- Check activity with `CMDACTIVE`: **if `CMDACTIVE > 7`, a dialog is active** (bit-coded: command/script/dialog activity).
- **`ssget` IS allowed** as long as you don't use options requiring user input (e.g. `(ssget "X" '((0 . "LINE")))`).
- If graphics-screen input is needed (pick a point, select an object), **hide the dialog with `done_dialog`**, let the user pick, then reopen the dialog.
- `term_dialog` terminates all current dialogs as if the user cancelled each.

Typical restricted functions (book-derived list of common offenders — **not a closed set; apply the official rule above**): `command` `entdel` `entmake` `entmod` `entsel` `entupd` `getangle` `getcorner` `getdist` `getint` `getkword` `getorient` `getpoint` `getreal` `getstring` `grclear` `grdraw` `grread` `grtext` `grvecs` `menucmd` `nentsel` `osnap` `prompt` `redraw` `ssget` (interactive options) `textpage` `textscr` `print` `princ` `prin1`.

**Rule**: collect all input through DCL tiles inside the dialog; do ALL graphics/database work AFTER `(done_dialog)` returns. This is why the skeleton below splits `dcl_xxx` (dialog control) from `ok_xxx` (data write-back).

Source: https://help.autodesk.com/view/ACD/2017/PTB/?guid=GUID-EA46DBF6-227F-409E-ABBB-DFC8CCE2C82F

### DCL syntax rules

- File extension `.dcl`; **ASCII** text; one file may define multiple `dialog`s
- Objects and attributes in **lowercase**; every attribute assignment ends with `;`
- Braces `{}` and quotes `""` must pair; at least one OK or Cancel button
- `key` is the ONLY bridge to AutoLISP — must be unique and is case-sensitive; tiles without `key` cannot be controlled
- Comments: `//` line or `/* ... */` block (NOT AutoLISP's `;`)
- List content: `list = "1:1\n1:10\n1:20";` (`\n` separates items)
- Preview layout with `VIEWDCL.LSP` before wiring LISP; syntax errors are written to `ACAD.DCE` in the working directory
- **NEVER modify official BASE.DCL / ACAD.DCL** — define your own combos (e.g. `ok_cancel`)

### Tile families

- Basic: `button` `edit_box` `list_box` `popup_list` `radio_button` `toggle` `slider` `image_button` `image` `text` `spacer` `icon_image`
- Clusters: `column` `boxed_column` `radio_column` `boxed_radio_row` `row` `boxed_row` `radio_row` `concatenation` `paragraph`
- BASE.DCL standards: `errtile` `ok_only` `ok_cancel` `ok_cancel_help` `ok_cancel_err` `spacer_0` `spacer_1`

### The six `$` variables auto-created by `action_tile`

| Variable | Meaning |
| --- | --- |
| `$key` | key of the tile that fired |
| `$value` | current value as string (toggle `"0"/"1"`, list/popup index string from `"0"`, edit_box text) |
| `$x` / `$y` | click coordinates (mainly for `image_button`) |
| `$data` | app data set via `client_data_tile` |
| `$reason` | why the action fired (watch edit_box/list_box/image_button/slider) |

`action_tile` action MUST be a **single string**; multiple calls are concatenated: `(action_tile "k" "(sub_a)(sub_b)(done_dialog 1)")`. Embed strings with escapes: `"(setq s \"ABC\")"`.

### Control function details

- `load_dialog` → positive `dcl_id`, **-1 on failure**; `unload_dialog` releases it
- `new_dialog "name" id [default_action] [pt]` — `pt` = `(-1 -1)` centers; if supplying pt without default action, pass `""`
- All `set_tile`/`mode_tile`/`action_tile` calls must be **between `new_dialog` and `start_dialog`**
- `start_dialog` returns the `done_dialog` code; `done_dialog` code must be **positive integer** (OK=`1`, Cancel=`0` by convention); it also returns current dialog position (save for next `new_dialog`)
- `term_dialog` closes ALL nested dialogs, returns -1
- **`mode_tile` modes are inverted from intuition**: `0`=enable, `1`=disable, `2`=focus, `3`=select edit text, `4`=image_button highlight; disabled tiles can still be read with `get_tile`
- `set_tile` / `get_tile` are **strings only** — integer `itoa`, real `rtos`, reverse `atoi`/`atof`; batch with `mapcar`
- `get_attr "key" "attr"` returns the value **saved in the DCL file** (initial value), while `get_tile` returns the **current runtime value** — they are not necessarily equal. Key and attribute names are case-sensitive.
- **`mode_tile` focus trap**: if you disable a tile that currently has focus, call `mode_tile` again to move focus to another tile — otherwise focus stays on a disabled tile and can cause errors.
- `start_list "key" [op] [index]` → `mapcar 'add_list data` → `end_list` (op: 1=change item, 2=append, 3=rebuild default)
- Image chain: `start_image` → `(fill_image 0 0 px py -2)` clear → `slide_image`/`vector_image` → `end_image`; size via `dimx_tile`/`dimy_tile`; colors: `-2`=screen bg, `-15`=dialog bg, `-16`=dialog fg, `-18`=dialog line

### Lifecycle (always this order)

```lisp
(defun c:mycmd (/ dcl_id)
  (setq dcl_id (load_dialog "mydlg.dcl"))
  (if (not (new_dialog "mydlg" dcl_id)) (exit))
  ;; initialize tiles
  (set_tile "edit1" "default")
  (action_tile "accept" "(do_ok) (done_dialog 1)")
  (action_tile "cancel" "(done_dialog 0)")
  (setq result (start_dialog))
  (unload_dialog dcl_id)
  (if (= result 1) (process)))
```

### Minimal DCL file

```
mydlg : dialog {
  label = "My Dialog";
  : edit_box { key = "edit1"; label = "Value:"; edit_width = 20; }
  : button { key = "accept"; label = "OK"; is_default = true; }
  : button { key = "cancel"; label = "Cancel"; is_cancel = true; }
}
```

### Tile categories (from official Functions Reference)

- Dialog open/close: `load_dialog` `new_dialog` `start_dialog` `done_dialog` `unload_dialog` `term_dialog`
- Tile/attribute: `set_tile` `get_tile` `mode_tile` `action_tile` `client_data_tile`
- List/popup: `start_list` `add_list` `end_list`
- Image tiles: `dimx_tile` `dimy_tile` `fill_image` `slide_image` `vector_image`
- Tiles reference: button, edit_box, list_box, popup_list, radio_button, toggle, slider, image, image_button, text, spacer, boxed_column/row, concatenated_column/row, etc.

### Common mistakes (verified pitfalls)

- Forgetting `(unload_dialog id)` — leaks dialog handles; always unload after `start_dialog` returns.
- Calling `set_tile` before `new_dialog` — no active dialog tile.
- `action_tile` callback that calls `done_dialog` without an argument — use `(done_dialog 1)` to know which button.
- Nested dialogs must be opened/closed in LIFO order.
- `set_tile` with a number → "bad argument type"; must be string.
- `get_attr` key/attribute case mismatch → silently returns `""`.
- DCL syntax error location → open `ACAD.DCE` in the working directory.
- Missing `start_dialog` → dialog失控, AutoCAD becomes unusable.
- `action_tile` with multiple string arguments (e.g. `"(a)" "(b)"`) → must be ONE concatenated string.
- Path backslashes: `(load_dialog "D:\\lisp\\mydlg")` — single `\` is an escape char.
- `load_dialog` searches according to the **AutoCAD library/support file search path** unless you give a full path (official wording); returns a positive `dcl_id` on success, a negative integer (typically -1) on failure. A more specific "working dir → drawing dir → support path → program dir" sequence is a common book-level description, not stated in the official function reference — treat it as heuristic. If no extension is given, `.dcl` is assumed.

### Version notes

- DCL on Mac: supported from **2021**; all tiles supported but not all tile attributes. Official platform tables show `slide_image` is **not** supported on Mac; `dimx_tile`/`dimy_tile`/`fill_image`/`vector_image`/`start_image`/`end_image` are.
- **AutoCAD LT for Mac does not support AutoLISP at all** (official) — do not target it.
- AutoCAD LT for Windows: DCL supported from **2024**, with limitations.
- DCL files must be in AutoCAD support path or referenced by full path.

## Part B — ActiveX/COM (`vl-load-com` required)

### Boilerplate

```lisp
(vl-load-com)
(defun c:mycmd (/ acad doc mspace obj)
  (setq acad   (vlax-get-acad-object)
        doc    (vla-get-ActiveDocument acad)
        mspace (vla-get-ModelSpace doc))
  (setq obj (vla-AddLine mspace
              (vlax-3d-point '(0 0 0)) (vlax-3d-point '(10 0 0))))
  (vla-put-Color obj 1)
  (princ))
```

### Key function families

- Object creation: `vlax-create-object` `vlax-get-object` `vlax-get-or-create-object` `vlax-get-acad-object`
- Conversion: `vlax-ename->vla-object` `vlax-vla-object->ename` `vlax-object->variant` `vlax-variant-value` `vlax-safearray->list` `vlax-3d-point` `vlax-make-variant` `vlax-make-safearray` `vlax-safearray-fill` (no `vlax-list->safearray` — use `vlax-safearray-fill`)
- Property: `vlax-get-property` `vlax-put-property` `vla-get-X` `vla-put-X`
- Method: `vlax-invoke-method` `vla-Action`
- Curve measurement: `vlax-curve-getArea` (area inside a closed curve), `vlax-curve-getDistAtPoint` (segment length from curve start to a given point), `vlax-curve-getPointAtDist`, `vlax-curve-getClosestPointTo` (nearest WCS point), `vlax-curve-getStartPoint`/`getEndPoint`, `vlax-curve-isClosed`, etc. **Official platform note: all `vlax-curve-*` functions are Windows only** (AutoCAD / AutoCAD LT Windows) — not available on Mac OS or Web.

### Error handling with ActiveX

```lisp
(defun safe-vla-get (obj prop / r)
  (setq r (vl-catch-all-apply 'vlax-get-property (list obj prop)))
  (if (vl-catch-all-error-p r) nil r))
```

### Version notes / limitations

- `vl-load-com` must be called before any `vlax-`/`vla-` function — otherwise "no function definition".
- `vlax-product-key` obsolete since **2013** → `vlax-machine-product-key`.
- AutoCAD LT (2024+): no third-party automation libraries; `vlax-create-object`, `vlax-get-object`, `vlax-get-or-create-object`, `vlax-import-type-library`, `vla-GetInterfaceObject` unsupported. `PreferencesProfiles` methods/properties removed. Guard using `(getvar "PROGRAM")`.
- 2D routines can usually run on both editions; 3D solid/surface creation cannot on LT.
