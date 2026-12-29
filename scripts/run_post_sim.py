import os, re, math, cmath, subprocess, time, json, concurrent.futures

MODEL_FILE = os.environ.get("PDK_MODEL_FILE", "/path/to/smic18mmrf_model.scs")
PEX_RAW = os.environ.get("PEX_NETLIST", "./pv/2stageAmp.pex.scs")
PEX_CLEAN = os.environ.get("PEX_CLEAN", "./pv/2stageAmp.pex.clean.scs")
WORK_DIR = os.environ.get("SIM_WORK_DIR", "./post_sim_final")
os.makedirs(WORK_DIR, exist_ok=True)

with open(PEX_RAW, "r") as f:
    txt = f.read()

clean_txt = re.sub(r"\b(N33_CKT|P33_CKT|RNWAA_CKT|RPPOSAB_CKT|MIM_CKT)\b", lambda m: m.group(1).lower(), txt)
clean_txt = re.sub(r"\bPARASITIC_NWDIO\b", "nwdio", clean_txt)
with open(PEX_CLEAN, "w") as f:
    f.write(clean_txt)

with open(PEX_RAW + ".pex") as f: pex_lines = f.read()
with open(PEX_RAW + ".2STAGEAMP.pxi") as f: pxi_lines = f.read()
n_res = len(re.findall(r"^\s*r", pex_lines, re.M))
n_cap = len(re.findall(r"^\s*c", pex_lines, re.M)) + len(re.findall(r"^\s*c", pxi_lines, re.M))
print(f"FINAL PEX EXTRACTED PARASITICS: R={n_res}, C+CC={n_cap}")

def parse_dc(path):
    with open(path, "r", errors="ignore") as f: text = f.read()
    m = re.search(r"\nVALUE\n(.*)\nEND", text, re.S)
    if not m: return {}
    d = {}
    for line in m.group(1).splitlines():
        mm = re.match(r'^"([^"]+)"\s+"[^"]+"\s+([^\s]+)', line.strip())
        if mm:
            try: d[mm.group(1)] = float(mm.group(2))
            except: pass
    return d

def parse_psf_sweep(path):
    with open(path, "r", errors="ignore") as f: text = f.read()
    m = re.search(r"\nVALUE\n(.*)\nEND", text, re.S)
    if not m: return {}
    data = {}
    for line in m.group(1).splitlines():
        s = line.strip()
        if not s: continue
        if s.startswith('"freq"') or s.startswith('"time"'):
            data.setdefault("_x", []).append(float(s.split()[-1]))
        else:
            mc = re.match(r'^"([^"]+)"\s+\(([^\s\)]+)\s+([^\s\)]+)\)', s)
            if mc:
                data.setdefault(mc.group(1), []).append(complex(float(mc.group(2)), float(mc.group(3))))
            else:
                mr = re.match(r'^"([^"]+)"\s+([^\s]+)$', s)
                if mr:
                    try: data.setdefault(mr.group(1), []).append(float(mr.group(2)))
                    except: pass
    return data

