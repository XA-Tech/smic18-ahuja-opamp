# `IP/2stageAmp` v3.5 紧凑全 Dummy 版图物理验证与后仿 Sign-Off 报告（SMIC 0.18 μm 3.3V）

> [!TIP]
> **最终签核结论：100% PASS（27/27 核心 PVT 工艺角全通过）** — `IP/2stageAmp` 已完成 **v3.5 紧凑规整全 Dummy 版图重构**（面积从 `0.0148 mm²` 压缩至 **`0.0101 mm²`，缩小 `-31.8%`**，新增 **34 个 LVS 同步 Dummy 管**）、**Calibre DRC 0 几何报错**（且 `M5` 密度亦自动达标）、**Calibre LVS 100% CORRECT（笑脸，零豁免）**、**Calibre xRC R+C+CC 全寄生提取（`10,055 R + 17,274 C/CC`）**，以及全套后仿验证。

---

## 0. Cadence Virtuoso (`Shift+F`) 与 ViVA XL 原生实拍总览

### 0.1 Virtuoso Layout — `Shift+F` 全层次全层展示
![Virtuoso Layout Shift+F Full](../docs/assets/virtuoso_layout_shiftF_full.png)

### 0.2 Virtuoso Layout — `Shift+F` 隐藏顶层 MIM/M5/M6 透视展示
![Virtuoso Layout Shift+F No-MIM](../docs/assets/virtuoso_layout_shiftF_nomim.png)

### 0.3 Virtuoso Schematic — 完整原理图（含全部 11 组 LVS 同步 Dummy）
![Virtuoso Schematic](../docs/assets/virtuoso_schematic.png)

### 0.4 ViVA XL — 27 工艺角全寄生 R+C+CC 开环 Bode 幅相
![ViVA XL 27-Corner Bode](../docs/assets/viva_bode_27corners.png)

### 0.5 ViVA XL — CMRR / PSRR+ / PSRR-
![ViVA XL CMRR PSRR](../docs/assets/viva_cmrr_psrr.png)

### 0.6 ViVA XL — 输入等效噪声 PSD / 最坏角上电启动 / 1V 阶跃响应
![ViVA XL Noise](../docs/assets/viva_noise.png)
![ViVA XL Startup](../docs/assets/viva_startup.png)
![ViVA XL 1V Step](../docs/assets/viva_step.png)

---

## 1. v1 旧版图 vs v3.5 紧凑全 Dummy 版图全面对比

- **自动化版图生成脚本**：[`skill/build_2stageAmp_layout_v3.il`](../skill/build_2stageAmp_layout_v3.il)
- **原理图同步脚本**：[`skill/update_sch_v3.il`](../skill/update_sch_v3.il)（同步 `2×2` MIM `C1`、2 折 `R_cp/R_cn` 及全部 11 组 34 个短接至 `VDD/VSS` 的 Dummy 管，`schCheck=(0 0)`）

