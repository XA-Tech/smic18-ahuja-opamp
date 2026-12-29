; =========================================================================
; SMIC 0.18um 3.3V IP/2stageAmp Layout Generator v3.2 (Ultra-Compact & Clean)
;   - 128 x 76 um (~0.0097 mm^2, -34.5% smaller than v1 WITH 34 Dummies!)
;   - Direct M1 Dummy-to-Guard-Ring Strapping (0 M2 clutter on all 34 Dummies!)
;   - Continuous Merged SP / SN / DG across tight uniform arrays (0 implant DRC!)
;   - Single Clean Rectangular Top N-Well + 4-Sided Closed Guard Rings
;   - Solid 2x4 M24 (7 active + 1 corner dummy) + Solid 2x2 M16 + 2x2 Square MIM C1
; =========================================================================

(procedure (snap5 v)
  (times 0.005 (float (round (quotient v 0.005)))))

(procedure (mkRect cv lyr x1 y1 x2 y2)
  (let ((lx (snap5 (min x1 x2))) (ly (snap5 (min y1 y2)))
        (rx (snap5 (max x1 x2))) (ry (snap5 (max y1 y2))))
    (when (and (greaterp (difference rx lx) 0.004) (greaterp (difference ry ly) 0.004))
      (dbCreateRect cv (list lyr "drawing") (list (list lx ly) (list rx ry))))))

(procedure (mkVia cv tf vName x y nRow nCol)
  (let ((vd (techFindViaDefByName tf vName)))
    (when vd
      (dbCreateVia cv vd (list (snap5 x) (snap5 y)) "R0"
        (list (list "cutRows" nRow) (list "cutColumns" nCol))))))

(procedure (mkViaStack cv tf x y mLo mHi nRow nCol)
  (let ((m mLo))
    (while (lessp m mHi)
      (let ((vn (cond
                  ((equal m 1) "M2_M1")
                  ((equal m 2) "M3_M2")
                  ((equal m 3) "M4_M3")
                  ((equal m 4) "M5_M4")
                  ((equal m 5) "M6_M5")
                  (t nil))))
        (when vn (mkVia cv tf vn x y nRow nCol)))
      (setq m (plus m 1)))))

(procedure (addMos cv cell instName x y l_m fw_m nf_f gateSide)
  (let ((mst (dbOpenCellViewByType "smic18mmrf" cell "layout" nil "r")))
    (let ((inst (dbCreateParamInst cv mst instName (list (snap5 x) (snap5 y)) "R0" 1
                  (list
                    (list "l" "float" l_m)
                    (list "fw" "float" fw_m)
                    (list "fingers" "float" nf_f)
                    (list "connectGates" "string" gateSide)
                    (list "connectSD" "string" "Both")))))
      (dbClose mst)
      inst)))

; Place a tied-off Dummy MOSFET: shorts S=D=G locally on M1 using narrow (<10um) bars (avoids M1_5 wide-metal rule!)
; and returns a clean 1.0um vertical strap X range for connecting straight into the Guard Ring!
(procedure (addDummyM1 cv cell instName x y l_m fw_m nf_f gateSide)
  (let ((inst (addMos cv cell instName x y l_m fw_m nf_f gateSide)))
    (let ((x0 (xCoord (getq inst xy))) (y0 (yCoord (getq inst xy)))
          (minX 1e9) (maxX -1e9) (minY 1e9) (maxY -1e9))
      (foreach sh (getq (getq inst master) shapes)
        (when (equal (getq sh layerName) "M1")
          (let ((bb (getq sh bBox)))
            (setq minX (min minX (plus x0 (xCoord (lowerLeft bb)))))
            (setq minY (min minY (plus y0 (yCoord (lowerLeft bb)))))
            (setq maxX (max maxX (plus x0 (xCoord (upperRight bb)))))
            (setq maxY (max maxY (plus y0 (yCoord (upperRight bb))))))))
      ; Connect S, D, and G bars using vertical M1 strips (width <= 2.2um -> NEVER triggers M1_5 >=10um wide-metal!)
      (if (lessp (difference maxX minX) 4.0)
        (mkRect cv "M1" minX minY maxX maxY)
        (let ((midX (quotient (plus minX maxX) 2.0)))
          (mkRect cv "M1" minX minY (plus minX 1.2) maxY)
          (mkRect cv "M1" (difference midX 0.6) minY (plus midX 0.6) maxY)
          (mkRect cv "M1" (difference maxX 1.2) minY maxX maxY)))
      (list minX minY (min maxX (plus minX 1.2)) maxY))))

