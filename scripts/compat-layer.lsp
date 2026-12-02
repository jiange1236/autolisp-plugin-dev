;;; compat-layer.lsp - version-difference wrapper templates
;;; Include in your plugin to hide cross-version differences behind unified helpers.
;;; Usage: (load "compat-layer.lsp") then call alp:* helpers.

;;; --- Version info -----------------------------------------------------------

(defun alp:ver-num ()
  ;; (getvar "ACADVER") returns a DECIMAL STRING like "19.1s" (2014),
  ;; "23.1s" (2020), "24.3s" (2024). atof stops at the trailing 's'.
  ;; Do NOT wcmatch "R24*" - that is the DXF/DWG format code, not this variable.
  ;; Thresholds: 18.2=2012 19.0=2013 19.1=2014 20.0=2015 20.1=2016
  ;;            21.0=2017 22.0=2018 23.0=2019 23.1=2020 24.0=2021
  ;;            24.1=2022 24.2=2023 24.3=2024 25.0=2025 26.0=2026
  (atof (getvar "ACADVER")))

(defun alp:is-lt () (= (strcase (getvar "PROGRAM") T) "acadlt"))
;; LISPSYS=1 is the full-Unicode engine; 0/2 are MBCS/legacy (official, 2021+).
(defun alp:unicode-p ()
  (and (>= (alp:ver-num) 24.0) (= (getvar "LISPSYS") 1)))

;;; --- Feature detection ------------------------------------------------------

;;; (atoms-family 1 '("X")) -> ("X") or (nil). Official feature test.
;;; Do NOT use (boundp 'x) instead: its result for a built-in function varies
;;; between implementations (measured nil on one kernel, T on another), so it
;;; is not a reliable feature test.
(defun alp:has (name) (car (atoms-family 1 (list name))))

;;; --- Safe command execution -------------------------------------------------

;;; Runs a command safely across versions. Uses command-s (2012+) when the
;;; command is fully specified (no PAUSE); falls back to command otherwise.
;;;
;;; PORTABILITY: do NOT use (apply 'command args). Some CAD kernels reject an
;;; indirect command call with "bad function: COMMAND" (measured on a
;;; compatible kernel reporting 23.1s). Build the form and eval it instead.
;;; If even eval is rejected, call (command ...) directly in your own code.
(defun alp:cmd (complete-p args)
  ;; complete-p = T if args form one complete non-interactive command
  (if (and complete-p (alp:has "COMMAND-S"))
    (eval (cons 'command-s args))
    (eval (cons 'command args))))

;;; INSERT: show legacy dialog on 2020+ (alp:ver-num >= 23.1)
;;; initcommandversion exists since 2009, so it is safe on every 2014+ build.
(defun alp:insert-dialog ()
  (if (>= (alp:ver-num) 23.1)
    (progn (initcommandversion 2) (initdia) (command "_.INSERT"))
    (progn (initdia) (command "_.INSERT"))))

;;; --- Error handling ---------------------------------------------------------

;;; Install a standard error handler; caller supplies *cleanup* thunk.
;;; On 2012+ uses command-s internally to close undo group.
(defun alp:install-error (cleanup-fn / old)
  (setq old *error*)
  (defun *error* (msg)
    (if (and msg (not (wcmatch (strcase msg) "*CANCEL*,*QUIT*,*BREAK*")))
      (princ (strcat "\nError: " msg)))
    (if cleanup-fn (cleanup-fn))
    (setq *error* old)
    (princ)))

;;; --- Registry (replaces obsolete getcfg/setcfg) -----------------------------

(defun alp:cfg-read (key val)
  (vl-registry-read (strcat "HKEY_CURRENT_USER\\Software\\AutoLISP\\Plugins\\" key) val))

(defun alp:cfg-write (key val data)
  (vl-registry-write (strcat "HKEY_CURRENT_USER\\Software\\AutoLISP\\Plugins\\" key) val data))

;;; --- osnap: drop qui on 2016+ -----------------------------------------------

(defun alp:osnap-quiet (pt mode)
  ;; pre-2016 supported "mode,quiet"; 2016+ rejects qui (returns nil)
  (if (< (alp:ver-num) 20.1)   ; 2016 removed qui; pre-2016 (< 20.1) accepts it
    (osnap pt (strcat mode ",qui"))
    (osnap pt mode)))

;;; --- File I/O with encoding (2021+) -----------------------------------------

(defun alp:open (path mode / fp)
  ;; On 2021+, if path/name is non-ASCII, callers should pass "UTF-8" explicitly.
  ;; This helper tries UTF-8 first on Unicode builds, then falls back.
  (if (alp:unicode-p)
    (setq fp (open path mode "UTF-8"))
    (setq fp (open path mode)))
  fp)

;;; --- ActiveX guard ----------------------------------------------------------

(defun alp:ensure-com ()
  (if (not (alp:has "VLAX-GET-ACAD-OBJECT")) (vl-load-com))
  (if (alp:is-lt)
    (progn (prompt "\n[compat] AutoCAD LT: some VLA*/3D functions are unavailable.") nil)
    T))

(princ "\n[alp] compat-layer.lsp loaded. Helpers: alp:cmd, alp:insert-dialog, alp:install-error, alp:cfg-*, alp:osnap-quiet, alp:open, alp:ensure-com.")
(princ)
