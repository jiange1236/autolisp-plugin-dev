---
name: autolisp-plugin-dev
description: Use when writing, debugging, porting, or packaging AutoLISP/Visual LISP plugins (.lsp/.fas/.vlx) for AutoCAD across versions 2014-2026, or when a LISP routine must run on multiple AutoCAD releases, fails after an upgrade, needs command-s vs command decisions, Unicode/DCL/ActiveX handling, or version-specific function availability checks.
---

# AutoLISP Plugin Development

## Overview

AutoLISP is stable across releases but **not identical**. The language core barely changed from 2014-2026, yet a handful of function additions, deprecations, and platform behavior changes will break a plugin that assumes the developer's own AutoCAD version. Core principle: **target the lowest AutoCAD version first, then gate newer functions behind runtime checks** — never write against your own version and hope it loads elsewhere.

Reference sources: autolisp.cn (明经通道《AutoLISP 函数参考》, function taxonomy) + Autodesk official AutoLISP Developer's Guide / Functions Reference / "What's New or Changed with AutoLISP" (2014-2026) + cad-dev-framework (领域方法论、代码模式、DCL 实战约束，基于 15 份书籍的交叉校审).

**Two core principles**: (1) Target the lowest version first; (2) **先让核心逻辑跑通，再套交互壳；一切修改都走数据表，一切分发都声明版本.** Never invent function/group-code/version behavior from memory — verify against references and official help.

## When to Use

- Writing a new AutoLISP routine, command (`defun c:XXX`), or plugin
- Porting a routine between AutoCAD versions, or making it multi-version compatible
- A LISP routine works on one version but fails/does nothing on another
- Deciding between `command` and `command-s`, or handling `*error*` reliably
- Unicode / Chinese path or string issues in file I/O and string functions
- DCL dialogs, ActiveX/COM (`vl-load-com`), reactors, or `entmake`/`entmod`
- Compiling, bundling (.fas/.vlx/.mnl), loading, or diagnosing a plugin

When NOT to use: VBA/.NET/ObjectARX development; pure AutoCAD operation questions with no LISP code.

## The Iron Rule: Version First

**Before writing any LISP code, establish the target version.** Ask if not stated. If the user says "compatible with 2014 and 2024", target 2014 and feature-detect for newer calls. Record the target in a comment at the top of the file.

```
Target version unknown? → ask the user (do not assume their own version)
Target = oldest version in scope → write to that baseline
Need a newer function? → wrap in runtime capability check (see compat-patterns.md)
```

## Quick Reference: Version Decision Table

| Feature / Function | Min version | Compatibility rule |
| --- | --- | --- |
| `command-s` | 2012 | Use in `*error*` handlers; cannot use PAUSE; one complete command per call |
| `initcommandversion` | 2009 | 2020+ INSERT dialog fix: `(initcommandversion 2)(command "insert")` or use `classicinsert` |
| `findtrustedfile`, `showHTMLModalWindow` | 2014 | `findfile` also searches trusted paths from 2014 |
| `vlax-machine-product-key` | 2013 | `vlax-product-key` obsolete — prefer the new one |
| property functions (`getpropertyvalue` etc.) | 2011 | Feature-detect if targeting older |
| `osnap` without `qui` | 2016 | `qui` mode now returns nil |
| `vl-registry-read/write` | all | Replacement for obsolete `getcfg`/`setcfg` (2016) |
| Unicode strings / `open` encoding arg | 2021 | 31 functions changed; Chinese paths need care pre-2021 |
| VS Code AutoLISP Extension, `LISPSYS` | 2021 | VLIDE retired. `LISPSYS` 0=VLIDE/MBCS, **1=VSCode/Unicode compile**, **2=VSCode/MBCS compile**. A file compiled with 1 cannot load in 2020 or earlier |
| AutoCAD LT AutoLISP/DCL | 2024 | Check `(getvar "PROGRAM")` = "acadlt"; many VLA* functions absent |
| `acet-load-expresstools` | 2025 | Windows only, Express Tools init |

Versions with **no function changes**: 2015, 2017, 2018, 2019, 2020, 2022, 2023, 2026. Platform behavior still changed in 2017/2019/2020 (see version-matrix.md).

## Five Mental Models (apply when designing)