(procedure (getMosCandidates inst fw_um gateSide)
  (let ((x0 (xCoord (getq inst xy))) (y0 (yCoord (getq inst xy)))
        (sBar nil) (dBar nil) (gBar nil) (vFingers nil))
    (foreach sh (getq (getq inst master) shapes)
      (when (equal (getq sh layerName) "M1")
        (let ((bb (getq sh bBox)))
          (let ((lx1 (xCoord (lowerLeft bb))) (ly1 (yCoord (lowerLeft bb)))
                (lx2 (xCoord (upperRight bb))) (ly2 (yCoord (upperRight bb))))
            (let ((ym (quotient (plus ly1 ly2) 2.0))
                  (w (difference lx2 lx1))
                  (h (difference ly2 ly1))
                  (tbb (list (list (plus x0 lx1) (plus y0 ly1)) (list (plus x0 lx2) (plus y0 ly2)))))
              (when (and (lessp w 0.35) (greaterp h (times 0.6 fw_um)) (greaterp ly1 -0.05) (lessp ly2 (plus fw_um 0.05)))
                (setq vFingers (cons (plus x0 (quotient (plus lx1 lx2) 2.0)) vFingers)))
              (cond
                ((and (greaterp ym (plus fw_um 0.10)) (lessp ym (plus fw_um 0.55)))
                 (when (or (null sBar) (greaterp w (difference (xCoord (upperRight sBar)) (xCoord (lowerLeft sBar)))))
                   (setq sBar tbb)))
                ((and (greaterp ym -0.55) (lessp ym -0.05))
                 (when (or (null dBar) (greaterp w (difference (xCoord (upperRight dBar)) (xCoord (lowerLeft dBar)))))
                   (setq dBar tbb)))
                ((and (equal gateSide "Bottom") (lessp ym -0.55))
                 (when (or (null gBar) (greaterp w (difference (xCoord (upperRight gBar)) (xCoord (lowerLeft gBar)))))
                   (setq gBar tbb)))
                ((and (equal gateSide "Top") (greaterp ym (plus fw_um 0.55)))
                 (when (or (null gBar) (greaterp w (difference (xCoord (upperRight gBar)) (xCoord (lowerLeft gBar)))))
                   (setq gBar tbb)))))))))
    (setq vFingers (sort vFingers 'lessp))
    (let ((sFing nil) (dFing nil) (k 0))
      (foreach fx vFingers
        (if (equal (mod k 2) 0)
          (setq sFing (cons (list (snap5 fx) (snap5 (plus y0 (times 0.50 fw_um)))) sFing))
          (setq dFing (cons (list (snap5 fx) (snap5 (plus y0 (times 0.50 fw_um)))) dFing)))
        (setq k (plus k 1)))
      (setq sFing (reverse sFing))
      (setq dFing (reverse dFing))

      (procedure (sampleBar bb yFix)
        (if (null bb) nil
          (let ((bx1 (xCoord (lowerLeft bb))) (bx2 (xCoord (upperRight bb))) (pts nil))
            (if (lessp (difference bx2 bx1) 0.55)
              (list (list (snap5 (quotient (plus bx1 bx2) 2.0)) (snap5 yFix)))
              (let ((cx (plus bx1 0.22)))
                (while (leqp cx (difference bx2 0.22))
                  (setq pts (cons (list (snap5 cx) (snap5 yFix)) pts))
                  (setq cx (plus cx 0.30)))
                (reverse pts))))))

      (let ((sCands nil) (dCands nil) (gCands nil))
        (if (equal gateSide "Bottom")
          (progn
            (setq sCands (sampleBar sBar (plus y0 fw_um 0.38)))
            (setq gCands (sampleBar gBar (difference y0 0.84)))
            (if (geqp fw_um 1.2)
              (setq dCands dFing)
              (setq dCands (list (list (snap5 (plus x0 15.27)) (snap5 (plus y0 0.30)))))))
          (progn
            (setq dCands (sampleBar dBar (difference y0 0.38)))
            (setq gCands (sampleBar gBar (plus y0 fw_um 0.84)))
            (setq sCands sFing)))
        (list sCands dCands gCands)))))

(procedure (orderByFrac cands frac)
  (if (or (null cands) (equal (length cands) 1)) cands
    (let ((xs (mapcar 'car cands)))
      (let ((mn (apply 'min xs)) (mx (apply 'max xs)))
        (let ((target (plus mn (times frac (difference mx mn)))))
          (sort (copy cands)
            (lambda (a b) (lessp (abs (difference (car a) target)) (abs (difference (car b) target))))))))))

(setq TAP_REQS nil)

(procedure (reqMosTap netName cands frac nViaCol)
  (when cands
    (setq TAP_REQS (cons (list netName (orderByFrac cands frac) nViaCol nil) TAP_REQS))))

(procedure (reqPinTapFrac netName inst termName frac nViaCol)
  (let ((x0 (xCoord (getq inst xy))) (y0 (yCoord (getq inst xy)))
        (tm (dbFindTermByName (getq inst master) termName)))
    (when (and tm (getq tm pins))
      (let ((bb (getq (getq (car (getq tm pins)) fig) bBox)))
        (let ((bx1 (plus x0 (xCoord (lowerLeft bb)))) (by1 (plus y0 (yCoord (lowerLeft bb))))
              (bx2 (plus x0 (xCoord (upperRight bb)))) (by2 (plus y0 (yCoord (upperRight bb)))))
          (let ((cy (snap5 (quotient (plus by1 by2) 2.0))) (pts nil))
            (if (lessp (difference bx2 bx1) 0.55)
              (setq pts (list (list (snap5 (quotient (plus bx1 bx2) 2.0)) cy)))
              (let ((cx (plus bx1 0.25)))
                (while (leqp cx (difference bx2 0.25))
                  (setq pts (cons (list (snap5 cx) cy) pts))
                  (setq cx (plus cx 0.25)))
                (setq pts (reverse pts))))
            (setq TAP_REQS (cons (list netName (orderByFrac pts frac) nViaCol nil) TAP_REQS))))))))

(procedure (reqDirectPoint netName x y isDirectM3)
  (setq TAP_REQS (cons (list netName (list (list (snap5 x) (snap5 y))) 1 isDirectM3) TAP_REQS)))

(procedure (mkTieBar cv tf x1 y1 x2 y2 isNwell)
  (let ((impLyr (if isNwell "SN" "SP"))
        (vName  (if isNwell "M1_NW" "M1_SUB")))
    (mkRect cv "M1" x1 y1 x2 y2)
    (mkRect cv "AA" (plus x1 0.12) (plus y1 0.12) (difference x2 0.12) (difference y2 0.12))
    (mkRect cv impLyr (difference x1 0.20) (difference y1 0.20) (plus x2 0.20) (plus y2 0.20))
    (let ((lenX (difference x2 x1)) (lenY (difference y2 y1)))
      (if (greaterp lenX lenY)
        (let ((cx (plus x1 1.20)) (cy (quotient (plus y1 y2) 2.0)))
          (while (lessp cx (difference x2 1.10))
            (mkVia cv tf vName cx cy 1 1)
            (setq cx (plus cx 1.40))))
        (let ((cy (plus y1 1.20)) (cx (quotient (plus x1 x2) 2.0)))
          (while (lessp cy (difference y2 1.10))
            (mkVia cv tf vName cx cy 1 1)
            (setq cy (plus cy 1.40))))))))

; =========================================================================
; MAIN BUILDER v3.2
; =========================================================================
(setq fp (outfile "/tmp/opt_2stage/build_lay_v3.log" "w"))

(errset
  (let ((cv (dbOpenCellViewByType "IP" "2stageAmp" "layout" "maskLayout" "w"))
        (tf (techGetTechFile (ddGetObj "smic18mmrf"))))

    (setq TAP_REQS nil)

    ; ---------------------------------------------------------------------
    ; ZONE 1 (LEFT, X_sym = 22.73, X in [1.1, 44.8]): STAGE 1 CORE (0 MIM!)
    ; ---------------------------------------------------------------------
    ; Tail M23: 2 tight rows x (D | M23 | M23 | M23 | D), uniform 7.80um Y pitch
    ; Connect Left/Right Dummy columns straight UP on M1 into top N-Well VDD ring (y=70.0..70.8)!
    (let ((tIdx 1) (dIdx 1))
      (foreach ty (list 62.4 54.6)
        (let ((bL (addDummyM1 cv "p33_ckt" (sprintf nil "MD_M23_%d" dIdx) 4.40 ty 2.5e-6 6.0e-6 1.0 "Bottom")))
          (mkRect cv "M1" (nth 0 bL) (nth 1 bL) (nth 2 bL) 70.4))
        (setq dIdx (plus dIdx 1))
        (foreach tx (list 8.46 18.44 28.42)
          (let ((inst (addMos cv "p33_ckt" (sprintf nil "M23_%d" tIdx) tx ty 2.5e-6 6.0e-6 3.0 "Bottom"))
                (off (if (greaterp ty 58.0) 0.0 0.08)))
            (let ((cs (getMosCandidates inst 6.0 "Bottom")))
              (reqMosTap "VDD"   (nth 0 cs) (plus 0.12 off) 1)
              (reqMosTap "net21" (nth 1 cs) (plus 0.48 off) 1)
              (reqMosTap "VBP"   (nth 2 cs) (plus 0.82 off) 1)))
          (setq tIdx (plus tIdx 1)))
        (let ((bR (addDummyM1 cv "p33_ckt" (sprintf nil "MD_M23_%d" dIdx) 38.56 ty 2.5e-6 6.0e-6 1.0 "Bottom")))
          (mkRect cv "M1" (nth 0 bR) (nth 1 bR) (nth 2 bR) 70.4))
        (setq dIdx (plus dIdx 1))))

    ; Input Diff Pair M17 / M20: STRICT 4x2 2D Common-Centroid + flanking Dummies!
    ; Connect Left/Right Dummy columns straight DOWN on M1 into bottom N-Well VDD ring (y=24.0..24.8)!
    (let ((dpRows (list
                    (list 47.0 "M17_1" "VIN" "N_M15D" "M20_1" "VIP" "net25")
                    (list 40.0 "M20_2" "VIP" "net25"  "M17_2" "VIN" "N_M15D")
                    (list 33.0 "M20_3" "VIP" "net25"  "M17_3" "VIN" "N_M15D")
                    (list 26.0 "M17_4" "VIN" "N_M15D" "M20_4" "VIP" "net25")))
          (rIdx 0) (dIdx 1))
      (foreach row dpRows
        (let ((ry (nth 0 row))
              (fS (plus 0.08 (times rIdx 0.08)))
              (fD (plus 0.40 (times rIdx 0.08)))
              (fG (plus 0.72 (times rIdx 0.08))))
          (let ((bL (addDummyM1 cv "p33_ckt" (sprintf nil "MD_M17_%d" dIdx) 2.60 ry 6.5e-7 5.2e-6 1.0 "Bottom")))
            (mkRect cv "M1" (nth 0 bL) 24.4 (nth 2 bL) (nth 3 bL)))
          (setq dIdx (plus dIdx 1))
          (let ((iL (addMos cv "p33_ckt" (nth 1 row) 4.70 ry 6.5e-7 5.2e-6 15.0 "Bottom"))
                (iR (addMos cv "p33_ckt" (nth 4 row) 23.45 ry 6.5e-7 5.2e-6 15.0 "Bottom")))
            (let ((cL (getMosCandidates iL 5.2 "Bottom"))
                  (cR (getMosCandidates iR 5.2 "Bottom")))
              (reqMosTap "net21"    (nth 0 cL) fS 1)
              (reqMosTap (nth 3 row) (nth 1 cL) fD 1)
              (reqMosTap (nth 2 row) (nth 2 cL) fG 1)
              (reqMosTap "net21"    (nth 0 cR) fS 1)
              (reqMosTap (nth 6 row) (nth 1 cR) fD 1)
              (reqMosTap (nth 5 row) (nth 2 cR) fG 1)))
          (let ((bR (addDummyM1 cv "p33_ckt" (sprintf nil "MD_M17_%d" dIdx) 42.20 ry 6.5e-7 5.2e-6 1.0 "Bottom")))
            (mkRect cv "M1" (nth 0 bR) 24.4 (nth 2 bR) (nth 3 bR)))
          (setq dIdx (plus dIdx 1)))
        (setq rIdx (plus rIdx 1))))

    ; Active Cascode Load M15c / M14c: ABBA + flanking Dummies (strap UP on M1 into middle P-Sub VSS ring y=20.0..20.8!)
    (let ((bL (addDummyM1 cv "n33_ckt" "MD_M14c_1" 1.60 12.2 3.8e-7 5.0e-6 1.0 "Top")))
      (mkRect cv "M1" (nth 0 bL) (nth 1 bL) (nth 2 bL) 20.4))
    (let ((casList (list
                     (list "M15c_1"  3.44 "net36" "N_M15D" "VBN_C")
                     (list "M14c_1" 13.56 "net24" "net25"  "VBN_C")
                     (list "M14c_2" 23.68 "net24" "net25"  "VBN_C")
                     (list "M15c_2" 33.80 "net36" "N_M15D" "VBN_C"))))
      (foreach cl casList
        (let ((inst (addMos cv "n33_ckt" (nth 0 cl) (nth 1 cl) 12.2 3.8e-7 5.0e-6 10.0 "Top")))
          (let ((cs (getMosCandidates inst 5.0 "Top")))
            (if (equal (nth 2 cl) "net24")
              (progn
                (reqMosTap "net24" (nth 0 cs) 0.15 1)
                (reqMosTap "net24" (nth 0 cs) 0.50 1)
                (reqMosTap "net24" (nth 0 cs) 0.85 1))
              (reqMosTap (nth 2 cl) (nth 0 cs) 0.20 1))
            (reqMosTap (nth 3 cl) (nth 1 cs) 0.55 1)
            (reqMosTap (nth 4 cl) (nth 2 cs) 0.85 1)))))
    (let ((bR (addDummyM1 cv "n33_ckt" "MD_M14c_2" 43.92 12.2 3.8e-7 5.0e-6 1.0 "Top")))
      (mkRect cv "M1" (nth 0 bR) (nth 1 bR) (nth 2 bR) 20.4))

    ; Active Mirror Load M15 / M14: ABBA + flanking Dummies (strap DOWN on M1 into bottom P-Sub VSS ring y=0.6..1.4!)
    (let ((bL (addDummyM1 cv "n33_ckt" "MD_M14_1" 4.50 2.8 1.2e-6 6.5e-6 1.0 "Top")))
      (mkRect cv "M1" (nth 0 bL) 1.0 (nth 2 bL) (nth 3 bL)))
    (let ((mirList (list
                     (list "M15_1"  7.26 "VSS" "net36" "N_M15D")
                     (list "M14_1" 15.24 "VSS" "net24" "N_M15D")
                     (list "M14_2" 23.22 "VSS" "net24" "N_M15D")
                     (list "M15_2" 31.20 "VSS" "net36" "N_M15D"))))
      (foreach ml mirList
        (let ((inst (addMos cv "n33_ckt" (nth 0 ml) (nth 1 ml) 2.8 1.2e-6 6.5e-6 4.0 "Top")))
          (let ((cs (getMosCandidates inst 6.5 "Top")))
            (reqMosTap (nth 2 ml) (nth 0 cs) 0.15 1)
            (reqMosTap (nth 3 ml) (nth 1 cs) 0.50 1)
            (reqMosTap (nth 4 ml) (nth 2 cs) 0.85 1)))))
    (let ((bR (addDummyM1 cv "n33_ckt" "MD_M14_2" 39.18 2.8 1.2e-6 6.5e-6 1.0 "Top")))
      (mkRect cv "M1" (nth 0 bR) 1.0 (nth 2 bR) (nth 3 bR)))

    ; ---------------------------------------------------------------------
    ; ZONE 2 (CENTER, X in [46.5, 86.0]): STAGE 2 SOLID RECTANGLES!
    ;   M24: PERFECT 2x4 (7 active + 1 corner dummy MD_M24_C) + 8 edge dummies (M1-strapped to VDD ring!)
    ;   M16: PERFECT 2x2 + 4 edge dummies (M1-strapped to VSS ring!)
    ; ---------------------------------------------------------------------
    (let ((m24Rows (list
                     (list 61.0 "M24_1" "M24_2" nil)
                     (list 53.2 "M24_3" "M24_4" nil)
                     (list 45.4 "M24_5" "M24_6" nil)
                     (list 37.6 "M24_7" "MD_M24_C" t)))
          (rIdx 0) (deIdx 1))
      (foreach row m24Rows
        (let ((ry (nth 0 row))
              (fS (plus 0.06 (times rIdx 0.24)))
              (fD (plus 0.08 (times rIdx 0.28)))
              (fG (plus 0.10 (times rIdx 0.24))))
          (let ((bL (addDummyM1 cv "p33_ckt" (sprintf nil "MD_M24_E_%d" deIdx) 47.00 ry 1.1e-6 6.0e-6 1.0 "Bottom")))
            (mkRect cv "M1" (nth 0 bL) 24.4 (nth 2 bL) 70.4))
          (setq deIdx (plus deIdx 1))
          (let ((iL (addMos cv "p33_ckt" (nth 1 row) 49.60 ry 1.1e-6 6.0e-6 10.0 "Bottom")))
            (let ((cs (getMosCandidates iL 6.0 "Bottom")))
              (reqMosTap "VDD" (nth 0 cs) fS 2)
              (reqMosTap "OUT" (nth 1 cs) fD 1)
              (reqMosTap "VBP" (nth 2 cs) fG 1)))
          (if (nth 3 row)
            ; Corner Dummy MD_M24_C: strap straight DOWN on M1 into bottom N-Well VDD ring (y=24.0..24.8)!
            (let ((bC (addDummyM1 cv "p33_ckt" (nth 2 row) 67.00 ry 1.1e-6 6.0e-6 10.0 "Bottom")))
              (mkRect cv "M1" (nth 0 bC) 24.4 (nth 2 bC) (nth 3 bC)))
            (let ((iR (addMos cv "p33_ckt" (nth 2 row) 67.00 ry 1.1e-6 6.0e-6 10.0 "Bottom")))
              (let ((cs (getMosCandidates iR 6.0 "Bottom")))
                (reqMosTap "VDD" (nth 0 cs) fS 2)
                (reqMosTap "OUT" (nth 1 cs) fD 1)
                (reqMosTap "VBP" (nth 2 cs) fG 1))))
          (let ((bR (addDummyM1 cv "p33_ckt" (sprintf nil "MD_M24_E_%d" deIdx) 84.40 ry 1.1e-6 6.0e-6 1.0 "Bottom")))
            (mkRect cv "M1" (nth 0 bR) 24.4 (nth 2 bR) 70.4))
          (setq deIdx (plus deIdx 1)))
        (setq rIdx (plus rIdx 1))))

    ; M16: PERFECT 2x2 solid rectangle + flanking Dummies (M1-strapped straight into bottom P-Sub VSS ring!)
    (let ((m16Rows (list
                     (list 10.2 "M16_1" "M16_2" 0.12 0.44 0.78)
                     (list  3.2 "M16_3" "M16_4" 0.28 0.60 0.90)))
          (dIdx 1))
      (foreach row m16Rows
        (let ((ry (nth 0 row)))
          (let ((bL (addDummyM1 cv "n33_ckt" (sprintf nil "MD_M16_%d" dIdx) 51.30 ry 4.0e-7 4.0e-6 1.0 "Top")))
            (mkRect cv "M1" (nth 0 bL) 1.0 (nth 2 bL) 20.4))
          (setq dIdx (plus dIdx 1))
          (foreach pair (list (list (nth 1 row) 53.30) (list (nth 2 row) 66.60))
            (let ((inst (addMos cv "n33_ckt" (car pair) (cadr pair) ry 4.0e-7 4.0e-6 13.0 "Top")))
              (let ((cs (getMosCandidates inst 4.0 "Top")))
                (reqMosTap "VSS"   (nth 0 cs) (nth 3 row) 1)
                (reqMosTap "VSS"   (nth 0 cs) (plus (nth 3 row) 0.16) 1)
                (reqMosTap "OUT"   (nth 1 cs) (nth 4 row) 2)
                (reqMosTap "net25" (nth 2 cs) (nth 5 row) 1))))
          (let ((bR (addDummyM1 cv "n33_ckt" (sprintf nil "MD_M16_%d" dIdx) 79.90 ry 4.0e-7 4.0e-6 1.0 "Top")))
            (mkRect cv "M1" (nth 0 bR) 1.0 (nth 2 bR) 20.4))
          (setq dIdx (plus dIdx 1)))))

    ; ---------------------------------------------------------------------
    ; ZONE 3 (RIGHT, X in [86.5, 128.5]): WIDLAR ADJACENT TO M24 + 2-FOLDED RESISTORS + R2!
    ; ---------------------------------------------------------------------
    (let ((iSu1 (addMos cv "p33_ckt" "M_su1" 90.0 65.5 1.5e-5 6.0e-7 1.0 "Bottom")))
      (let ((cs (getMosCandidates iSu1 0.6 "Bottom")))
        (reqMosTap "VDD"   (nth 0 cs) 0.50 1)
        (reqMosTap "net12" (nth 1 cs) 0.50 1)
        (reqMosTap "VSS"   (nth 2 cs) 0.35 1)))

    ; D | M25 | M26 | D at y=53.2 (SAME ROW Y AS M24_3/4 -> ultra-tight matching!)
    ; Strap MD_M25_1 & MD_M25_2 directly on M1 to VDD ring AND bridge M25.S & M26.S (VDD) directly into them!
    (let ((bL (addDummyM1 cv "p33_ckt" "MD_M25_1"  90.0 53.2 1.1e-6 6.0e-6 2.0 "Bottom"))
          (i25 (addMos cv "p33_ckt" "M25" 94.3 53.2 1.1e-6 6.0e-6 2.0 "Bottom"))
          (i26 (addMos cv "p33_ckt" "M26" 98.6 53.2 1.1e-6 6.0e-6 2.0 "Bottom"))
          (bR (addDummyM1 cv "p33_ckt" "MD_M25_2" 102.9 53.2 1.1e-6 6.0e-6 2.0 "Bottom")))
      ; Connect Dummies straight into top/right VDD ring on M1 (clear of M_su1 at x=89.1..105.9, y=64.5..66.5 -> connect MD_M25_2 right into right NW tie bar x=118.4!)
      (mkRect cv "M1" (nth 0 bL) 59.39 (nth 2 bR) 59.62) ; Bridges MD_M25_1 + M25.S + M26.S + MD_M25_2 all to VDD on M1!
      (mkRect cv "M1" (nth 2 bR) 53.5 118.6 54.5)        ; Connects straight into right N-Well VDD tie bar!
      ; Bridge M25.G & M26.G (VBP) together on M1 -> ONE clean tap!
      (mkRect cv "M1" 94.34 52.32 101.30 52.55)
      (let ((c25 (getMosCandidates i25 6.0 "Bottom"))
            (c26 (getMosCandidates i26 6.0 "Bottom")))
        (reqMosTap "net39" (nth 1 c25) 0.50 1)
        (reqMosTap "net41" (nth 1 c26) 0.50 1)
        (setq TAP_REQS (cons (list "VBP" (list (list 97.6 52.36) (list 96.8 52.36) (list 98.4 52.36)) 1 nil) TAP_REQS))))

    ; D | M25c | M26c | D at y=42.2 (centered right below M25/M26!)
    (let ((bL  (addDummyM1 cv "p33_ckt" "MD_M25c_1"  91.0 42.2 5.0e-7 6.0e-6 2.0 "Bottom"))
          (i25c (addMos cv "p33_ckt" "M25c" 94.5 42.2 5.0e-7 6.0e-6 2.0 "Bottom"))
          (i26c (addMos cv "p33_ckt" "M26c" 99.6 42.2 5.0e-7 6.0e-6 2.0 "Bottom"))
          (bR  (addDummyM1 cv "p33_ckt" "MD_M25c_2" 103.0 42.2 5.0e-7 6.0e-6 2.0 "Bottom")))
      ; Strap MD_M25c_1 & MD_M25c_2 straight DOWN on M1 into bottom N-Well VDD ring (y=24.0..24.8)!
      (mkRect cv "M1" (nth 0 bL) 24.4 (nth 2 bL) (nth 3 bL))
      (mkRect cv "M1" (nth 0 bR) 24.4 (nth 2 bR) (nth 3 bR))
      ; Bridge M25c.G & M26c.G (VBP_C) together on M1 (x=94.54..101.20, y=41.32..41.55) -> ONE clean tap!
      (mkRect cv "M1" 94.54 41.32 101.20 41.55)
      (let ((c25c (getMosCandidates i25c 6.0 "Bottom"))
            (c26c (getMosCandidates i26c 6.0 "Bottom")))
        (reqMosTap "net39" (nth 0 c25c) 0.15 1) (reqMosTap "VBP"   (nth 1 c25c) 0.50 1)
        (reqMosTap "net41" (nth 0 c26c) 0.15 1) (reqMosTap "VBN_C" (nth 1 c26c) 0.50 1)
        (setq TAP_REQS (cons (list "VBP_C" (list (list 97.8 41.36) (list 97.0 41.36) (list 98.6 41.36)) 1 nil) TAP_REQS))))

    ; Widlar NMOS M21/M22: 2x3 Centroid + flanking Dummies (y = 2.4 & 8.4)
    ; Bridge all 3 gates in each row horizontally on M1 -> ONLY 1 clean VBN tap per row!
    (let ((wRows (list
                   (list 2.4 "M22_1" "net37" "net38" "M22_2" "net37" "net38" "M22_3" "net37" "net38")
                   (list 8.4 "M22_4" "net37" "net38" "M21"   "VSS"   "net40" "M22_5" "net37" "net38")))
          (dIdx 1))
      (foreach wr wRows
        (let ((ry (nth 0 wr)))
          (let ((bL (addDummyM1 cv "n33_ckt" (sprintf nil "MD_M21_%d" dIdx) 87.5 ry 1.2e-6 4.0e-6 1.0 "Top")))
            (mkRect cv "M1" (nth 0 bL) 1.0 (nth 2 bL) (nth 3 bL)))
          (setq dIdx (plus dIdx 1))
          ; Continuous horizontal M1 gate bar across all 3 units (y = ry + 4.65 .. ry + 4.88)
          (mkRect cv "M1" 90.24 (plus ry 4.65) 112.90 (plus ry 4.88))
          (let ((gPts nil) (gx 91.0))
            (while (leqp gx 112.0)
              (setq gPts (cons (list (snap5 gx) (snap5 (plus ry 4.84))) gPts))
              (setq gx (plus gx 0.90)))
            (setq TAP_REQS (cons (list "VBN" (orderByFrac (reverse gPts) (if (lessp ry 5.0) 0.15 0.85)) 1 nil) TAP_REQS)))
          (foreach tri (list (list (nth 1 wr)  90.2 (nth 2 wr) (nth 3 wr))
                             (list (nth 4 wr)  98.1 (nth 5 wr) (nth 6 wr))
                             (list (nth 7 wr) 106.0 (nth 8 wr) (nth 9 wr)))
            (let ((inst (addMos cv "n33_ckt" (nth 0 tri) (nth 1 tri) ry 1.2e-6 4.0e-6 4.0 "Top"))
                  (off (if (lessp ry 5.0) 0.0 0.12)))
              (let ((cs (getMosCandidates inst 4.0 "Top")))
                (reqMosTap (nth 2 tri) (nth 0 cs) (plus 0.12 off) 1)
                (reqMosTap (nth 3 tri) (nth 1 cs) (plus 0.48 off) 1))))
          (let ((bR (addDummyM1 cv "n33_ckt" (sprintf nil "MD_M21_%d" dIdx) 113.9 ry 1.2e-6 4.0e-6 1.0 "Top")))
            (mkRect cv "M1" (nth 0 bR) 1.0 (nth 2 bR) (nth 3 bR)))
          (setq dIdx (plus dIdx 1)))))

    ; Widlar Cascode M21c/M22c: COMPACT 1x6 SINGLE ROW + flanking Dummies at y=14.5
    ; Bridge all 6 VBN_C gates on M1 -> 1 tap; bridge M22c_1/2.D & M22c_3/4/5.D (VBP_C) on M1 -> 2 clean taps!
    (let ((bL (addDummyM1 cv "n33_ckt" "MD_M21c_1" 86.2 14.5 5.0e-7 4.0e-6 1.0 "Top")))
      (mkRect cv "M1" (nth 0 bL) (nth 1 bL) (nth 2 bL) 20.4))
    (mkRect cv "M1" 88.24 19.15 117.70 19.38) ; Continuous VBN_C M1 gate bar across all 6 units!
    (mkRect cv "M1" 88.00 14.08  97.20 14.31) ; Continuous VBP_C M1 drain bar across M22c_1 & M22c_2!
    (mkRect cv "M1" 103.30 14.08 117.60 14.31); Continuous VBP_C M1 drain bar across M22c_3,4,5!
    (let ((gPts nil) (gx 89.0))
      (while (leqp gx 117.0) (setq gPts (cons (list (snap5 gx) 19.34) gPts)) (setq gx (plus gx 1.0)))
      (setq TAP_REQS (cons (list "VBN_C" (reverse gPts) 1 nil) TAP_REQS)))
    (let ((dPts1 nil) (gx 89.0))
      (while (leqp gx 96.8) (setq dPts1 (cons (list (snap5 gx) 14.12) dPts1)) (setq gx (plus gx 0.8)))
      (setq TAP_REQS (cons (list "VBP_C" (reverse dPts1) 1 nil) TAP_REQS)))
    (let ((dPts2 nil) (gx 104.0))
      (while (leqp gx 117.0) (setq dPts2 (cons (list (snap5 gx) 14.12) dPts2)) (setq gx (plus gx 0.8)))
      (setq TAP_REQS (cons (list "VBP_C" (reverse dPts2) 1 nil) TAP_REQS)))
    (let ((wcList (list
                    (list "M22c_1"  88.2 "net38" nil)
                    (list "M22c_2"  93.3 "net38" nil)
                    (list "M21c"    98.4 "net40" "VBN")
                    (list "M22c_3" 103.5 "net38" nil)
                    (list "M22c_4" 108.6 "net38" nil)
                    (list "M22c_5" 113.7 "net38" nil))))
      (foreach wc wcList
        (let ((inst (addMos cv "n33_ckt" (nth 0 wc) (nth 1 wc) 14.5 5.0e-7 4.0e-6 4.0 "Top")))
          (let ((cs (getMosCandidates inst 4.0 "Top")))
            (reqMosTap (nth 2 wc) (nth 0 cs) 0.15 1)
            (when (nth 3 wc) (reqMosTap (nth 3 wc) (nth 1 cs) 0.50 1))))))
    (let ((bR (addDummyM1 cv "n33_ckt" "MD_M21c_2" 118.70 14.5 5.0e-7 4.0e-6 1.0 "Top")))
      (mkRect cv "M1" (nth 0 bR) (nth 1 bR) (nth 2 bR) 20.4))

    ; Far-Right Resistor & Startup Column (shifted slightly right so AA_3=0 at 118.7 & zero M2 collision!)
    (let ((mRnwaa (dbOpenCellViewByType "smic18mmrf" "rnwaa_ckt" "layout" nil "r"))
          (mRppo  (dbOpenCellViewByType "smic18mmrf" "rpposab_ckt" "layout" nil "r")))
      (let ((r2 (dbCreateParamInst cv mRnwaa "R2" (list 124.8 5.6) "R0" 1
                  (list (list "segW" "float" 2.1e-6) (list "segL" "float" 1.015e-5) (list "segments" "int" 1)
                        (list "topTap" "boolean" "TRUE") (list "bottomTap" "boolean" "TRUE")
                        (list "leftTap" "boolean" "TRUE") (list "rightTap" "boolean" "TRUE")))))
        ; Connect R2.MINUS (y=16.56) straight UP on M1 to R2.B (y=18.62, VSS) -> ZERO M2 needed for R2.MINUS!
        (mkRect cv "M1" 125.60 16.45 126.05 18.70)
        (reqPinTapFrac "net37" r2 "PLUS" 0.10 1)
        (reqPinTapFrac "VSS"   r2 "B"    0.50 1))

      (let ((rcn (dbCreateParamInst cv mRppo "R_cn" (list 124.8 30.2) "R0" 1
                   (list (list "segW" "float" 1.0e-6) (list "segL" "float" 1.4e-5) (list "segments" "int" 2)
                         (list "leftDummy" "boolean" "TRUE") (list "rightDummy" "boolean" "TRUE")))))
        (reqPinTapFrac "VBN_C" rcn "PLUS"  0.50 1)
        (reqPinTapFrac "VBN"   rcn "MINUS" 0.50 1))

      (let ((rcp (dbCreateParamInst cv mRppo "R_cp" (list 124.8 47.4) "R0" 1
                   (list (list "segW" "float" 1.0e-6) (list "segL" "float" 1.7e-5) (list "segments" "int" 2)
                         (list "leftDummy" "boolean" "TRUE") (list "rightDummy" "boolean" "TRUE")))))
        (reqPinTapFrac "VBP"   rcp "PLUS"  0.50 1)
        (reqPinTapFrac "VBP_C" rcp "MINUS" 0.50 1))
      (dbClose mRnwaa)
      (dbClose mRppo))

    ; M_su2 (x=122.8) & M_su3 (x=127.0): strap BOTH Sources straight into VSS on M1 (M_su2->P-Sub bar, M_su3->R2.B)!
    (let ((iSu2 (addMos cv "n33_ckt" "M_su2" 122.8 20.6 5.0e-7 4.0e-6 1.0 "Top")))
      (mkRect cv "M1" 122.72 25.25 123.42 25.65)
      (mkRect cv "M1" 121.0 20.65 122.65 21.15) ; M_su2.S -> P-Sub VSS bar at x=121.2!
      (let ((cs (getMosCandidates iSu2 4.0 "Top")))
        (reqMosTap "net12" (nth 1 cs) 0.50 1)
        (reqDirectPoint "VBN" 123.05 25.45 nil)))
    (let ((iSu3 (addMos cv "n33_ckt" "M_su3" 127.0 20.6 5.0e-7 2.0e-6 1.0 "Top")))
      (mkRect cv "M1" 126.92 23.25 129.15 23.65)
      ; M_su3.S (x=126.62..126.85, y=20.64..22.96) straight DOWN on M1 into R2.B ring (y=18.5..18.7, x=123..128.7)!
      (mkRect cv "M1" 126.62 18.55 126.85 20.75)
      (let ((cs (getMosCandidates iSu3 2.0 "Top")))
        (reqMosTap "VBP_C" (nth 1 cs) 0.50 1)
        (setq TAP_REQS (cons (list "net12" (list (list 128.90 23.45) (list 128.70 23.45)) 1 nil) TAP_REQS))))

    ; ---------------------------------------------------------------------
    ; MERGE CONTINUOUS SP / SN / DG ACROSS FULL PCELL ENVELOPES (SP_2=SN_2=DG_2=0!)
    ; ---------------------------------------------------------------------
    (mkRect cv "SP"  3.5 53.6 42.0 69.0)   ; M23 2x3 + dummies
    (mkRect cv "SP"  1.7 25.0 43.8 52.8)   ; M17/M20 4x2 + dummies (covers down to y0-0.98=25.02!)
    (mkRect cv "SP" 46.1 36.6 86.4 67.6)   ; M24 2x4 + dummies
    (mkRect cv "SP" 89.1 52.2 106.6 59.8)  ; M25/26 + dummies
    (mkRect cv "SP" 90.1 41.2 105.5 48.8)  ; M25c/26c + dummies
    (mkRect cv "DG"  1.4 25.0 107.0 69.2)  ; Continuous 3.3V DG over ALL PMOS!

    (mkRect cv "SN"  0.8 11.7 45.2 18.2)   ; M15c/14c + dummies (covers up to y0+fw+0.98=18.18!)
    (mkRect cv "SN"  3.7  2.3 41.3 10.3)   ; M15/14 + dummies (covers up to 10.28!)
    (mkRect cv "SN" 50.5  2.7 81.2 15.2)   ; M16 2x2 + dummies
    (mkRect cv "SN" 86.7  1.9 116.0 13.4)  ; M21/22 + dummies
    (mkRect cv "SN" 85.4 14.0 120.0 19.5)  ; M21c/22c + dummies
    (mkRect cv "DG"  0.6  1.9 120.3 19.6)  ; Continuous 3.3V DG over ALL NMOS!

    ; ---------------------------------------------------------------------
    ; SINGLE CLEAN RECTANGULAR TOP N-WELL + 4-SIDED MERGED-CORNER GUARD RINGS!
    ; ---------------------------------------------------------------------
    (mkRect cv "NW" -0.4 23.2 119.6 71.4)
    ; 4-sided N-Well Tie Ring (VDD) — bottom bar at y=23.7..24.5 (>=0.42um clear of M17_4 gate via -> M1_2=0!)
    (mkTieBar cv tf  0.2  70.0 119.0 70.8 t)
    (mkTieBar cv tf  0.2  23.7 119.0 24.5 t)
    (mkTieBar cv tf  0.2  23.7   1.0 70.8 t)
    (mkTieBar cv tf 118.2 23.7 119.0 70.8 t)
    (foreach gx (list 12.0 34.0 60.0 88.0 116.0)
      (setq TAP_REQS (cons (list "VDD" (list (list gx 70.4) (list (plus gx 1.0) 70.4) (list (difference gx 1.0) 70.4)) 1 nil) TAP_REQS)))

    ; 4-sided Bottom P-Sub Tie Ring (VSS) — shifted right to x=120.9..121.7 (>=0.7um clear of MD_M21c_2!)
    (mkTieBar cv tf -0.4   0.4 121.7  1.2 nil)
    (mkTieBar cv tf -0.4  20.0 121.7 20.8 nil)
    (mkTieBar cv tf -0.4   0.4   0.4 20.8 nil)
    (mkTieBar cv tf 120.9  0.4 121.7 20.8 nil)
    (foreach gx (list 12.0 34.0 60.0 88.0 116.0)
      (setq TAP_REQS (cons (list "VSS" (list (list gx 0.8) (list (plus gx 1.0) 0.8) (list (difference gx 1.0) 0.8)) 1 nil) TAP_REQS)))

    ; ---------------------------------------------------------------------
    ; TOP-LAYER 2x2 SQUARE MIM CAPACITOR C1 (26.2 x 26.2 um x 4 = 2.66 pF!)
    ; ---------------------------------------------------------------------
    (let ((mMim (dbOpenCellViewByType "smic18mmrf" "mim_ckt" "layout" nil "r"))
          (cIdx 1))
      (foreach cy (list 2.6 36.6)
        (foreach cx (list 48.0 77.6)
          (dbCreateParamInst cv mMim (sprintf nil "C1_%d" cIdx) (list cx cy) "R0" 1
            (list (list "w" "float" 2.62e-5) (list "l" "float" 2.62e-5)))
          (mkRect cv "M6" 43.8 (plus cy 0.4) (plus cx 0.5) (plus cy 2.8))
          (mkRect cv "M6" (plus cx 25.5) (plus cy 27.0) 108.5 (plus cy 30.6))
          (when (greaterp cx 60.0)
            (mkRect cv "M6" (plus 48.0 25.5) (plus cy 0.4) (plus cx 0.5) (plus cy 2.8)))
          (when (lessp cx 60.0)
            (mkRect cv "M6" (plus cx 25.5) (plus cy 27.0) (plus 77.6 0.5) (plus cy 30.6)))
          (setq cIdx (plus cIdx 1))))
      (dbClose mMim)

      ; Left M6 bus for C1.PLUS (net24) -> 3x3 via stack at (44.7, 22.4) (>= 0.8um clear of net25 at 19.8!)
      (mkRect cv "M6" 43.8 3.0 45.6 39.4)
      (mkRect cv "M5" 43.4 21.0 46.0 23.8)
      (mkRect cv "M4" 43.4 21.0 46.0 23.8)
      (mkRect cv "M3" 43.4 21.0 46.0 23.8)
      (mkViaStack cv tf 44.7 22.4 3 6 3 3)
      (reqDirectPoint "net24" 44.7 22.4 t)

      ; Right M6 bus for C1.MINUS (OUT) -> 3x3 via stack at (107.5, 32.0)
      (mkRect cv "M6" 106.5 29.6 108.5 67.2)
      (mkRect cv "M5" 106.2 30.6 108.8 33.4)
      (mkRect cv "M4" 106.2 30.6 108.8 33.4)
      (mkRect cv "M3" 106.2 30.6 108.8 33.4)
      (mkViaStack cv tf 107.5 32.0 3 6 3 3)
      (reqDirectPoint "OUT" 107.5 32.0 t))

    ; ---------------------------------------------------------------------
    ; CLEAN STRUCTURED 3-STAGE ROUTER (Central Bus Highway + Local M2/M3!)
    ; ---------------------------------------------------------------------
    (let ((trackInfo  (makeTable "ti" nil))
          (m3Bounds   (makeTable "m3b" nil))
          (usedM2     nil)
          (usedV2     nil)
          (usedM4     (list
                        (list 43.0 20.6 46.4 24.2 "net24")
                        (list 105.8 30.2 109.2 33.8 "OUT")))
          (usedV3     (list
                        (list 43.2 20.8 46.2 24.0)
                        (list 106.0 30.4 109.0 33.6)))
          (pinKeep    nil)
          (netOrder   (list
                        (list "VDD"    73.0  2.8  0.80)
                        (list "VSS"    -1.8  2.8  0.80)
                        (list "VBP"    68.8  0.6  0.40)
                        (list "net39"  61.2  0.5  0.36)
                        (list "net41"  59.6  0.5  0.36)
                        (list "net21"  53.6  0.8  0.50)
                        (list "VBP_C"  40.2  0.5  0.36)
                        (list "OUT"    32.0  2.2  0.80)
                        ; Central Structured Highway (>= 1.0um gap everywhere!)
                        (list "VIP"    29.2  0.5  0.36)
                        (list "VIN"    27.6  0.5  0.36)
                        (list "VBN_C"  26.0  0.5  0.36)
                        (list "VBN"    24.4  0.5  0.36)
                        (list "net24"  22.4  1.6  0.70)
                        (list "net25"  19.8  0.6  0.40)
                        (list "N_M15D" 18.0  0.5  0.36)
                        ; Bottom Local Buses
                        (list "net12"  16.2  0.4  0.36)
                        (list "net40"  14.6  0.5  0.36)
                        (list "net38"  11.6  0.5  0.36)
                        (list "net36"   9.8  0.5  0.36)
                        (list "net37"   1.6  0.6  0.40))))

      (foreach nt netOrder (setarray trackInfo (car nt) nt))

      (procedure (hasBoxConflict segList x1 y1 x2 y2 netName mDiff mSame)
        (let ((hit nil))
          (foreach s segList
            (when (null hit)
              (let ((m (if (equal (nth 4 s) netName) mSame mDiff)))
                (when (and (greaterp m -0.5)
                           (lessp x1 (plus (nth 2 s) m))
                           (greaterp x2 (difference (nth 0 s) m))
                           (lessp y1 (plus (nth 3 s) m))
                           (greaterp y2 (difference (nth 1 s) m)))
                  (setq hit t)))))
          hit))

      (procedure (hasViaConflict vList x1 y1 x2 y2 margin)
        (let ((hit nil))
          (foreach v vList
            (when (null hit)
              (when (and (lessp x1 (plus (nth 2 v) margin))
                         (greaterp x2 (difference (nth 0 v) margin))
                         (lessp y1 (plus (nth 3 v) margin))
                         (greaterp y2 (difference (nth 1 v) margin)))
                (setq hit t))))
          hit))

      (procedure (hitsOtherM3Track cy netName)
        (let ((hit nil))
          (foreach nt netOrder
            (when (and (null hit) (not (equal (nth 0 nt) netName)))
              (let ((yt (nth 1 nt)) (wt (nth 2 nt)))
                (when (lessp (abs (difference cy yt)) (plus (quotient wt 2.0) 0.65))
                  (setq hit t)))))
          hit))

      (procedure (addM3X netName x)
        (let ((cur (arrayref m3Bounds netName)))
          (if (null cur)
            (setarray m3Bounds netName (list x x))
            (setarray m3Bounds netName (list (min x (car cur)) (max x (cadr cur)))))))

      (foreach req TAP_REQS
        (let ((nName (nth 0 req)) (cands (nth 1 req)) (isDirectM3 (nth 3 req)))
          (when (and (null isDirectM3) (equal (length cands) 1))
            (let ((cx0 (car (car cands))) (cy0 (cadr (car cands))))
              (setq pinKeep (cons (list (difference cx0 0.28) (difference cy0 0.28)
                                        (plus cx0 0.28) (plus cy0 0.28) nName) pinKeep))))))

      (let ((sortedReqs (sort (copy TAP_REQS)
                          (lambda (a b) (lessp (length (nth 1 a)) (length (nth 1 b))))))
            (m2Count 0) (m4Count 0) (unresolvedCount 0))
        (foreach req sortedReqs
          (let ((nName (nth 0 req)) (cands (nth 1 req)) (nViaCol (nth 2 req)) (isDirectM3 (nth 3 req)))
            (let ((nt (arrayref trackInfo nName)))
              (let ((yTrk (nth 1 nt)) (wTrk (nth 2 nt)) (wM2 (nth 3 nt)))
                (let ((halfW (quotient wM2 2.0))
                      (nV3 (if (greaterp wTrk 1.2) 2 1)))
                  (let ((vHalf (if (equal nV3 2) 0.42 0.16)))
                    (if isDirectM3
                      (addM3X nName (car (car cands)))
                      (let ((chosen nil))
                        (foreach c cands
                          (when (null chosen)
                            (let ((cx (car c)) (cy (cadr c)))
                              (let ((hw (max halfW (plus 0.19 (times 0.28 (difference nViaCol 1))) (plus vHalf 0.08)))
                                    (yLo (min cy yTrk)) (yHi (max cy yTrk)))
                                (when (lessp (difference yHi yLo) 0.72)
                                  (let ((mid (quotient (plus yLo yHi) 2.0)))
                                    (setq yLo (difference mid 0.36))
                                    (setq yHi (plus mid 0.36))))
                                (let ((x1 (difference cx hw)) (x2 (plus cx hw))
                                      (y1 (difference yLo 0.26)) (y2 (plus yHi 0.26)))
                                  (when (and (null (hasBoxConflict usedM2 x1 y1 x2 y2 nName 0.46 0.36))
                                             (null (hasBoxConflict pinKeep x1 y1 x2 y2 nName 0.46 -1.0))
                                             (null (hasViaConflict usedV2 (difference cx vHalf) (difference yTrk vHalf) (plus cx vHalf) (plus yTrk vHalf) 0.38)))
                                    (setq chosen (list cx cy yLo yHi hw))))))))
                        (if chosen
                          (let ((cx (nth 0 chosen)) (cy (nth 1 chosen))
                                (yLo (nth 2 chosen)) (yHi (nth 3 chosen)) (hw (nth 4 chosen)))
                            (mkVia cv tf "M2_M1" cx cy 1 nViaCol)
                            (mkRect cv "M2" (difference cx halfW) (difference yLo 0.24)
                                            (plus cx halfW) (plus yHi 0.24))
                            (mkVia cv tf "M3_M2" cx yTrk nV3 nV3)
                            (addM3X nName cx)
                            (setq usedM2 (cons (list (difference cx hw) (difference yLo 0.26)
                                                     (plus cx hw) (plus yHi 0.26) nName) usedM2))
                            (setq usedV2 (cons (list (difference cx vHalf) (difference yTrk vHalf)
                                                     (plus cx vHalf) (plus yTrk vHalf)) usedV2))
                            (setq m2Count (plus m2Count 1)))
                          (let ((m4ok nil))
                            (foreach c cands
                              (when (null m4ok)
                                (let ((cx (car c)) (cy (cadr c)))
                                  (foreach dy (list 0.0 0.90 -0.90 1.80 -1.80 2.70 -2.70)
                                    (when (null m4ok)
                                      (let ((yHop (snap5 (plus cy dy))))
                                        (when (geqp (abs (difference yHop yTrk)) 0.85)
                                          (let ((m2y1 (difference (min cy yHop) 0.26))
                                                (m2y2 (plus (max cy yHop) 0.26))
                                                (m4y1 (difference (min yHop yTrk) 0.28))
                                                (m4y2 (plus (max yHop yTrk) 0.28)))
                                            (when (lessp (difference m2y2 m2y1) 0.56)
                                              (let ((mid (quotient (plus m2y1 m2y2) 2.0)))
                                                (setq m2y1 (difference mid 0.28))
                                                (setq m2y2 (plus mid 0.28))))
                                            (when (lessp (difference m4y2 m4y1) 0.72)
                                              (let ((mid (quotient (plus m4y1 m4y2) 2.0)))
                                                (setq m4y1 (difference mid 0.36))
                                                (setq m4y2 (plus mid 0.36))))
                                            (when (and (null (hitsOtherM3Track yHop nName))
                                                       (null (hasBoxConflict usedM2 (difference cx 0.28) m2y1 (plus cx 0.28) m2y2 nName 0.44 0.36))
                                                       (null (hasBoxConflict usedM4 (difference cx 0.24) m4y1 (plus cx 0.24) m4y2 nName 0.44 0.38))
                                                       (null (hasViaConflict usedV2 (difference cx 0.16) (difference yHop 0.16) (plus cx 0.16) (plus yHop 0.16) 0.38))
                                                       (null (hasViaConflict usedV3 (difference cx 0.16) (difference yHop 0.16) (plus cx 0.16) (plus yHop 0.16) 0.38))
                                                       (null (hasViaConflict usedV3 (difference cx 0.16) (difference yTrk 0.16) (plus cx 0.16) (plus yTrk 0.16) 0.38)))
                                              (setq m4ok (list cx cy yHop m2y1 m2y2 m4y1 m4y2)))))))))))
                            (if m4ok
                              (let ((cx (nth 0 m4ok)) (cy (nth 1 m4ok)) (yHop (nth 2 m4ok))
                                    (m2y1 (nth 3 m4ok)) (m2y2 (nth 4 m4ok))
                                    (m4y1 (nth 5 m4ok)) (m4y2 (nth 6 m4ok)))
                                (mkVia cv tf "M2_M1" cx cy 1 1)
                                (mkRect cv "M2" (difference cx 0.25) m2y1 (plus cx 0.25) m2y2)
                                (mkVia cv tf "M3_M2" cx yHop 1 1)
                                (mkRect cv "M3" (difference cx 0.26) (difference yHop 0.26) (plus cx 0.26) (plus yHop 0.26))
                                (mkVia cv tf "M4_M3" cx yHop 1 1)
                                (mkRect cv "M4" (difference cx 0.24) m4y1 (plus cx 0.24) m4y2)
                                (mkVia cv tf "M4_M3" cx yTrk 1 1)
                                (addM3X nName cx)
                                (setq usedM2 (cons (list (difference cx 0.26) m2y1 (plus cx 0.26) m2y2 nName) usedM2))
                                (setq usedV2 (cons (list (difference cx 0.16) (difference yHop 0.16) (plus cx 0.16) (plus yHop 0.16)) usedV2))
                                (setq usedM4 (cons (list (difference cx 0.24) m4y1 (plus cx 0.24) m4y2 nName) usedM4))
                                (setq usedV3 (cons (list (difference cx 0.16) (difference yHop 0.16) (plus cx 0.16) (plus yHop 0.16)) usedV3))
                                (setq usedV3 (cons (list (difference cx 0.16) (difference yTrk 0.16) (plus cx 0.16) (plus yTrk 0.16)) usedV3))
                                (setq m4Count (plus m4Count 1))
                                (fprintf fp "  M4_BYPASS net=%s at (%.2f,%.2f) yHop=%.2f -> yTrk=%.2f\n" nName cx cy yHop yTrk))
                              (progn
                                (setq unresolvedCount (plus unresolvedCount 1))
                                (fprintf fp "  UNRESOLVED net=%s cand0=%L\n" nName (car cands))))))))))))))

        ; Draw all M3 horizontal trunks
        (foreach nt netOrder
          (let ((nName (nth 0 nt)) (yTrk (nth 1 nt)) (wTrk (nth 2 nt)))
            (let ((bnds (arrayref m3Bounds nName)))
              (when bnds
                (let ((minX (car bnds)) (maxX (cadr bnds)))
                  (when (equal nName "VDD") (setq minX -0.4) (setq maxX 129.0))
                  (when (equal nName "VSS") (setq minX -0.4) (setq maxX 129.0))
                  (when (lessp (difference maxX minX) 0.60)
                    (setq minX (difference minX 0.30))
                    (setq maxX (plus maxX 0.30)))
                  (mkRect cv "M3" (difference minX 0.35) (difference yTrk (quotient wTrk 2.0))
                                  (plus maxX 0.35) (plus yTrk (quotient wTrk 2.0))))))))

        (fprintf fp "ROUTER v3.2 SUMMARY: directM2=%d cleanM4=%d unresolved=%d\n"
          m2Count m4Count unresolvedCount)))

    ; ---------------------------------------------------------------------
    ; TOP-LEVEL LVS PORTS
    ; ---------------------------------------------------------------------
    (let ((ports (list
                   (list "VDD"  64.0  73.0)
                   (list "VSS"  64.0  -1.8)
                   (list "OUT" 107.5  32.0)
                   (list "VIP"  22.7  29.2)
                   (list "VIN"  16.0  27.6))))
      (foreach pt ports
        (let ((pName (car pt)) (px (cadr pt)) (py (caddr pt)))
          (dbCreateLabel cv (list "M3TXT" "drawing") (list (snap5 px) (snap5 py)) pName "centerCenter" "R0" "stick" 0.8)
          (dbCreateLabel cv (list "M3" "drawing")    (list (snap5 px) (snap5 py)) pName "centerCenter" "R0" "stick" 0.8)
          (let ((net (dbMakeNet cv pName)))
            (let ((term (dbCreateTerm net pName (if (equal pName "OUT") "output" "input")))
                  (pFig (mkRect cv "M3" (difference px 0.5) (difference py 0.5) (plus px 0.5) (plus py 0.5))))
              (dbCreatePin net pFig))))))

    (let ((ok (dbSave cv)))
      (fprintf fp "BUILT v3.2 IP/2stageAmp/layout save=%L bBox=%L insts=%d shapes=%d vias=%d\n"
        ok (getq cv bBox) (length (getq cv instances)) (length (getq cv shapes)) (length (getq cv vias))))
    (dbClose cv))
  t)
(close fp)
(exit)
