<p align="center">
  <img src="docs/assets/pixel_banner.svg" alt="SMIC18 Ahuja 2-Stage Op-Amp Pixel Banner" width="100%"/>
</p>

<p align="center">
  <a href="https://xa-tech.github.io/smic18-ahuja-opamp/"><img src="https://img.shields.io/badge/LIVE_PIXEL_SHOWCASE-OPEN_GAME_UI-38f27c?style=flat-square&logo=gamepad&logoColor=0d0f1a" alt="Live Pixel UI"/></a>
  <img src="https://img.shields.io/badge/PROCESS-SMIC_0.18um_3.3V-4deeea?style=flat-square" alt="Process"/>
  <img src="https://img.shields.io/badge/CALIBRE_DRC-0_GEOMETRY_ERR-38f27c?style=flat-square" alt="DRC"/>
  <img src="https://img.shields.io/badge/CALIBRE_LVS-100%25_CORRECT_(98/98)-38f27c?style=flat-square" alt="LVS"/>
  <img src="https://img.shields.io/badge/POST--LAYOUT_PVT-27/27_PASS-ffd166?style=flat-square" alt="PVT"/>
  <img src="https://img.shields.io/badge/DIE_AREA-0.0101_mm%C2%B2_(-31.8%25)-ff4d8d?style=flat-square" alt="Area"/>
  <img src="https://img.shields.io/badge/LICENSE-MIT-a78bfa?style=flat-square" alt="License"/>
</p>

# SMIC 0.18 μm 3.3V Ahuja Two-Stage Op-Amp (v3.5 Full-Dummy Layout & Sign-Off)