def eval_corner(args):
    corner, vdd, temp = args
    tag = f"{corner}_{int(round(vdd*100))}_{'m40' if temp<0 else temp}"
    cdir = os.path.join(WORK_DIR, tag)
    os.makedirs(cdir, exist_ok=True)
    raw = os.path.join(cdir, "sim.raw")

    scs = f"""simulator lang=spectre
global 0
include "{MODEL_FILE}" section={corner}
include "{PEX_CLEAN}"

// 1) Open-loop AC (20pF + 1e6H/1e6F unity DC feedback)
VDD_OL (vdd_ol 0) vsource dc={vdd} type=dc
VSS_OL (vss_ol 0) vsource dc=0 type=dc
VCM_OL (vcm_ol 0) vsource dc={vdd/2:.4f} mag=1 type=dc
XAMP_OL (out_ol vss_ol vdd_ol vin_ol vcm_ol) \\2stageAmp
LF (out_ol vin_ol) inductor l=1e6
CF (vin_ol 0) capacitor c=1e6
CL_OL (out_ol 0) capacitor c=20p

// 2) CMRR
VDD_CM (vdd_cm 0) vsource dc={vdd} type=dc
VSS_CM (vss_cm 0) vsource dc=0 type=dc
VCM_AC (vcm_ac 0) vsource dc={vdd/2:.4f} mag=1 type=dc
XAMP_CM (out_cm vss_cm vdd_cm vin_cm vcm_ac) \\2stageAmp
L_CM (out_cm vin_cm) inductor l=1e6
C_CM (vin_cm vcm_ac) capacitor c=1e6
CL_CM (out_cm 0) capacitor c=20p

// 3) PSRR+
VDD_PP (vdd_pp 0) vsource dc={vdd} mag=1 type=dc
VSS_PP (vss_pp 0) vsource dc=0 type=dc
VCM_PP (vcm_pp 0) vsource dc={vdd/2:.4f} type=dc
XAMP_PP (out_pp vss_pp vdd_pp vin_pp vcm_pp) \\2stageAmp
L_PP (out_pp vin_pp) inductor l=1e6
C_PP (vin_pp 0) capacitor c=1e6
CL_PP (out_pp 0) capacitor c=20p

// 4) PSRR-
VDD_PN (vdd_pn 0) vsource dc={vdd} type=dc
VSS_PN (vss_pn 0) vsource dc=0 mag=1 type=dc
VCM_PN (vcm_pn 0) vsource dc={vdd/2:.4f} type=dc
XAMP_PN (out_pn vss_pn vdd_pn vin_pn vcm_pn) \\2stageAmp
L_PN (out_pn vin_pn) inductor l=1e6
C_PN (vin_pn 0) capacitor c=1e6
CL_PN (out_pn 0) capacitor c=20p

simulatorOptions options reltol=1e-4 vabstol=1e-7 iabstol=1e-13 temp={temp} tnom=27 scalem=1.0 scale=1.0 gmin=1e-12 rforce=1 maxnotes=5 maxwarns=5 digits=5 cols=80
dcOp dc maxiters=150 maxsteps=10000
ac ac start=1 stop=500M dec=25
save VDD_OL:p out_ol out_cm out_pp out_pn
"""
    scs_path = os.path.join(cdir, "test.scs")
    with open(scs_path, "w") as f: f.write(scs)

    p = subprocess.run(
        ["spectre", "-format", "psfascii", "-raw", raw, "+log", os.path.join(cdir, "spectre.log"), scs_path],
        cwd=cdir, stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True
    )
    if p.returncode != 0:
        return {"tag": tag, "err": f"rc={p.returncode}"}

    dc = parse_dc(os.path.join(raw, "dcOp.dc"))
    ac = parse_psf_sweep(os.path.join(raw, "ac.ac"))
    idd = abs(dc.get("VDD_OL:p", 0.0))
    pwr_mw = idd * vdd * 1e3

    freqs, v_ol, v_cm, v_pp, v_pn = ac["_x"], ac["out_ol"], ac["out_cm"], ac["out_pp"], ac["out_pn"]
    mags = [20*math.log10(max(abs(z), 1e-30)) for z in v_ol]
    phases = [math.degrees(cmath.phase(z)) for z in v_ol]
    unw = [phases[0]]
    for ph in phases[1:]:
        d = ph - unw[-1]
        while d > 180: d -= 360
        while d < -180: d += 360
        unw.append(unw[-1] + d)
    if unw[0] > 90: unw = [u - 360 for u in unw]
    if unw[0] < -90: unw = [u + 360 for u in unw]

    dc_gain = mags[0]
    gbw, pm = 0.0, -999.0
    for i in range(len(mags)-1):
        if mags[i] >= 0 and mags[i+1] < 0:
            frac = mags[i] / (mags[i] - mags[i+1])
            gbw = 10**(math.log10(freqs[i]) + frac * (math.log10(freqs[i+1]) - math.log10(freqs[i]))) / 1e6
            pm = 180.0 + unw[i] + frac * (unw[i+1] - unw[i])
            break

    gm_db = 999.0
    for i in range(len(unw)-1):
        if unw[i] >= -180.0 and unw[i+1] < -180.0:
            frac = (unw[i] + 180.0) / (unw[i] - unw[i+1])
            gm_db = -(mags[i] + frac * (mags[i+1] - mags[i]))
            break

    cmrr = dc_gain - 20*math.log10(max(abs(v_cm[0]), 1e-30))
    psrr_p = dc_gain - 20*math.log10(max(abs(v_pp[0]), 1e-30))
    psrr_n = dc_gain - 20*math.log10(max(abs(v_pn[0]), 1e-30))
    return {
        "tag": tag, "corner": corner, "vdd": vdd, "temp": temp,
        "idd_mA": idd*1e3, "pwr_mW": pwr_mw, "gain_dB": dc_gain,
        "gbw_MHz": gbw, "pm_deg": pm, "gm_dB": gm_db,
        "cmrr_dB": cmrr, "psrr_p_dB": psrr_p, "psrr_n_dB": psrr_n
    }

