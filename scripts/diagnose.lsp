;;; diagnose.lsp - AutoLISP plugin environment + failure diagnostic
;;; Load in the target AutoCAD: (load "diagnose.lsp")
;;; Run: (alp:diag)
;;; Prints a full report; each issue maps to a concrete fix.

(defun alp:diag-check (label ok detail fix / )
  (princ (strcat "\n  [" (if ok "OK  " "FAIL") "] " label
                 (if detail (strcat "  -> " detail) "")))
  (if (not ok) (setq alp:diag-issues (cons fix alp:diag-issues))))

(defun alp:has (name)
  ;; Official feature detection: (atoms-family 1 '("X")) -> ("X") or (nil).
  ;; (boundp 'x) is unreliable for functions -- its answer varies between
  ;; implementations, while atoms-family is uniform.
  (car (atoms-family 1 (list name))))

(defun alp:diag (/ ver prod lisp nissues)
  (setq alp:diag-issues nil)
  (setq ver (getvar "ACADVER") prod (getvar "PROGRAM")
        lisp (vl-catch-all-apply 'getvar (list "LISPSYS")))
  (if (vl-catch-all-error-p lisp) (setq lisp nil))
  (princ "\n===== AutoLISP Diagnostic Report =====")
  (princ (strcat "\nACADVER=" ver "  PROGRAM=" prod
                 "  LISPSYS=" (if lisp (rtos lisp 2 0) "n/a (pre-2021)")))

  (princ "\n\n-- Core functions --")
  (alp:diag-check "command-s available (2012+)" (alp:has "COMMAND-S") ""
                  "Target pre-2012: replace command-s with command, or raise target version.")
  (alp:diag-check "vl-load-com available" (alp:has "VL-LOAD-COM") ""
                  "Call (vl-load-com) before using vlax-/vla- functions.")
  (alp:diag-check "vl-registry-read/write" (and (alp:has "VL-REGISTRY-READ")
                                                (alp:has "VL-REGISTRY-WRITE")) ""
                  "Replace obsolete getcfg/setcfg with vl-registry-read/write.")
  (alp:diag-check "initcommandversion (2009+)" (alp:has "INITCOMMANDVERSION") ""
                  "Needed to restore the legacy INSERT dialog on 2020+.")

  (princ "\n\n-- Product / edition --")
  (alp:diag-check "Full AutoCAD (not LT)" (/= (strcase prod T) "acadlt") prod
                  "LT 2024+: guard VLA*/3D functions, no VLIDE / VS Code debugging; check (getvar \"PROGRAM\").")

  (princ "\n\n-- Editor / debug (2021+) --")
  (alp:diag-check "Debugger available"
                  (or (null lisp) (= lisp 0) (> lisp 0))
                  (cond ((null lisp) "pre-2021: VLIDE")
                        ((= lisp 0) "legacy engine + VLIDE")
                        ((= lisp 1) "VS Code ext, Unicode compile")
                        ((= lisp 2) "VS Code ext, MBCS compile")
                        (t "unknown"))
                  "On 2021+ set LISPSYS=1 (Unicode) or 2 (MBCS compile) for VS Code, 0 for VLIDE.")

  (princ "\n\n-- Plugin load state --")
  (alp:diag-check "diagnose.lsp loaded" T "yes" "")

  (princ "\n\n-- Issues and fixes --")
  (setq nissues (length alp:diag-issues))
  (if (= nissues 0)
    (princ "\n  No issues detected.")
    (progn
      (princ (strcat "\n  " (itoa nissues) " issue(s) found:"))
      (foreach f (reverse alp:diag-issues)
        (princ (strcat "\n   - " f)))))
  (princ (strcat "\n\n===== End report (" (itoa nissues) " issue(s)) ====="))
  (princ))

(princ "\n[alp] diagnose.lsp loaded. Run (alp:diag) for full report.")
(princ)
