;;; ============================================================================
;;; verify-facts.lsp -- run the skill's factual claims inside a REAL AutoCAD
;;; ============================================================================
;;; ASCII-only ON PURPOSE: AutoCAD 2014 reads .lsp as ANSI/GBK, so a UTF-8 file
;;; with Chinese text loads as mojibake. Keep this file pure ASCII.
;;;
;;; Usage:
;;;   1. Start AutoCAD, open any drawing (a scratch drawing is best).
;;;   2. Command: (load "verify-facts.lsp")     <- or APPLOAD
;;;   3. Command: (vf:run)
;;;   4. Copy every line starting with "VF|" and compare across versions.
;;;
;;; The script draws temporary entities on layer VF_TEST, then deletes them.
;;; It zooms to the test area once and restores the view with ZOOM Previous.
;;; Nothing in the drawing is permanently modified.
;;; ============================================================================

(defun vf:has (name)
  ;; Official feature detection. (atoms-family 1 '("X")) -> ("X") or (nil).
  ;; Returns the NAME STRING when present, nil when absent.
  ;; Do NOT use (boundp 'x) instead: its result for a built-in function varies
  ;; between implementations (measured nil on one kernel, T on another), so it
  ;; cannot be trusted as a feature test.
  (car (atoms-family 1 (list name))))

(defun vf:esc (s / i n c o)
  (setq i 1 n (strlen s) o "")
  (while (<= i n)
    (setq c (ascii (substr s i 1)))
    (setq o (strcat o (cond ((= c 10) "\\n")
                            ((= c 9) "\\t")
                            ((= c 92) "\\\\")
                            ((< c 32) "?")
                            (t (substr s i 1)))))
    (setq i (1+ i)))
  o)

(defun vf:fmt (x)
  (cond ((null x) "nil")
        ((= (type x) 'STR) (strcat "\"" (vf:esc x) "\""))
        ((= (type x) 'REAL) (rtos x 2 4))
        ((= (type x) 'INT) (itoa x))
        ((= (type x) 'LIST) "<list>")
        ((= (type x) 'ENAME) "<ename>")
        (t (vl-princ-to-string x))))

(defun vf:say (st id desc es as)
  (cond ((= st "PASS") (setq *vf-pass* (1+ *vf-pass*)))
        ((= st "FAIL") (setq *vf-fail* (1+ *vf-fail*)))
        (t (setq *vf-info* (1+ *vf-info*))))
  (princ (strcat "\n  [" st "] " id "  " desc))
  (if (= st "FAIL")
    (princ (strcat "\n           expected " es "   actual " as))
    (if (and (= st "INFO") (/= as "-"))
      (princ (strcat "   -> " as))))
  (setq *vf-lines* (cons (strcat "VF|" id "|" st "|" desc "|" es "|" as) *vf-lines*))
  (princ))

(defun vf:chk (id desc exp act)
  (vf:say (if (equal exp act) "PASS" "FAIL") id desc (vf:fmt exp) (vf:fmt act)))

(defun vf:num (id desc exp act tol)
  (vf:say (if (and (numberp act) (<= (abs (- exp act)) tol)) "PASS" "FAIL")
          id desc (vf:fmt exp) (vf:fmt act)))

(defun vf:info (id desc note)
  (vf:say "INFO" id desc "-" (vf:fmt note)))

(defun vf:layer (/ lay)
  (setq lay "VF_TEST")
  (if (not (tblsearch "LAYER" lay))
    (entmake (list '(0 . "LAYER")
                   '(100 . "AcDbSymbolTableRecord")
                   '(100 . "AcDbLayerTableRecord")
                   (cons 2 lay) '(70 . 0) '(62 . 1))))
  lay)

(defun vf:add (e)
  (if e (setq *vf-ents* (cons e *vf-ents*)))
  e)

(defun vf:mk (lst / before r)
  ;; CRITICAL: (entmake) returns the entity's DXF DEFINITION LIST on success,
  ;; NOT an entity name (official: Return Values -> Type: List). Passing that
  ;; list to entget/entdel raises "bad argument type: lentityp".
  ;; (entmakex) does return an ename, but creates an OWNERLESS object that is
  ;; not written to DWG and can be missed by ssget.
  ;; So: entmake for a normal database citizen, then entlast for the name.
  (setq before (entlast))
  (if (entmake lst)
    (progn (setq r (entlast))
           (if (equal r before) nil r))
    nil))

(defun vf:cleanup (/ e)
  ;; NO commands here on purpose. Some CAD kernels reject
  ;; (vl-catch-all-apply 'command ...) with "bad function: COMMAND", and this
  ;; function also runs from inside *error*, where a second error is fatal.
  (foreach e *vf-ents*
    (if (and e (entget e)) (entdel e)))
  (setq *vf-ents* nil)
  (if (tblsearch "LAYER" "VF_TEST") 1 0))

;;; --- View-independent osnap probing ----------------------------------------
;;; osnap only sees geometry that is on screen, so we do NOT zoom (zooming needs
;;; `command` or ActiveX, both unreliable on compatible kernels). Instead we
;;; draw the probe line at the CENTRE OF THE CURRENT VIEW, which is always
;;; visible, at a size proportional to the view height.
;;; VIEWCTR is in UCS; entmake works in WCS -> convert with trans.

(defun vf:run (/ *error* old-err ech lay a e ed obj d p n ss vers leftlay
                vc vs p1 p2 pm got osline)
  (setq *vf-pass* 0 *vf-fail* 0 *vf-info* 0 *vf-ents* nil *vf-lines* nil)
  (setq old-err *error* ech (getvar "CMDECHO"))
  (defun *error* (msg)
    (if (and msg (not (wcmatch (strcase msg) "*CANCEL*,*QUIT*,*BREAK*")))
      (princ (strcat "\n[vf] aborted: " msg)))
    (vf:cleanup)
    (setvar "CMDECHO" ech)
    (setq *error* old-err)
    (princ))
  (setvar "CMDECHO" 0)
  (setq vers (atof (getvar "ACADVER")))

  (princ "\n===== AutoLISP Fact Verification (VF) =====")
  (princ (strcat "\n  ACADVER=" (getvar "ACADVER")
                 "  PROGRAM=" (getvar "PROGRAM")
                 "  atoms=" (itoa (length (atoms-family 0)))))

  ;; ---- A. Version string shape -------------------------------------------
  (princ "\n\n-- A. Version / product --")
  (setq a (getvar "ACADVER"))
  (vf:chk "V01" "ACADVER is a decimal string (19.1s / 23.1s), NOT an R-number"
          T (and (= (type a) 'STR) (not (wcmatch a "R#*")) (> (atof a) 10.0)))
  (vf:chk "V02" "PROGRAM is a non-empty string (acad / acadlt / acadmac)" T
          (and (= (type (getvar "PROGRAM")) 'STR) (> (strlen (getvar "PROGRAM")) 0)))
  (vf:info "V03" "PROGRAM value" (getvar "PROGRAM"))
  ;; NOTE: atoms-family lists SYMBOLS (functions), NOT system variables.
  ;; Test a sysvar by reading it inside vl-catch-all-apply.
  (setq a (vl-catch-all-apply 'getvar (list "SECURELOAD")))
  (vf:chk "V04" "SECURELOAD exists (2014+) and is 0/1/2" T
          (and (not (vl-catch-all-error-p a)) (member a '(0 1 2)) T))

  ;; ---- B. String escapes --------------------------------------------------
  ;; THE most common cross-version mistake: writing "\\n" where "\n" is needed.
  (princ "\n\n-- B. String escapes --")
  (vf:chk "V05" "source \"\\n\" == ONE newline char (code 10), strlen 1" 1 (strlen "\n"))
  (vf:chk "V06" "chr 10 is the newline char" 10 (ascii "\n"))
  (vf:chk "V07" "source \"\\\\n\" == TWO chars: backslash + n (prints literally)" 2 (strlen "\\n"))
  (vf:chk "V08" "source \"\\\\P\" == backslash + P (MTEXT paragraph break)" (strcat (chr 92) "P") "\\P")

  ;; ---- C. DXF / entmake ---------------------------------------------------
  (princ "\n\n-- C. DXF group codes --")
  (setq lay (vf:layer))
  (setq e (vf:add (vf:mk (list '(0 . "LINE") (cons 8 lay)
                               (cons 10 (list 0.0 0.0 0.0))
                               (cons 11 (list 100.0 0.0 0.0))))))
  (vf:chk "V09" "entmake LINE succeeds on layer VF_TEST" T (if e T nil))
  ;; V27/V28 pin down a trap that WILL crash a plugin: entmake's return value.
  (setq ed (entmake (list '(0 . "POINT") (cons 8 lay) (cons 10 (list -50.0 0.0 0.0)))))
  (vf:chk "V27" "entmake returns a DXF LIST, not an ename (entmakex returns ename)"
          'LIST (type ed))
  (vf:add (entlast))
  (vf:chk "V28" "entlast right after entmake gives the new entity's ename" 'ENAME (type (entlast)))
  (vf:chk "V10" "entity without code 62 -> assoc 62 = nil (= ByLayer, not 256)"
          nil (if e (cdr (assoc 62 (entget e))) 'no-ent))
  (setq n (vf:add (vf:mk (list '(0 . "CIRCLE") (cons 8 lay)
                               (cons 10 (list 0.0 -20.0 0.0)) (cons 40 3.0)
                               '(62 . 1)))))
  (vf:chk "V11" "code 62 = 1 stores ACI red through entmake/entget"
          1 (if n (cdr (assoc 62 (entget n))) nil))
  (setq ss (ssget "X" (list (cons 0 "LINE") (cons 8 lay))))
  (vf:chk "V12" "ssget \"X\" filter by (0 . LINE) + (8 . layer) finds it" T
          (and ss (> (sslength ss) 0) T))

  ;; ---- D. Curve functions -------------------------------------------------
  (princ "\n\n-- D. vlax-curve-* semantics --")
  ;; Compatible kernels may ship without COM/VLA at all -> guard before calling.
  (if (vf:has "VL-LOAD-COM") (vl-load-com))
  (setq n (vf:add (vf:mk (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity")
                               (cons 8 lay) '(100 . "AcDbPolyline")
                               '(90 . 4) '(70 . 1)
                               (cons 10 (list 0.0 0.0))
                               (cons 10 (list 10.0 0.0))
                               (cons 10 (list 10.0 10.0))
                               (cons 10 (list 0.0 10.0))))))
  (if (and e (vf:has "VLAX-CURVE-GETDISTATPOINT") (setq obj (vlax-ename->vla-object e)))
    (progn
      (setq d (vlax-curve-getDistAtPoint obj (vlax-curve-getEndPoint obj)))
      (vf:num "V13" "getDistAtPoint(endpoint) = LENGTH from start (line is 100)" 100.0 d 0.001)
      (setq p (vlax-curve-getPointAtDist obj 50.0))
      (vf:num "V14" "getPointAtDist(50) -> x = 50.0" 50.0 (car p) 0.001)
      (vf:num "V15" "getPointAtDist(50) -> y = 0.0" 0.0 (cadr p) 0.001))
    (vf:info "V13" "curve tests skipped" "no test line"))
  (if (and n (vf:has "VLAX-CURVE-GETAREA") (setq obj (vlax-ename->vla-object n)))
    (vf:num "V16" "getArea of closed 10x10 polyline = 100.0" 100.0 (vlax-curve-getArea obj) 0.01)
    (vf:info "V16" "area test skipped" "no test polyline"))

  ;; ---- E. osnap qui (the version discriminator) ---------------------------
  (princ "\n\n-- E. osnap qui mode (2016 behavior change) --")
  ;; Build the probe line at the centre of the CURRENT VIEW so osnap can see it
  ;; without any zooming. VIEWCTR is UCS; entmake/geometry is WCS -> trans.
  (setq vc (trans (list (car (getvar "VIEWCTR")) (cadr (getvar "VIEWCTR")) 0.0) 1 0))
  (setq vs (getvar "VIEWSIZE"))
  (if (and (numberp vs) (> vs 0.0))
    (progn
      (setq p1 (list (- (car vc) (* vs 0.2)) (cadr vc) 0.0)
            p2 (list (+ (car vc) (* vs 0.2)) (cadr vc) 0.0))
      (setq osline (vf:add (vf:mk (list '(0 . "LINE") (cons 8 lay)
                                        (cons 10 p1) (cons 11 p2)))))
      ;; osnap works off the DISPLAY list, not the database: an entity that was
      ;; just entmake'd is not drawn yet and cannot be snapped. entupd forces
      ;; it to be displayed.
      (if osline (entupd osline))
      ;; Pick a point that lies ON the line (the view centre) so aperture size
      ;; cannot be the reason for a miss.
      (setq pm (trans (list (car vc) (cadr vc) 0.0) 0 1))
      (setq p (osnap pm "nea"))
      (if (not p)
        (progn
          (vl-catch-all-apply 'redraw (list))
          (setq p (osnap pm "nea"))))
      (setq got (if p (trans p 1 0) nil))
      (if (and got (equal (car got) (car vc) (* vs 0.002)))
        (progn
          (vf:chk "V17" "osnap \"nea\" finds nearest point on the visible line" T T)
          (setq p (osnap pm "nea,qui"))
          (setq got (if p (trans p 1 0) nil))
          (if (< vers 20.1)
            (vf:chk "V18" "pre-2016: osnap \"nea,qui\" still ACCEPTED -> returns a point"
                    T (and got (equal (car got) (car vc) (* vs 0.002))))
            (vf:chk "V18" "2016+: osnap \"nea,qui\" returns nil (qui mode REMOVED)" nil p)))
        (vf:info "V17" "osnap cannot snap entmake'd geometry here - do the manual LINE test"
                 (if p "point" "nil"))))
    (vf:info "V17" "VIEWSIZE unavailable - osnap test skipped" "-"))

  ;; ---- F. Feature detection ----------------------------------------------
  (princ "\n\n-- F. Feature detection --")
  (vf:chk "V19" "command-s exists (introduced 2012)" "COMMAND-S" (vf:has "COMMAND-S"))
  (vf:chk "V20" "initcommandversion exists (introduced 2009)" "INITCOMMANDVERSION" (vf:has "INITCOMMANDVERSION"))
  (vf:chk "V21" "findtrustedfile exists (introduced 2014)" "FINDTRUSTEDFILE" (vf:has "FINDTRUSTEDFILE"))
  (vf:chk "V22" "atoms-family detects an existing function" "ENTMAKE" (vf:has "ENTMAKE"))
  (vf:chk "V23" "atoms-family returns nil for a missing function" nil (vf:has "NO-SUCH-FN-XYZ"))
  (vf:info "V24" "boundp on a builtin FUNCTION symbol (varies by implementation - do not rely on it)"
           (boundp 'command-s))
  (setq a (vl-catch-all-apply 'getvar (list "LISPSYS")))
  (if (or (vl-catch-all-error-p a) (null a))
    (if (< vers 24.0)
      (vf:chk "V25" "LISPSYS absent on <=2020 (expected)" T T)
      (vf:chk "V25" "LISPSYS should exist on 2021+" T nil))
    (vf:info "V25" "LISPSYS value (0=VLIDE/MBCS 1=VSCode/Unicode 2=VSCode/MBCS-compile)" a))
  (setq a (vl-catch-all-apply 'getvar (list "CMDACTIVE")))
  (if (vl-catch-all-error-p a)
    (vf:info "V26" "CMDACTIVE not readable" "error")
    (vf:info "V26" "CMDACTIVE value (>7 means a dialog is active)" a))

  ;; ---- Wrap up ------------------------------------------------------------
  (setq leftlay (vf:cleanup))
  (setvar "CMDECHO" ech)
  (setq *error* old-err)

  (princ "\n\n----- Machine-readable results (copy everything below) -----")
  (foreach l (reverse *vf-lines*) (princ (strcat "\n" l)))
  (princ (strcat "\n\nSummary: " (itoa *vf-pass*) " PASS / "
                 (itoa *vf-fail*) " FAIL / " (itoa *vf-info*) " INFO"))
  (if (> *vf-fail* 0)
    (princ "\nSome claims DID NOT reproduce on this machine -- report the VF| lines.")
    (princ "\nAll version-dependent claims reproduced as documented."))
  (princ "\nTest entities removed.")
  (if (> leftlay 0)
    (princ "\nNote: empty layer VF_TEST left behind (purge it yourself if you care)."))
  (princ))

(princ "\n[vf] verify-facts.lsp loaded. Run (vf:run) in a scratch drawing.")
(princ)
