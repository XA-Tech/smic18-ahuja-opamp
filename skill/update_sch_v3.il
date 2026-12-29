; =========================================================================
; Update IP/2stageAmp/schematic for v3 Compact Layout (exact fix_cdf_opt.il PAS CDF API)
; =========================================================================
(procedure (runInitProc cdf)
  (let ((ip (getq cdf formInitProc)))
    (when (and (stringp ip) (not (equal ip "")))
      (errset (evalstring (strcat ip "(cdfgData)")) t))))

(procedure (runDoneProc cdf)
  (let ((dp (getq cdf doneProc)))
    (when (and (stringp dp) (not (equal dp "")))
      (errset (evalstring (strcat dp "(cdfgData)")) t))))

(procedure (setParamAndCB cdf pName val)
  (let ((p (cdfFindParamByName cdf pName)))
    (when p
      (putpropq p val value)
      (let ((cb (getq p callback)))
        (when (and (stringp cb) (not (equal cb "")))
          (errset (evalstring cb) t))))))

(procedure (updateMosObj inst lStr fwStr fingStr mStr)
  (when inst
    (setq cdfgData (cdfGetInstCDF inst))
    (runInitProc cdfgData)
    (setParamAndCB cdfgData "l" lStr)
    (setParamAndCB cdfgData "fw" fwStr)
    (setParamAndCB cdfgData "fingers" fingStr)
    (setParamAndCB cdfgData "m" mStr)
    (runDoneProc cdfgData)))

(procedure (updateRes cv instName segWStr segLStr segInt mStr)
  (let ((inst (dbFindAnyInstByName cv instName)))
    (when inst
      (setq cdfgData (cdfGetInstCDF inst))
      (runInitProc cdfgData)
      (setParamAndCB cdfgData "segW" segWStr)
      (setParamAndCB cdfgData "segL" segLStr)
      (setParamAndCB cdfgData "segments" segInt)
      (setParamAndCB cdfgData "m" mStr)
      (runDoneProc cdfgData))))

(procedure (updateMim cv instName wStr lStr mStr)
  (let ((inst (dbFindAnyInstByName cv instName)))
    (when inst
      (setq cdfgData (cdfGetInstCDF inst))
      (runInitProc cdfgData)
      (setParamAndCB cdfgData "w" wStr)
      (setParamAndCB cdfgData "l" lStr)
      (setParamAndCB cdfgData "m" mStr)
      (runDoneProc cdfgData))))

(setq fp (outfile "/tmp/opt_2stage/update_sch_v3.log" "w"))

(errset
  (let ((cv (dbOpenCellViewByType "IP" "2stageAmp" "schematic" nil "a")))
    ; Update C1 (2x2 26.2u), R_cp (2x17u), R_cn (2x14u)
    (updateMim cv "C1"   "26.2u" "26.2u" "4")
    (updateRes cv "R_cp" "1u"    "17u"   2 "1")
    (updateRes cv "R_cn" "1u"    "14u"   2 "1")
    (fprintf fp "Updated C1, R_cp, R_cn cleanly!\n")

    ; Remove any old MD_* dummy instances + their bottom-region wires (y < -4.5) cleanly
    (foreach inst (copy (getq cv instances))
      (when (rexMatchp "^MD_" (getq inst name))
        (dbDeleteObject inst)))
    (foreach sh (copy (getq cv shapes))
      (let ((bb (getq sh bBox)))
        (when (and bb (lessp (yCoord (upperRight bb)) -4.0))
          (dbDeleteObject sh))))

    ; Add all 11 tied-off Dummy MOSFET groups (G=S=D=B=VDD/VSS) cleanly at y=-5.5 & -7.0
    (procedure (addDummyMos cell instName x y lStr fwStr nfStr mStr netName)
      (let ((mst (dbOpenCellViewByType "smic18mmrf" cell "symbol" nil "r")))
        (let ((inst (dbCreateInst cv mst instName (list x y) "R0")))
          (dbClose mst)
          (updateMosObj inst lStr fwStr nfStr mStr)
          (let ((tx (xCoord (getq inst xy))) (ty (yCoord (getq inst xy))))
            (foreach tm (getq (getq inst master) terminals)
              (let ((pn (car (getq tm pins))))
                (when pn
                  (let ((bb (getq (getq pn fig) bBox)))
                    (let ((px (plus tx (quotient (plus (xCoord (lowerLeft bb)) (xCoord (upperRight bb))) 2.0)))
                          (py (plus ty (quotient (plus (yCoord (lowerLeft bb)) (yCoord (upperRight bb))) 2.0))))
                      (let ((wObj (car (schCreateWire cv "draw" "full" (list (list px py) (list (plus px 0.125) py)) 0.0625 0.0625 0.0))))
                        (when wObj
                          (schCreateWireLabel cv wObj (list (plus px 0.0625) py) netName "centerCenter" "R0" "stick" 0.05 nil)))))))))
          (fprintf fp "Dummy %s (%s) L=%s fw=%s nf=%s m=%s -> %s\n" instName cell lStr fwStr nfStr mStr netName)
          inst)))

    (let ((pDums (list
                   (list "MD_M24_C" "1.1u"  "6u"   "10" "1")
                   (list "MD_M24_E" "1.1u"  "6u"   "1"  "8")
                   (list "MD_M17"   "650n"  "5.2u" "1"  "8")
                   (list "MD_M23"   "2.5u"  "6u"   "1"  "4")
                   (list "MD_M25"   "1.1u"  "6u"   "2"  "2")
                   (list "MD_M25c"  "500n"  "6u"   "2"  "2")))
          (nDums (list
                   (list "MD_M14c"  "380n"  "5u"   "1"  "2")
                   (list "MD_M14"   "1.2u"  "6.5u" "1"  "2")
                   (list "MD_M16"   "400n"  "4u"   "1"  "4")
                   (list "MD_M21"   "1.2u"  "4u"   "1"  "4")
                   (list "MD_M21c"  "500n"  "4u"   "1"  "2")))
          (xi 0.0))
      (foreach d pDums
        (addDummyMos "p33_ckt" (nth 0 d) xi -5.5 (nth 1 d) (nth 2 d) (nth 3 d) (nth 4 d) "VDD")
        (setq xi (plus xi 1.5)))
      (setq xi 0.0)
      (foreach d nDums
        (addDummyMos "n33_ckt" (nth 0 d) xi -7.0 (nth 1 d) (nth 2 d) (nth 3 d) (nth 4 d) "VSS")
        (setq xi (plus xi 1.5))))

    (let ((chk (schCheck cv)) (ok (dbSave cv)))
      (fprintf fp "schCheck=%L dbSave=%L\n" chk ok))
    (dbClose cv))
  t)
(close fp)
(exit)
