# AutoLISP Function Reference (Curated)

Taxonomy follows autolisp.cn (明经通道《AutoLISP 函数参考》) and Autodesk 2024 Functions Reference feature list. This is a **high-signal working index**, not a full dictionary — for exact signatures use the official docs (links below).

Official: https://help.autodesk.com/view/ACD/2024/CHS/?guid=GUID-4CEE5072-8817-4920-8A2D-7060F5E16547

## 1. Core / List handling
`car` `cdr` `cadr` `caddr` `cons` `list` `append` `reverse` `length` `nth` `last` `assoc` `subst` `apply` `mapcar` `foreach` `vl-remove` `vl-remove-if` `vl-remove-if-not` `vl-sort` `vl-position` `vl-consp` `vl-list-length`

## 2. Arithmetic / Equality / Conditionals
`+` `-` `*` `/` `1+` `1-` `abs` `fix` `float` `rem` `expt` `sqrt` `sin` `cos` `atan` `min` `max` `gcd` `=` `/=` `<` `>` `<=` `>=` `eq` `equal` `if` `cond` `and` `or` `not` `null` `while` `repeat` `progn`

## 3. String handling
`strcat` `strlen` `substr` `strcase` `vl-string-search` `vl-string-subst` `vl-string-translate` `vl-string-trim` `vl-string-left-trim` `vl-string-right-trim` `vl-string-position` `vl-string-elt` `vl-string->list` `vl-list->string` `vl-string-mismatch` `ascii` `chr` `wcmatch`

> 2021 Unicode caveat: `strlen`/`substr`/`ascii`/`chr` and vl-string* changed to Unicode. See compat-patterns.md §5.

**String escape rules (official, "About Strings and String Handling")**: inside a quoted string, `\` introduces an escape code. Official example of a valid string: `"\nEnter first point:"`.
- Command-line newline in a prompt → **single backslash** `\n`: `(prompt "\nReady: ")`. Writing `"\\nReady: "` (double backslash) prints the literal characters `\n` instead of a newline — a common bug in copied snippets.
- **MTEXT paragraph break is different**: the MTEXT content format code is `\P` (capital P); because AutoLISP treats `\` as an escape, the string literal must be `"\\P"` (e.g. `(strcat "X=" x "\\PY=" y)`). So `\n` is for the command line, `\\P` is for MTEXT content — do not mix them up.
- To embed a literal double quote: `\"`. A literal backslash: `\\`.

## 4. Symbol / Function / Error handling
`defun` `lambda` `setq` `set` `eval` `quote` `function` ` Atoms-family` `vl-symbol-name` `vl-symbol-value` `vl-boundp` `*error*` `vl-catch-all-apply` `vl-catch-all-error-p` `vl-catch-all-error-message` `exit` `quit` `princ` `prin1` `print` `prompt` `alert`

## 5. Data conversion
`rtos` `atof` `atoi` `itoa` `angtos` `angtof` `distof` `cvunit` `trans` (official Conversion Functions Reference). ActiveX-specific conversions live in the ActiveX Data Conversion group: `vlax-variant-value`, `vlax-variant-change-type`, `vlax-safearray->list`, `vlax-make-safearray`, `vlax-safearray-fill`, `vlax-make-variant`. **There is no `vlax-list->safearray`** — populate a safearray with `vlax-safearray-fill`.

## 6. User input
`getpoint` `getcorner` `getdist` `getangle` `getorient` `getstring` `getint` `getreal` `getkword` `initget` control bits (1=null, 2=nozero, 4=noneg, 8=nocode, 16=nonull). `PAUSE` only valid with `command`, not `command-s`. (`getXXX` is a naming pattern, not a function name.)

## 7. AutoCAD commands & system variables
`command` `command-s` (2012+) `initcommandversion` (2009+) `getvar` `setvar` `getenv` `setenv` `vl-registry-read` `vl-registry-write` `vlax-machine-product-key` (2013+)

## 8. Entity / object manipulation
`entlast` `entnext` `entget` `entmod` `entmake` `entmakex` `entdel` `entupd` `handent` `ssget` `sslength` `ssname` `ssadd` `ssdel` `ssmemb` `ssnamex` `ssgetfirst` `sssetfirst` `getpropertyvalue` `setpropertyvalue` `dumpallproperties` `ispropertyreadonly` (2011+)

Note: `ssselect` is **not** an AutoLISP function. Selection-set functions are only `ssadd`/`ssdel`/`ssget`/`ssgetfirst`/`sslength`/`ssmemb`/`ssname`/`ssnamex`/`sssetfirst` (official Selection Set Manipulation Functions Reference).

**`osnap` reads the DISPLAY list, not the database.** An entity created a moment ago with `entmake`/`entmakex` is in the database but not yet drawn, so `osnap` will not find it and silently returns `nil`. Call `(entupd ename)` (or force a redraw) before snapping to it. This also means `osnap` behaviour depends on zoom/visibility — never build a program that requires it on off-screen geometry; use `vlax-curve-getClosestPointTo` for geometric projection instead.

## 9. Selection sets
`ssget` with filters: `"_CP"` `"_WP"` `"_F"` `"_L"` `"_P"` `"_W"` `"_C"`, filter lists `((0 . "LINE") (8 . "G_AXIS_COLU"))`, `"X"` for whole database. Typical pattern: iterate with `ssname` + `sslength`, use `vlax-ename->vla-object` for ActiveX.

## 10. Symbol tables / dictionaries / xdata
`tblnext` `tblsearch` `tblobjname` `dictadd` `dictsearch` `dictnext` `dictremove` `dictrename` `xdsize` `xdroom` `regapp` `getfiled`

Note: extended-data functions are only `regapp` / `xdroom` / `xdsize` (official Extended Data Functions Reference). There is no `xdtype` / `xdtpye` function — xdata types are expressed as DXF group codes 1000–1071.