> **像素风交互式看板 / Interactive Retro Pixel-Art Showcase**: 👉 **[https://xa-tech.github.io/smic18-ahuja-opamp/](https://xa-tech.github.io/smic18-ahuja-opamp/)**
>
> 支持交互式查看 **v3.5 真实坐标像素版图（含 MIM 透视与器件检视器）**、**27 工艺角全寄生后仿实时筛选与柱状图**、**像素荧光示波器（Bode / CMRR / PSRR / Noise / Startup / 1V Step）** 与 **高分辨率 GDS 渲染图集**。

---

## 1. 项目概览 / Project Overview

本项目开源了一款基于 **SMIC 0.18 μm 1.8V/3.3V 1P6M MIM (`smic18mmrf`)** 工艺、面向 **$C_L = 20\text{ pF}$** 大电容负载的高增益宽带二级运算放大器（`IP/2stageAmp`）的完整设计、自动化原生版图 SKILL 代码、物理验证与 **27 工艺角全寄生（R+C+CC）后仿签核结果**：

- **零电阻 Ahuja 间接 Cascode-Miller 补偿**：将 `2×2` MIM 补偿电容 `C1`（`2.66 pF`）接至低阻 Cascode 源端节点 `net24`，无需米勒调零电阻即可获得优异的左半平面零点与高 PSRR，最坏角相位裕度仍达 **`65.45°`**。
- **片上自偏置 Cascode Widlar 电流源 + 3T 自动关断启动电路**：采用正温度系数 `rnwaa_ckt` 电阻（`+2484 ppm/°C`）实现 PVT 温度/工艺补偿，全 27 工艺角总电流波动比仅 **`1.44×`**，并在最坏角 `ss / 2.97V / -40°C` 下无死锁快速启动。
- **v3.5 极致紧凑全 Dummy 原生版图（`130.1 × 77.6 μm = 0.0101 mm²`）**：
  - 相比 v1 初版版图（`0.0148 mm²`），在**新增 34 个 LVS 同步 Dummy 管**（含 `M24` 补角 Dummy `MD_M24_C` 构成实心 `2×4` 矩形）的同时，**总面积净缩小 `-31.8%`**；
  - 顶层统一矩形 N-Well + 四边闭合 VDD/VSS 保护环，所有 34 个 Dummy 管全部通过底层 `M1` 直连保护环，彻底消除冗余 `M2` 走线；
  - 分区排布为 **Stage 1（左，0 MIM 覆盖）→ Stage 2（中）→ Widlar & 2 折电阻（右）**，`M25/M26` 与 `M24` 同行紧邻（`< 3 μm`）以极大提升电流镜匹配度；
  - **Calibre DRC 0 几何报错**（`M5` 密度亦自动达标）、**Calibre LVS 100% CORRECT（98/98 实例全匹配，零豁免）**、**Calibre xRC R+C+CC 提取 `10,055` 寄生电阻 + `17,274` 寄生/耦合电容**。

---

## 2. 27 工艺角全寄生 R+C+CC 后仿签核指标（$C_L = 20\text{ pF}$）

覆盖全部 27 个核心 PVT 工艺角：`{tt, ss, ff} × {2.97V, 3.30V, 3.63V} × {-40°C, 25°C, 85°C}`：

| Metric (`27 Core PVT Corners`) | Target | Nominal (`tt/3.3V/25°C`) | Worst Post-Layout (R+C+CC) | Worst Corner | Status |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Max Power** | `< 8.0 mW` | `5.973 mW` | **`7.925 mW`** | `ff_363_25` | **PASS** |
| **Min DC Gain** | `≥ 90.0 dB` | `96.63 dB` | **`93.31 dB`** | `ff_297_85` | **PASS** |
| **Min GBW** | `≥ 50.0 MHz` | `82.53 MHz` | **`52.19 MHz`** | `ss_297_85` | **PASS** |
| **Min Phase Margin** | `≥ 65.0°` | `82.01°` | **`65.45°`** | `ff_297_85` | **PASS** |
| **Min Gain Margin** | `> 6.0 dB` | `10.01 dB` | **`9.03 dB`** | `ff_297_m40` | **PASS** |
| **Min CMRR** | `≥ 80.0 dB` | `94.07 dB` | **`88.23 dB`** | `ss_297_85` | **PASS** |
| **Min PSRR+** | `≥ 80.0 dB` | `101.02 dB` | **`91.06 dB`** | `ss_297_85` | **PASS** |
| **Min PSRR-** | `≥ 80.0 dB` | `87.27 dB` | **`81.26 dB`** | `ss_297_85` | **PASS** |
| **PVT Current Spread (`IddRatio`)** | Flat | `1.810 mA` | **`1.44×`** | All 27 | **PASS** |
| **Input-Referred Noise** | Low | `83.0 nV/√Hz @1kHz` / `6.48 nV/√Hz @1MHz` | **`53.54 μVrms`** (`10Hz–50MHz`) | Nominal | **PASS** |
| **Worst Startup (`ss/2.97V/-40°C`)** | No Deadlock | — | **`Idd = 1.494 mA`, `Vout = 1.4853 V`** | `ss_297_m40` | **PASS** |
| **1V Step Response (`20 pF`)** | Fast & Stable | — | **`SR+ = 59.9 V/μs`, `SR- = 56.8 V/μs`** | Nominal | **PASS** |
| **Layout Area / Devices** | Compact | `130.1 × 77.6 μm` | **`0.0101 mm²` (`98 PCells`, `34 Dummies`)** | v3.5 | **PASS** |

---

## 3. 版图实拍与后仿波形图 / Layout & Post-Layout Results

### 3.1 v3.5 紧凑全 Dummy 版图实拍（完整层 + 隐藏 MIM 透视图）
![v3.5 Layout Render](docs/assets/2stageAmp_layout_v3.png)

### 3.2 27 工艺角全寄生 R+C+CC 后仿全指标统计
![27-Corner Post-Layout Signoff](docs/assets/2stageAmp_postlayout_27corners_v3.png)

### 3.3 核心后仿波形（Bode / CMRR & PSRR / Input Noise / Startup / 1V Step）
![Post-Layout Waveforms](docs/assets/2stageAmp_postlayout_waveforms_v3.png)

---

## 4. 仓库目录结构 / Repository Structure

```text
smic18-ahuja-opamp/
├── docs/                                         # GitHub Pages 像素风交互展示站
│   ├── index.html                                # Retro 8-bit/16-bit Pixel-Art Web UI
│   ├── assets/                                   # Pixel SVG Banner + 高清版图/后仿渲染图
│   └── data/
│       ├── all_results_v3.json                   # 完整 27 工艺角 + Bode/Noise/Startup/Step 实测后仿数据
│       └── results_bundle.js                     # 离线/Pages 兼容数据包
├── skill/
│   ├── build_2stageAmp_layout_v3.il              # Cadence Virtuoso SKILL v3.5 自动化全 Dummy 版图生成脚本
│   └── update_sch_v3.il                          # 原理图 Dummy / 2×2 MIM / 2折电阻同步脚本
├── scripts/
│   ├── run_post_sim.py                           # 并行 27 工艺角 Spectre R+C+CC 后仿签核脚本
│   └── render_screenshots_v3.py                  # GDSII + JSON 高分辨图表渲染脚本
├── constraints/
│   └── layout_matching.json                      # 模拟版图匹配、共质心、Dummy 与隔离约束契约
├── reports/
│   └── 2stageAmp_postlayout_signoff_report.md    # v1 vs v3.5 物理验证与后仿签核详细报告
├── LICENSE                                       # MIT License
└── README.md
```

---

## 5. 复现说明与工艺 IP 声明 / Reproduction & Foundry IP Notice

> [!IMPORTANT]
> **Foundry NDA / IP Compliance**：本开源仓库**不包含**任何受保密协议约束的代工厂 PDK 文件（模型库 `.scs`、Calibre DRC/LVS/PEX 规则文件、工艺层映射、OA 单元库或包含代工厂 PCell 掩膜几何的 `.gds` 文件）。仓库仅开源作者原创的电路拓扑与匹配约束、Virtuoso SKILL 自动化脚本、Spectre 仿真与可视化脚本、脱敏后的仿真数据与结果渲染图。

若您本地具备合法授权的 SMIC 0.18 μm (`smic18mmrf`) PDK、Cadence Virtuoso IC618、Spectre 及 Mentor Calibre 环境，可按如下步骤复现：

1. **同步原理图 Dummy 与参数**：在 Virtuoso CIW 中加载 `skill/update_sch_v3.il`。
2. **一键生成 v3.5 全 Dummy 版图**：在 Virtuoso CIW 中加载 `skill/build_2stageAmp_layout_v3.il`。
3. **运行 Calibre DRC / LVS / xRC (R+C+CC)**：导出 GDS 与提取网表 `2stageAmp.pex.scs`。
4. **运行 27 工艺角全寄生后仿**：
   ```bash
   export PDK_MODEL_FILE=/path/to/smic18mmrf_model.scs
   export PEX_NETLIST=/path/to/2stageAmp.pex.scs
   python3 scripts/run_post_sim.py
   ```
5. **本地预览像素风 Web UI**：直接用浏览器打开 [`docs/index.html`](docs/index.html) 即可离线体验完整交互界面！