1. **Separate UI/input from core logic** — first make pure LISP work, then add `getpoint`/`getstring` or DCL. Never mix.
2. **Entity = group-code assoc list** — modify via `entget → subst → entmod (→ entupd)`. First reaction to "change an attribute" is look up the group code (40=height, 8=layer, 10/11=endpoints, 0=type, 5=handle), not reach for a command.
3. **Command entry + sub-functions** — `defun c:XXX` is the entry; logic goes in ordinary `defun`s; locals declared after `/`. Three layers: command / dialog control / data routines.
4. **DCL is a passive shell** — DCL only describes UI; AutoLISP holds all control. While a dialog is active, **no function may require command-line input or affect the display outside the dialog** (official rule; `CMDACTIVE > 7` tells you a dialog is active). Do all graphics work after `done_dialog`. See dcl-activex.md.
5. **Version + deployment awareness from day one** — target version, load method, distribution all decided up front (the Iron Rule above).

## Pre-Write Checklist (check before generating any LISP/DCL code)

- Dialog timing: `load_dialog → new_dialog → (set_tile/mode_tile/action_tile) → start_dialog → done_dialog → unload_dialog`
- **Dialog-active restrictions** (official rule): no command-line input / no display changes outside the dialog — typical offenders `command`, `entmake`, `entmod`, `getpoint`, `entsel`, `osnap`, `grread`, even `princ`. `ssget` is OK without interactive options. Check `CMDACTIVE > 7`. Graphics work goes after `done_dialog`.
- DCL syntax: lowercase objects/attributes, `;` after every attribute assignment, unique `key`, at least one OK/Cancel
- `set_tile`/`get_tile` are **strings only** — `itoa`/`rtos` out, `atoi`/`atof` back
- Path backslashes escaped: `(load "D:\\lisp\\cth")`
- `(setvar "cmdecho" 0)` before `command`, restore after; end with `(princ)`
- `(vl-load-com)` before any `vlax-`/`vla-` call
- `ssget` always carries a filter list `'((0 . "TEXT"))`
- `entmod` → `entupd` for complex entities; VLA change → `vla-update`
- Declare minimum version + dependencies in the delivery note
- Run the `static-checks.md` rule set before delivery — especially `*error*` localized in `/` list, international `_./_` prefixes, sysvar snapshot/restore, and Undo group

## Workflow

1. **Classify the request** — new program / debug / modify / consult. Debug → run the pre-write checklist first.
2. **Fix target version** (oldest in scope). Add version/author/date header comment.
3. **Design core logic first** — pure LISP that works standalone; decide data flow (entity group codes / VLA properties). Only then add the UI shell.
4. **Choose function tier** — check the table above and `references/version-matrix.md`; pick a code pattern from `references/practical-patterns.md`.
5. **Write with defensive patterns** — `*error*` handler, `vl-load-com` guard, undo grouping (`undo be`/`undo e`), pre-write checklist.
6. **Wrap version-specific code** — use `references/compat-patterns.md`; gate with runtime checks.
7. **Debug** — `vlide` (≤2020) or VS Code extension (2021+); `VIEWDCL.LSP` for DCL layout, `ACAD.DCE` for DCL syntax errors; see `build-debug-deploy.md`.
8. **Static self-check** — run the 19 rules in `static-checks.md`; fix errors before proceeding.
9. **Compile & package** — FAS/VLX/MNL; see `build-debug-deploy.md` and `scripts/build.ps1`.
10. **Diagnose failures** — load `scripts/diagnose.lsp`, run `(alp:diag)`; map each issue to a fix.
11. **Deliver with notes** — load method, minimum version, dependencies, known pitfalls.

For batch/CI drawing edits with no GUI, follow `headless-batch.md` (survey → write → run → check) instead of the interactive debug steps.

When a version fact is disputed or a claim came from a non-Autodesk source, do not argue from memory — run `scripts/verify-facts.lsp` in the real AutoCAD and read `verify-in-autocad.md`. Empirical output beats any citation.

## Reference Files (load on demand)

- `references/version-matrix.md` — full 2009-2026 change log, every function + platform behavior change. **Load when porting or hitting version-specific failure.**
- `references/function-reference.md` — function taxonomy from autolisp.cn + official 2024 categories (list/string/entity/selection/DCL/ActiveX). **Load when choosing a function.**
- `references/compat-patterns.md` — copy-ready multi-version patterns: command-s/error handler, INSERT, Unicode, registry, product detection. **Load when writing cross-version code.**
- `references/dcl-activex.md` — DCL dialogs (dialog-active restrictions + CMDACTIVE, `$` variables, timing, syntax) and ActiveX/COM.
- `references/practical-patterns.md` — 5 battle-tested code patterns (selection-set batch edit, polar parametric drawing, entmake, VLA, DCL shell) + 10 decision heuristics. **Load when writing actual code.**
- `references/build-debug-deploy.md` — loading (acad.lsp/acaddoc.lsp/acadlspasdoc), compiling, FAS/VLX packaging, deployment, troubleshooting.
- `references/static-checks.md` — 19 self-check rules (syntax, sysvars, scope, i18n, Undo, target platform) + canonical safe skeleton. **Load before declaring code done.**
- `references/headless-batch.md` — accoreconsole.exe batch processing: official syntax/limits, survey→write→run→check loop, backups. **Load for batch/CI drawing edits.**
- `references/verify-in-autocad.md` — prove the claims on a real machine: 1-line command tests, expected-value table per version, what cannot be tested locally. **Load when a fact is disputed or version-uncertain.** Contains a completed run log (25 PASS / 0 FAIL / 3 INFO on a 2020-class kernel).