t0 = time.time()
corners = [(c, v, t) for c in ("tt", "ss", "ff") for v in (2.97, 3.30, 3.63) for t in (-40, 25, 85)]
# Use 6 workers to keep peak memory well within VM RAM!
with concurrent.futures.ThreadPoolExecutor(max_workers=6) as ex:
    res = list(ex.map(eval_corner, corners))

errs = [r for r in res if "err" in r]
if errs:
    print("ERRORS:", errs)
    raise SystemExit(1)

print(f"\n=== FINAL 27-CORNER POST-LAYOUT (R+C+CC) SIGN-OFF ({time.time()-t0:.1f}s) ===")
print(f"{'Corner':14s} {'Pwr(mW)':>8s} {'Gain':>7s} {'GBW':>7s} {'PM':>7s} {'GM':>7s} {'CMRR':>7s} {'PSRR+':>7s} {'PSRR-':>7s}  Status")
all_pass = True
for r in res:
    ok = (r["pwr_mW"] < 8.0 and r["gain_dB"] >= 90.0 and r["gbw_MHz"] >= 50.0 and r["pm_deg"] >= 65.0
          and r["cmrr_dB"] >= 80.0 and r["psrr_p_dB"] >= 80.0 and r["psrr_n_dB"] >= 80.0)
    if not ok: all_pass = False
    print(f"{r['tag']:14s} {r['pwr_mW']:8.3f} {r['gain_dB']:7.2f} {r['gbw_MHz']:7.2f} {r['pm_deg']:7.2f} {r['gm_dB']:7.2f} {r['cmrr_dB']:7.2f} {r['psrr_p_dB']:7.2f} {r['psrr_n_dB']:7.2f}  {'PASS' if ok else 'FAIL'}")

max_pwr = max(res, key=lambda r: r["pwr_mW"])
min_gain = min(res, key=lambda r: r["gain_dB"])
min_gbw = min(res, key=lambda r: r["gbw_MHz"])
min_pm = min(res, key=lambda r: r["pm_deg"])
min_gm = min(res, key=lambda r: r["gm_dB"])
min_cmrr = min(res, key=lambda r: r["cmrr_dB"])
min_pp = min(res, key=lambda r: r["psrr_p_dB"])
min_pn = min(res, key=lambda r: r["psrr_n_dB"])
idd_ratio = max(r["idd_mA"] for r in res) / min(r["idd_mA"] for r in res)

print("\n=== WORST-CASE ACROSS ALL 27 CORNERS ===")
print(f"MaxPwr   = {max_pwr['pwr_mW']:.3f} mW  (< 8.0)   @ {max_pwr['tag']}   {'PASS' if max_pwr['pwr_mW']<8 else 'FAIL'}")
print(f"MinGain  = {min_gain['gain_dB']:.2f} dB  (>= 90.0) @ {min_gain['tag']}   {'PASS' if min_gain['gain_dB']>=90 else 'FAIL'}")
print(f"MinGBW   = {min_gbw['gbw_MHz']:.2f} MHz (>= 50.0) @ {min_gbw['tag']}   {'PASS' if min_gbw['gbw_MHz']>=50 else 'FAIL'}")
print(f"MinPM    = {min_pm['pm_deg']:.2f} deg (>= 65.0) @ {min_pm['tag']}   {'PASS' if min_pm['pm_deg']>=65 else 'FAIL'}")
print(f"MinGM    = {min_gm['gm_dB']:.2f} dB            @ {min_gm['tag']}")
print(f"MinCMRR  = {min_cmrr['cmrr_dB']:.2f} dB  (>= 80.0) @ {min_cmrr['tag']}   {'PASS' if min_cmrr['cmrr_dB']>=80 else 'FAIL'}")
print(f"MinPSRR+ = {min_pp['psrr_p_dB']:.2f} dB  (>= 80.0) @ {min_pp['tag']}   {'PASS' if min_pp['psrr_p_dB']>=80 else 'FAIL'}")
print(f"MinPSRR- = {min_pn['psrr_n_dB']:.2f} dB  (>= 80.0) @ {min_pn['tag']}   {'PASS' if min_pn['psrr_n_dB']>=80 else 'FAIL'}")
print(f"IddRatio = {idd_ratio:.2f}x | OVERALL_27_CORNER = {'ALL PASS (27/27)' if all_pass else 'FAIL'}")