| 维度 | v1 旧版图 | **v3.5 紧凑重构版图** | 改善效果 |
| :--- | :--- | :--- | :--- |
| **外框尺寸 / 面积** | `150.7 × 98.2 μm` (`0.0148 mm²`) | **`130.1 × 77.6 μm` (`0.0101 mm²`)** | **面积缩小 `-31.8%`（含 34 个新增 Dummy！）** |
| **N-Well 与保护环** | L 型 N-Well + 左下大块黑洞 | **单一规整矩形顶层 N-Well + 上下四边闭合保护环** | **结构规整，WPE/闩锁全优** |
| **M24 输出管阵列** | 7 管缺一角不规则形状 | **`7 有效 + 1 补角 Dummy (MD_M24_C)` = `2×4` 实心矩阵 + 8 侧 Dummy** | **100% 规整实心矩形** |
| **全阵列 Dummy 管** | 无外围 Dummy | **34 个完整 Dummy**（全匹配组外侧均有，全经 M1 直连保护环零 M2 杂线） | **LVS 100% 同步匹配，零豁免** |
| **分区与匹配** | 偏置(左) - Stage1(中) - Stage2(右) | **Stage1(左, 0 MIM) → Stage2(中) → Widlar & 2折电阻(右)** | **`M25/26` 与 `M24` 同行紧邻 `<3 μm`，`net24/net25` 大幅缩短** |
| **补偿电容 `C1`** | `2×3` (`21.4×21.4 μm × 6`) | **`2×2` 正方阵 (`26.2×26.2 μm × 4`, 同为 `2.66 pF`)** | **上下等高严丝合缝，Stage 1 仍 100% 0 MIM** |
| **路由与 M4 跨线** | `168 M2 + 13 M4` | **`154 M2 + 8 M4`（0 未解冲突，Dummy 全 M1 直连）** | **走线极简整洁** |
| **Calibre DRC** | 0 几何错（`M1~M5/MTT` 密度提示） | **0 几何错（`M5` 密度亦自动达标！）** | **仅剩模块级 `M1-M4/MTT` 密度、`BORDER` 与 `MIM_6_R`** |
| **Calibre LVS** | 100% CORRECT | **100% CORRECT（笑脸，98 实例全匹配）** | **0 未匹配 / 0 属性误差** |

---

## 2. 27 工艺角全寄生后仿最坏角汇总（R+C+CC, $C_L = 20\text{ pF}$）

| 指标（27 Core Corners） | 设计目标 | v1 后仿最坏角 | **v3.5 后仿最坏角（`10,055 R + 17,274 C/CC`）** | 最坏工艺角 | 签核状态 |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Max Power** | `< 8.0 mW` | `7.778 mW` | **`7.925 mW`** | `ff_363_25` | **PASS** |
| **Min DC Gain** | `≥ 90.0 dB` | `91.85 dB` | **`93.31 dB`** *(+1.46 dB 提升!)* | `ff_297_85` | **PASS** |
| **Min GBW** | `≥ 50.0 MHz` | `51.14 MHz` | **`52.19 MHz`** *(+1.05 MHz 提升!)* | `ss_297_85` | **PASS** |
| **Min Phase Margin** | `≥ 65.0°` | `66.00°` | **`65.45°`** | `ff_297_85` | **PASS** |
| **Min Gain Margin** | `> 6.0 dB` | `9.35 dB` | **`9.03 dB`** | `ff_297_m40` | **PASS** |
| **Min CMRR** | `≥ 80.0 dB` | `87.97 dB` | **`88.23 dB`** *(+0.26 dB 提升!)* | `ss_297_85` | **PASS** |
| **Min PSRR+** | `≥ 80.0 dB` | `91.96 dB` | **`91.06 dB`** | `ss_297_85` | **PASS** |
| **Min PSRR-** | `≥ 80.0 dB` | `81.14 dB` | **`81.26 dB`** *(+0.12 dB 提升!)* | `ss_297_85` | **PASS** |
| **PVT 电流波动比 (`IddRatio`)** | 越平坦越好 | `1.43×` | **`1.44×`** | 27 corners | **PASS** |
| **输入等效噪声 (`tt/3.3V/25°C`)** | 尽量低 | `53.72 μVrms` | **`83.00 nV/√Hz @1kHz` / `6.48 nV/√Hz @1MHz` (`53.54 μVrms`)** | Nominal | **PASS** |
| **最坏角启动 (`ss/2.97V/-40°C`)** | 无死锁 | PASS | **`Idd = 1.494 mA`, `Vout = 1.4853 V`** (目标 `1.4850 V`) | `ss_297_m40` | **PASS** |
| **1V 阶跃响应 (`tt/3.3V/25°C, 20pF`)** | 稳定快速 | `61.0 / 55.7 V/μs` | **`SR+ = 59.9 V/μs (OS 8.7%)` / `SR- = 56.8 V/μs (OS 2.7%)`** | Nominal | **PASS** |