## Scripts (invoke via interpreter, not bare path)

- `scripts/version-probe.lsp` — load in AutoCAD, run `(alp:probe)` to print version/product/LISPSYS/Unicode capability.
- `scripts/compat-layer.lsp` — include as a template; wraps version differences behind unified helpers.
- `scripts/diagnose.lsp` — load in AutoCAD, run `(alp:diag)` for a full environment + load-status report.
- `scripts/build.ps1` — run `powershell -File scripts/build.ps1 -Source ... -Out ...` to batch-compile LSP to FAS.
- `scripts/verify-facts.lsp` — load in AutoCAD, run `(vf:run)` for 28 PASS/FAIL checks of this skill's factual claims; prints `VF|` machine-readable lines for cross-version comparison. Pure ASCII (2014-safe).

## Common Mistakes

- **Using `command-s` with PAUSE or spanning multiple commands** → invalid; it is non-interactive and needs one complete command per call.
- **Calling `command` inside `*error*` without `*push-error-using-command*` (2012+)** → loses local symbols or fails. Use `command-s` in the handler instead.
- **Assuming Chinese path handling works the same in 2014 and 2021** → 2021 changed 31 string/file functions to Unicode; `open` gained an encoding argument.
- **Using INSERT via `(command "insert")` on 2020+** → shows the block palette, not the dialog. Use `initcommandversion 2` or `classicinsert`.
- **Assuming AutoCAD LT == AutoCAD** → LT from 2024 supports LISP but lacks many VLA*/3D functions; check `(getvar "PROGRAM")`.
- **Forgetting `vl-load-com`** before any `vlax-`/`vla-` call → "no function definition" error.
- **Assuming VLIDE exists on 2021+** → retired; use VS Code extension or set `LISPSYS=0`.
- **Calling `command`/`entmake`/`getpoint` while a DCL dialog is active** → dialog force-closes with "AutoCAD rejected function"; move graphics work after `done_dialog`.
- **Passing a number to `set_tile`** → strings only; use `itoa`/`rtos`.
- **Forgetting `start_dialog` after `new_dialog`** → dialog loses control and locks AutoCAD.
- **`mode_tile` 0/1 inverted** → 0=enable, 1=disable (opposite of intuition).
- **Unescaped backslashes in paths** → `(load "D:\\lisp\\cth")`, single `\` is an escape char.
- **Modifying official BASE.DCL** → never do it; define your own combos.
- **Using `vlax-*`/`vla-*` in headless Core Console** → ActiveX API is unavailable there; use native `entget`/`entmod`/`command-s`. See headless-batch.md.
- **Treating `entmake`'s return value as an entity name** → it returns the entity's **DXF definition list**, so `(entget (entmake ...))` dies with `bad argument type: lentityp`. Get the name from `entlast`; `entmakex` returns an ename but creates an **ownerless** object that is never written to DWG.
- **String-comparing `ACADVER`** (`(= (getvar "ACADVER") "23.1s")`) → the value may carry a vendor suffix, measured in the wild as `"23.1s (LMS Tech)"`. Always `atof` it.
- **Version-branching on compatible CAD kernels** → some report an AutoCAD-compatible `ACADVER` with different feature coverage. Prefer `atoms-family` capability checks over version numbers.
- **Using `boundp` to test whether a function exists** → its answer varies between implementations (measured `T` for a built-in on one compatible kernel, `nil` on another). Use `(car (atoms-family 1 (list "NAME")))`.
- **Calling `command` indirectly** (`apply 'command`, `vl-catch-all-apply 'command`) → some kernels reject it with `bad function: COMMAND` and the catch-all does not intercept it. Use `(eval (cons 'command args))` or call `command` directly.
- **Assuming `ssget` is banned during a dialog** → it is allowed without interactive options; the ban is on command-line input / outside-display changes (`CMDACTIVE > 7`).
- **Only checking English cancel text in `*error*`** → localized AutoCAD builds use different cancel messages; recognize them and still report real errors.
- **Unprefixed command names in generated code** → use `"_."` for native commands and `"_"` for options so code works on non-English AutoCAD.