# 2) EXTRA SIGN-OFF: Noise (tt/3.3V/25C), Startup (ss/2.97V/-40C), 1V Step (tt/3.3V/25C)
extra_dir = os.path.join(WORK_DIR, "extra")
os.makedirs(extra_dir, exist_ok=True)

# 2a) Noise
n_scs = f"""simulator lang=spectre
global 0
include "{MODEL_FILE}" section=tt
include "{PEX_CLEAN}"
VDD (vdd 0) vsource dc=3.3 type=dc
VSS (vss 0) vsource dc=0 type=dc
VINP (vip 0) vsource dc=1.65 mag=1 type=dc
XAMP (out vss vdd out vip) \\2stageAmp
CL (out 0) capacitor c=20p
simulatorOptions options reltol=1e-4 temp=25 tnom=27 gmin=1e-12
noise (out 0) noise start=10 stop=100M dec=20 iprobe=VINP
"""
open(os.path.join(extra_dir, "noise.scs"), "w").write(n_scs)
subprocess.run(["spectre", "-format", "psfascii", "-raw", os.path.join(extra_dir, "noise.raw"), os.path.join(extra_dir, "noise.scs")],
               cwd=extra_dir, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
ns = parse_psf_sweep(os.path.join(extra_dir, "noise.raw", "noise.noise"))
nf, nin = ns.get("_x", []), ns.get("in", [])
if nf and nin:
    def interp_n(ftgt):
        for i in range(len(nf)-1):
            if nf[i] <= ftgt <= nf[i+1]:
                fr = (math.log10(ftgt)-math.log10(nf[i]))/(math.log10(nf[i+1])-math.log10(nf[i]))
                return nin[i] + fr*(nin[i+1]-nin[i])
        return nin[-1]
    # Integrate input-referred RMS noise 10Hz..50MHz
    rms2 = 0.0
    for i in range(len(nf)-1):
        if nf[i+1] <= 50e6:
            rms2 += 0.5*(nin[i]**2 + nin[i+1]**2)*(nf[i+1]-nf[i])
    print(f"\nPOST-LAYOUT NOISE (tt/3.3V/25C): @1kHz={interp_n(1e3)*1e9:.2f} nV/rtHz | @100kHz={interp_n(1e5)*1e9:.2f} nV/rtHz | @1MHz={interp_n(1e6)*1e9:.2f} nV/rtHz | Vn_rms(10Hz-50MHz)={math.sqrt(rms2)*1e6:.2f} uVrms")

# 2b) Worst-case Startup (ss/2.97V/-40C, VDD ramp 0->2.97V in 100ns)
su_scs = f"""simulator lang=spectre
global 0
include "{MODEL_FILE}" section=ss
include "{PEX_CLEAN}"
VDD (vdd 0) vsource type=pwl wave=[0 0 100n 2.97 5u 2.97]
VSS (vss 0) vsource dc=0 type=dc
VINP (vip 0) vsource type=pwl wave=[0 0 100n 1.485 5u 1.485]
XAMP (out vss vdd out vip) \\2stageAmp
CL (out 0) capacitor c=20p
simulatorOptions options reltol=1e-3 temp=-40 tnom=27 gmin=1e-12
tranOp tran stop=5u maxstep=50n errpreset=moderate
save VDD:p out
"""
open(os.path.join(extra_dir, "startup.scs"), "w").write(su_scs)
subprocess.run(["spectre", "-format", "psfascii", "-raw", os.path.join(extra_dir, "su.raw"), os.path.join(extra_dir, "startup.scs")],
               cwd=extra_dir, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
su_f = [f for f in os.listdir(os.path.join(extra_dir, "su.raw")) if "tran" in f]
su = parse_psf_sweep(os.path.join(extra_dir, "su.raw", su_f[0])) if su_f else {}
if su.get("_x"):
    t_su, idd_su, out_su = su["_x"], su["VDD:p"], su["out"]
    print(f"POST-LAYOUT STARTUP (ss/2.97V/-40C @5us): Idd={abs(idd_su[-1])*1e3:.3f} mA | Vout={out_su[-1]:.4f} V (target 1.4850 V) -> {'PASS' if abs(idd_su[-1])*1e3 > 1.0 and abs(out_su[-1]-1.485) < 0.02 else 'FAIL'}")

# 2c) Unity-Gain 1V Step Response (tt/3.3V/25C, 1.15V <-> 2.15V on 20pF)
st_scs = f"""simulator lang=spectre
global 0
include "{MODEL_FILE}" section=tt
include "{PEX_CLEAN}"
VDD (vdd 0) vsource dc=3.3 type=dc
VSS (vss 0) vsource dc=0 type=dc
VINP (vip 0) vsource type=pulse val0=1.15 val1=2.15 delay=50n rise=1n fall=1n width=300n period=700n
XAMP (out vss vdd out vip) \\2stageAmp
CL (out 0) capacitor c=20p
simulatorOptions options reltol=1e-4 temp=25 tnom=27 gmin=1e-12
tranStep tran stop=650n maxstep=2n errpreset=moderate
save vip out
"""
open(os.path.join(extra_dir, "step.scs"), "w").write(st_scs)
subprocess.run(["spectre", "-format", "psfascii", "-raw", os.path.join(extra_dir, "step.raw"), os.path.join(extra_dir, "step.scs")],
               cwd=extra_dir, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
st_f = [f for f in os.listdir(os.path.join(extra_dir, "step.raw")) if "tran" in f]
st = parse_psf_sweep(os.path.join(extra_dir, "step.raw", st_f[0])) if st_f else {}
if st.get("_x"):
    ts, vo = st["_x"], st["out"]
    # Rising SR (10%-90% of 1.15->2.15 = 1.25->2.05) in t in [50n, 250n]
    t10 = t90 = None
    vmax_rise = 0.0
    for t, v in zip(ts, vo):
        if 50e-9 <= t <= 250e-9:
            vmax_rise = max(vmax_rise, v)
            if t10 is None and v >= 1.25: t10 = t
            if t90 is None and v >= 2.05: t90 = t
    sr_pos = 0.8 / (t90 - t10) / 1e6 if (t10 and t90 and t90 > t10) else 0.0
    os_pos = max(0.0, (vmax_rise - 2.15) * 100.0)
    # Falling SR (2.05->1.25) in t in [350n, 600n]
    tf90 = tf10 = None
    vmin_fall = 9.9
    for t, v in zip(ts, vo):
        if 350e-9 <= t <= 600e-9:
            vmin_fall = min(vmin_fall, v)
            if tf90 is None and v <= 2.05: tf90 = t
            if tf10 is None and v <= 1.25: tf10 = t
    sr_neg = 0.8 / (tf10 - tf90) / 1e6 if (tf90 and tf10 and tf10 > tf90) else 0.0
    os_neg = max(0.0, (1.15 - vmin_fall) * 100.0)
    print(f"POST-LAYOUT 1V STEP (tt/3.3V/25C, 20pF): SR+={sr_pos:.1f} V/us (OS+={os_pos:.2f}%) | SR-={sr_neg:.1f} V/us (OS-={os_neg:.2f}%)")

with open("/tmp/opt_2stage/post_sim_final/summary.json", "w") as f:
    json.dump({"corners": res, "n_res": n_res, "n_cap": n_cap, "all_pass": all_pass}, f, indent=2)