## 11. File I/O
`open` `close` `read-line` `write-line` `read-char` `write-char` `vl-file-copy` `vl-file-delete` `vl-file-rename` `vl-file-size` `vl-file-systime` `vl-file-directory-p` `vl-directory-files` `vl-mkdir` `vl-filename-base` `vl-filename-directory` `vl-filename-extension` `vl-filename-mktemp` `findfile` `findtrustedfile` (2014+) `getfiled` (file-picker dialog)

> 2021: `open` gained optional encoding argument; many file functions became Unicode-aware. See compat-patterns.md §5.

## 12. DCL dialogs
`load_dialog` `new_dialog` `start_dialog` `done_dialog` `unload_dialog` `action_tile` `set_tile` `get_tile` `mode_tile` `list_tiles` `add_list` `start_list` `end_list` `client_data_tile` `dimx_tile` `dimy_tile` `fill_image` `slide_image` `vector_image` `term_dialog`

## 13. ActiveX / COM (Windows; `vl-load-com` required)
`vl-load-com` `vlax-get-acad-object` `vlax-get-property` `vlax-put-property` `vlax-invoke` `vlax-invoke-method` `vlax-get-property` `vlax-ename->vla-object` `vlax-vla-object->ename` `vlax-object->variant` `vlax-make-safearray` `vlax-safearray-fill` `vlax-make-variant` `vlax-curve-*` (curve measurement), `vla-*` methods/properties.

> LT 2024 limits: no third-party automation libraries; `vlax-create-object`/`vlax-get-object`/`vlax-import-type-library` unsupported; many VLA* 3D functions absent. Detection: `(getvar "PROGRAM")`.

## 14. Reactors
`vlr-object-reactor` `vlr-command-reactor` `vlr-dwg-reactor` `vlr-dxf-reactor` `vlr-editor-reactor` `vlr-linker-reactor` `vlr-miscellaneous-reactor` `vlr-sysvar-reactor` `vlr-toolbar-reactor` `vlr-undo-reactor` `vlr-xref-reactor` `vlr-add` `vlr-remove` `vlr-remove-all` `vlr-data` `vlr-data-set` `vlr-owner-add` `vlr-owner-remove` `vlr-reactors`

## 15. Development / VLISP
`vlide` (≤2020 / LISPSYS=0) `vlisp-compile` `verify` `browse` `dumpallproperties` `close` `load` `autoload`

## 16. External defined commands (from autolisp.cn 附录)
`3dsin` `3dsout` `align` `cal` `fog` `light` `lsedit` `lslib` `lsnew` `matlib` `mirror3d` `render` `renderupdate` `replay` `rmat` `rotate3d` `rpref` `saveimg` `scene` `setuv` `showmat` `solprof` `stats` (ARX-defined, require respective modules loaded)

## 17. Entity group codes (high-frequency quick reference)

An entity returned by `entget` is an association list of `(code . value)` dotted pairs. `subst` replaces a pair, `entmod` writes it back.

| Code | Meaning | Typical use |
| --- | --- | --- |
| `0` | Entity type | `"LINE"` `"TEXT"` `"LWPOLYLINE"` `"INSERT"` |
| `2` | Block name / style name | block insert, text style |
| `5` | Handle | persistent reference via `(handent "...")` |
| `8` | Layer | `(cons 8 "G_AXIS_COLU")` |
| `10` | Primary point | line start, text insertion, circle center |
| `11` | Secondary point | line end, text alignment point |
| `40` | Height / radius / width | text height, circle radius |
| `50` | Rotation angle | text rotation (radians) |
| `62` | Color index | 1=red, 2=yellow, 3=green, 4=cyan, 5=blue, 6=magenta, 7=white/black; **0=ByBlock, 256=ByLayer**, negative = layer off |
| `70` | Flags | polyline closed bit (1), etc. |

**Handle vs ename**: entity names (ename) are session-local and change between sessions; use the handle (group code `5`) with `(handent "handle")` for persistent references.

**Display refresh**: after `entmod`, call `(entupd en)` for complex entities (polylines, blocks) so the screen updates. For VLA objects use `(vla-update obj)`.

## 18. Drawing route decision (command vs entmake vs VLA)

| Route | Best for | Trade-off |
| --- | --- | --- |
| `command` / `command-s` | simple interactive operations, one-off drawing | intuitive, but slower, echo/version-dependent; use `command-s` (2012+) in `*error*` |
| `entmake` / `entmod` | batch generation, stable across versions | fast, no command echo, but must write group codes manually |
| VLA (`vl-load-com`) | readable object-oriented code, max features | best readability/features; LT 2024+ has limits; requires COM |

Pick by scenario: simple interactive → `command`; batch/stable → `entmake`; readability/features → VLA.

### Return values — the `entmake` trap (verified officially)

| Function | Returns | Consequence |
| --- | --- | --- |
| `entmake` | **the entity's DXF definition list** (`Type: List`), not an ename | `(entget (entmake ...))` crashes with `bad argument type: lentityp` |
| `entmakex` | **the entity name** (`Type: Ename`) | but the object is **ownerless** — not written to DWG/DXF and can be missed by `ssget` until owned |
| `entlast` | last non-deleted main entity's ename | the safe way to name what `entmake` just created |

Correct idiom:

```lisp
(setq before (entlast))
(if (entmake elist)
  (setq en (entlast))          ; en is now the created entity, a normal DB citizen
  (setq en nil))               ; entmake returned nil => entity rejected
(if (equal en before) (setq en nil))   ; guards against a silent no-op
```

Use `entmakex` only when you genuinely want an unowned object (e.g. building an
object to be added to a dictionary later), and remember to assign an owner.
