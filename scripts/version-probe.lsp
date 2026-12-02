;;; version-probe.lsp - AutoLISP environment/version probe
;;; Load in AutoCAD: (load "version-probe.lsp")
;;; Run: (alp:probe)
;;; Prints version, product (full vs LT), platform, LISPSYS, and key capabilities.

(defun alp:has (name)
  ;; Official feature detection: (atoms-family 1 '("X")) -> ("X") or (nil).
  ;; (boundp 'fn) is unreliable for functions -- its result varies between
  ;; implementations. atoms-family is uniform.
  (car (atoms-family 1 (list name))))

(defun alp:probe (/ ver maj prod plat lisp lp ver-num)
  ;; ACADVER is a decimal string: "19.1s"=2014, "23.1s"=2020, "24.3s"=2024.
  ;; atof stops at the trailing 's'. Do NOT wcmatch "R24*" - that is the
  ;; DWG/DXF format code (AC1032 etc.), a different thing.
  (setq ver  (getvar "ACADVER")
        maj  (getvar "ACADMAJVER")
        prod (getvar "PROGRAM")
        ver-num (atof ver))
  ;; LISPSYS DOES NOT EXIST before 2021 -- a bare (getvar "LISPSYS") errors
  ;; and aborts the whole probe on e.g. AutoCAD 2014. Always guard it.
  (setq lp (vl-catch-all-apply 'getvar (list "LISPSYS")))
  (setq lisp (if (vl-catch-all-error-p lp) nil lp))
  (setq plat (cond ((wcmatch (strcase prod) "*MAC*") "Mac OS")
                   ((= (strcase prod T) "acadlt") "Windows (LT)")
                   (t "Windows")))
  (princ "\n===== AutoLISP Environment Probe =====")
  (princ (strcat "\nACADVER      : " ver))
  (princ (strcat "\nACADMAJVER   : " (rtos maj 2 0)))
  (princ (strcat "\nPROGRAM      : " prod))
  (princ (strcat "\nPlatform     : " (if plat plat "Windows")))
  (princ (strcat "\nLISPSYS      : " (if lisp (rtos lisp 2 0) "n/a (pre-2021)")
                 (cond ((null lisp) "  (legacy engine + VLIDE)")
                       ((= lisp 0) "  (VLIDE, full MBCS, pre-2020 behavior)")
                       ((= lisp 1) "  (VS Code, full Unicode, Unicode compile)")
                       ((= lisp 2) "  (VS Code, Unicode runtime, MBCS compile)")
                       (t "  (unknown)"))))
  (princ "\n--- Capability checks ---")
  (princ (strcat "\ncommand-s    : "
                 (if (alp:has "COMMAND-S") "YES (2012+)" "NO  (pre-2012)")))
  (princ (strcat "\nfindtrustedfile: "
                 (if (alp:has "FINDTRUSTEDFILE") "YES (2014+)" "NO")))
  (princ (strcat "\ngetpropertyvalue: "
                 (if (alp:has "GETPROPERTYVALUE") "YES (2011+)" "NO")))
  (princ (strcat "\nvl-registry* : "
                 (if (and (alp:has "VL-REGISTRY-READ") (alp:has "VL-REGISTRY-WRITE")) "YES" "NO")))
  (princ (strcat "\nActiveX/vlax: "
                 (if (alp:has "VLAX-GET-ACAD-OBJECT") "YES (vl-load-com already called)" "NO (call vl-load-com)")))
  (princ (strcat "\nAcad LT      : "
                 (if (= (strcase prod T) "acadlt") "YES - guard VLA*/3D features" "NO")))
  (princ (strcat "\nUnicode mode : "
                 (cond ((and lisp (= lisp 1)) "YES (LISPSYS=1, Unicode runtime)")
                       ((>= ver-num 24.0) "partial (LISPSYS=0/2: MBCS compile)")
                       (t "No (MBCS, pre-2021)"))))
  (princ "\n======================================")
  (princ))

(princ "\n[alp] version-probe.lsp loaded. Run (alp:probe) to inspect environment.")
(princ)
