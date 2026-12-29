# 计算机体系结构研讨课 —— 工作区说明（当前状态）

> 快照时间：2026-09-08（2026-10-12 增补 exp10/11 入库，见 §十二；2026-10-14 两轮结构整理：本目录=仓库根、prj1/prj2 平铺、viz/ 独立线、ref/ 收纳课程包与讲义，见 §十五）。本文件为工作区唯一顶层说明文件；历史操作记录见 §五/§六。
> 口径（2026-10-14）：课程作业/仿真/验收/提交一律以**课程网站发布包**为准（`ref/课程发布包/`）；官方 gitee 包与超前实验 exp14~20（尚未发布）已归档至 `C:\course_files\2026_autumn\资料库\`，平时不参与课程工作流；exp10/11（§十二）、exp12/13（§十六）课程包已发布并入库。
> 实验推进约定：课程发布包 → 工作副本 `prj1/ prj2/`（下分 expN）→ 功能仿真（2026-09-15 起 Vivado xsim）→ Vivado 工程 `_vivado\expNN`（英文路径，产出 bit）。
> 2026-11-17 迁移：Vivado 工程树从 C 盘根目录 `C:\vivado_prj` 整体迁到本目录下 `_vivado\`（本地-only、已进 `.gitignore` 不入库），此后文档/脚本里的 `_vivado\expNN` 即此路径；旧路径不再存在。
> 2026-12-23 结课：全部验收结束；exp20~23 的 myCPU / 日志（exp21~23 另有 patch；exp21/22 另有 bit）已在仓库并推送。按用户要求清理了可再生的构建产物（`_vivado` 工程/bit/波形等、`资料库` 的 vcd/wdb/dcp 等、外部 `_vivado_exp21/22/23` 与 TEMP 残留），详见 §三十二。

## 一、目录总览

```
C:\course_files\2026_autumn\
├── 研讨-计算机体系结构\        ← 课程工作区 = git 仓库工作树（本文件；2026-10-14 起）
│   ├── prj1/                  exp1（跑马灯）、exp6（单周期找错；exp6/ref_sc = 修正版基线）
│   ├── prj2/                  exp7 / 8 / 9（五级流水三阶段：NOP / cancel+阻塞 / forward）
│   ├── prj3/                  exp10 / 11（用户态运算、转移+访存；2026-10-12 课程包）
│   ├── prj4/                  exp12 / 13（例外与中断；2026-10-14 课程包入库）
│   ├── prj5/                  exp14 / 15 / 16（类 SRAM 接口、AXI/串口、结构整理）
│   ├── prj6/                  exp19（TLB）
│   ├── prj7/                  exp20~23（Cache 模块、I-Cache、D-Cache、CACOP）
│   ├── reports/               报告要求 + 模板 + 全 6 份专题报告（prj2~prj7；见 §九 / §三十五）
│   ├── tools/                 run_sim_cli.bat（xsim 一键脚本）
│   ├── ref/                   课程发布包 + 课程讲义（本地参考，不入库；见 ref/README.md）
│   ├── patch/                 提交包存档（本地保留，不入库）
│   ├── _vivado/               （本地-only）Vivado 工程树；2026-12-23 已清构建产物，仅留源码/脚本
│   └── README.md              ← 本文件
└── 资料库/                    归档区：官方实验包、prj3~7 超前实验、tmpfig、zip 历史副本（见其 README）
```

> 注：`loongson/` 已于 2026-10-11 移出本工作区、迁至 `C:\course_files\_explore\loongson\`（与 ipdps27 同级），与本课程工作流无关。
> 注：可视化线 `viz/`（verilog-viz + datapath-preview）已于 2026-12-23 移出本仓库：`datapath-preview/` 并入 `C:\course_files\_explore\verilog-viz\datapath-preview\`；`viz/verilog-viz` 与 `_explore\verilog-viz` 内容重复，去重后删。
> 注：本目录即 git 仓库工作树（远端 `tryone667/tmp--calab-ucas`）：`git pull` 直接铺平更新；新机器 `git clone` 到任意目录即得工作区骨架（`ref/` 等本地件按需自备）。

`prj1/ ~ prj7/` 内部：下分 `expNN/`；每个 exp 收录 `myCPU/`、`patch/`（部分带 `reading/`），日志集中在 `prjN/logs/`；实验里的课程包重内容（`func/ gettrace/ soc_verify/` 等）不入库，本地按课程发布包补齐。Vivado 工程在 `_vivado\expNN\`（2026-12-23 结课后仅留源码/脚本，工程可重建）。

## 二、课程主线对照（课程网站口径）

| 发布包 | 实验 | 内容 | 测试目标 | 工作区 | 完成状态 |
|---|---|---|---|---|---|
| exp1.zip | exp1 | 跑马灯（Vivado/FPGA 入门） | — | prj1/exp1 | PASS + 已上板 |
| exp6.zip | exp6 | 单周期 20 指令找错 | n1~n20 | prj1/exp6_wt_answer | PASS + 已上板 |
| exp7.zip | exp7 | 五级流水：不考虑冒险（镜像插 nop） | n1~n20 | prj2/exp7 | 三阶段版 PASS（2058995 ns）；bit 2026-09-15 重出；提交包是否重制见 §十一 |
| exp8.zip | exp8 | cancel 解 control hazard + 阻塞解 data hazard | n1~n20 | prj2/exp8 | 三阶段版 PASS（1349305 ns）；bit 2026-09-15 重出；提交包 `patch/prj2_exp8_3_2024K8009929018.zip`（2026-09-15 上板复验全 PASS） |
| exp9.zip | exp9 | forward 优化 | n1~n20 | prj2/exp9 | 三阶段版 PASS（639855 ns）；bit 2026-09-15 重出；提交包 `patch/prj2_exp9_3_2024K8009929018.zip`；**2026-10-14 前递选路优化（助教反馈）：逐拍等价复验 PASS、bit 重出（WNS 2.067 ns），见 §十八** |
| exp10.zip | exp10 | 用户态运算指令 | n1~n36 | prj3/exp10 | ✅ 课程包 xsim 复验 n1~n36 PASS（2026-10-12，见 §十二）；超前版 bit 已出、未烧 |
| exp11.zip | exp11 | 转移+访存指令 | n1~n46 | prj3/exp11 | ✅ 课程包复验 n1~n46 PASS（2026-10-12）；**2026-10-14 除法器优化版复验 PASS（1234675 ns，-13%，见 §十七）**；超前版 bit 已出、未烧 |
| exp12.zip | exp12 | syscall 例外（TEST4） | n1~n47 | prj4/exp12 | ✅ 课程包 xsim 复验 n1~n47 PASS（2026-10-14，见 §十六）；超前版 bit 已出、未烧 |
| exp13.zip | exp13 | 更多例外（TEST5） | n1~n58 | prj4/exp13 | ✅ 课程包 xsim 复验 n1~n58 PASS（2026-10-14；修复 ECFG bit10 后重跑，见 §十六）；**2026-10-26 bit 重出（WNS 0.081 ns）、提交包 `patch/prj4_exp13_3.zip`（见 §二十）** |
| exp14.zip | exp14 | 类 SRAM 握手接口 | n1~n58 | prj5/exp14 | ✅ 课程包复验 n1~n58 PASS（9946285 → **9834235 ns**，流水化除法版，2026-11-02）；bit 重出（**WNS +0.006**）；提交包 `patch/prj5_exp14_3.zip`（见 §二十二） |
| exp15.zip | exp15 | 类 SRAM→AXI4 转接桥 | n1~n58 | prj5/exp15 | ✅ **2026-11-10 按 exp14 基线重做**（单 AXI4 主口，保留 `divider`/18 位 `alu_op`）；14→15 patch 12461 B 闭环；**2026-11-17 xsim 复验 n1~n58 PASS（7733045 ns）**、bit 重出（WNS +0.223）、验收通过；旧版 7870555 ns 为 11-02 超前版记录（作废，见 §二十六） |
| exp16.zip | exp16 | AXI 接口（与 exp15 同包） | n1~n58 | prj5/exp16 | ✅ **RTL 承接 exp15**（两课程包逐字节相同）；另按助教意见做 fetch 结构整理（15→16 patch **4149 B**：注释 + 请求/发起控制合块、pc/inst 拆块，纯等价）；**2026-11-17 xsim 复验 n1~n58 PASS（7733045 ns）**、bit 重出（WNS 见 §二十六）、上板跑通；提交包 `patch/prj5_exp16_3.zip`；与 exp15 合并验收 |

报告归属（课程 PPT 的 6 份报告清单，见 §九）：

| 实验 | 属于哪份报告 |
|---|---|
| exp1（跑马灯）、exp6（单周期 20 指令找错） | **不单独成报告**。课程进度表里它们不属于任何专题报告，定位是“实验器材及工具软件操练”阶段的前置任务；第 1 份要交的报告直接从实践任务 7 起算。 |
| exp7 / exp8 / exp9 | **同一份**报告：《流水线CPU设计专题实验报告》（第 1 个专题，个人独立完成，覆盖实践任务 7、8、9）。 |

> 注意区分：`exp6` 是**单周期**阶段的找错实验，只是流水化改造的起点（所以提交包里有 `exp6→exp7` 的 patch）；它本身不是这次报告的主题。

说明：
- 课程站包 = 按实验裁剪+修订版（myCPU 空起步、func 为课程修订测试集、gettrace 为课程参考核），与官方 gitee 同名 Lab 包**不完全相同**（验证框架共同文件逐字节一致，差异集中在 func/gettrace/myCPU）；验收/提交一律用课程站包。
- 课程站包解压即 prj1/prj2 内工作目录的原始版；prj1/prj2 现为**已开工完成版**（myCPU 已填；exp10/11 于 2026-10-12 按课程包复验通过）；勿用 zip 重新解压覆盖已完成代码。
- exp2~5 未在课程网站出现；官方 Lab01~04（官方版 exp1/6~9 等）原件在 `资料库\官方实验包\`。
- exp10/11 课程包已于 2026-10-12 发布并入库（`ref/课程发布包/exp10.zip`、`exp11.zip`；工作副本 `prj3/exp10`、`prj3/exp11`）；**exp12/13 已于 2026-10-14 发布入库（见 §十六）**；**exp14/15/16 已于 2026-11-02 发布入库（见 §二十二）**；exp17~20 尚未发布，其超前完成的工作副本仍归档 `资料库\prj3_7_超前实验_未发布\`。

## 三、课程主线完成状态（截至 2026-10-12）

| 实验 | 功能仿真 | Vivado bit（_vivado\expN） | 上板 |
|---|---|---|---|
| exp1 跑马灯 | PASS（prj1/logs/exp1_run.log） | scroller.bit | ✅ 已上板（17:02，单灯移位） |
| exp6 单周期找错 | n1~n20 PASS（prj1/sim/sim_pass.log） | exp6_wt_answer/.../soc_lite_top.bit | ✅ 已上板（17:14，DDR3 SoC 全 PASS） |
| exp7 流水（不考虑冒险） | n1~n20 PASS，2058995 ns（prj2/logs/exp7_run.log） | 2026-09-15 09:31 重出（WNS 3.922） | ✅ 2026-09-15 上板全 PASS（0x14000014 + 双绿；日志 prj2/logs/exp7_program_20260915.log）；2026-09-08 版亦曾全 PASS |
| exp8 cancel+阻塞 | n1~n20 PASS，1349305 ns（prj2/logs/exp8_run.log） | 2026-09-15 09:25 重出（WNS 2.499） | ✅ 2026-09-15 13:15 上板全 PASS（0x14000014 + 双绿；日志 prj2/logs/exp8_program_20260915.log） |
| exp9 forward | n1~n20 PASS，639855 ns（prj2/logs/exp9_run.log；2026-09-29 xsim 复跑同 PASS） | 2026-09-15 09:35 重出（WNS 2.112） | ✅ 2026-09-29 上板 PROGRAM DONE（prj2/logs/exp9_program_20260929.log） |
| exp10 用户态运算 | ✅ **课程包复验** n1~n36 PASS（prj3/logs/exp10_xsim_run_20261012.log，2026-10-12；超前版 09-03 亦 PASS） | 超前版 bit 已出（_vivado\exp10，WNS+0.925/WHS+0.077）；课程包口径 bit 待重出 | 未烧（板级未要求） |
| exp11 转移+访存 | ✅ **课程包复验** n1~n46 PASS（prj3/logs/exp11_xsim_run_20261012.log，2026-10-12；超前版 09-03 亦 PASS）；**2026-10-13 验收通过并按助教意见清理后复跑同 PASS（1419475 ns，逐拍等价，见 §十三）** | 超前版 bit 已出（WNS+0.448/WHS+0.084）；课程包口径 bit 待重出 | 未烧 |

- 仿真日志命名：2026-09-15 之前是 iverilog（`prj2/logs/expN_run.log`）；之后统一 Vivado xsim（`prj2/logs/expN_xsim_run.log`）。
- exp7 提交包：`patch/prj2_exp7_3_2024K8009929018.zip`（myCPU 四文件 + patch/ + soc_lite_top.bit；2026-09-08 全新 iverilog 仿真 n1~n20 全 PASS，日志 `prj2/logs/exp7_acceptance_sim.log`）。
- 超前实验 exp10~20 的完成状态/时序/上板记录见 `资料库\研讨-计算机体系结构_README_20260904历史版.md`（09-04 全量快照）；exp10/11 课程包入库与复验计划见 §十二。
- **验收**：exp7~11 已全部通过验收（2026-10-13 课堂验收收尾；此前 exp7~9 随堂验收、exp10/11 于 2026-10-13 通过），exp11 附助教改进意见，见 §十三。

## 四、工作流程与工具速查

### 4.1 工具与环境（先用现成的，别重造）

| 用途 | 工具 / 路径 | 说明 |
|---|---|---|
| 指令级仿真 | **Vivado xsim**（`xvlog` / `xelab` / `xsim`，或 GUI 的 Run Simulation） | 2026-09-15 起**只在 Vivado 里做仿真**（原 WSL iverilog 流程停用，仅作应急备用）；命令、判据与两个坑见 §4.2 第 3 步 |
| 综合 / 实现 / 出 bit | `C:\Application\Xilinx\Vivado\2019.2`（器件 xc7a200tfbg676-1） | 工程放在 `_vivado\expNN`（英文路径） |
| 上板（JTAG 烧 bit） | 脚本已删（2026-10-14），恢复/手动流程见 §八 | 用户不常用，按需恢复 |
| 课件文本抽取 | `C:\course_files\_tools\extract_slides.py` | **全工作区通用，禁止另写抽取脚本**；说明见 `C:\course_files\_tools\README.md` |
| 报告插图 | 手写 SVG（`reports/figures/`） | 浏览器 / Inkscape / draw.io 可直接编辑，不引入绘图框架 |
| Python | 3.10.11（已装 PyMuPDF / python-pptx / pdfplumber / pypdf） | 抽取与校验用 |

- 课程讲义是 PDF 原件，**直接打开读即可**；本课程不建 `01_extracted/`（研讨课不套理论课模板）。确需纯文本时用上表那个通用工具。

### 4.2 一个实验从取包到提交的完整流程（以 expN 为例）

1. **取包**：`ref/课程发布包/expN.zip` 解压到 `prj1/`（exp1 / exp6）、`prj2/`（exp7~9）、`prj3/`（exp10/11）或 `prj4/`（exp12/13）。
   ⚠️ `prj1/`、`prj2/` 里是**已完成版**，重新解压会覆盖 `myCPU/`，动手前先备份或另存目录。
2. **改代码**：只动 `myCPU/` 下四个文件（`alu.v` / `regfile.v` / `tools.v` / `mycpu_top.v`）。
   `func/`（测试程序）、`gettrace/`（参考执行流）、`soc_verify/`（SoC 平台）都是只读的。
   ⚠️ `func/obj/*.mif` 是预编译好的指令/数据镜像，**本机没有 loongarch 工具链、重编不了**，别删别改。
3. **功能仿真（Vivado xsim —— 2026-09-15 起本课程唯一仿真流程，原 WSL iverilog 流程停用）**：
   一键跑（Windows 命令行，参数是实验号）：
   ```
   _vivado\expN\soc_verify\soc_bram\run_vivado\run_sim_cli.bat N
   ```
   脚本依次做：`xvlog --incr --relax …` 编译 → `xelab … --snapshot tb_top_sim tb_top glbl` 精化 → `xsim tb_top_sim -R` 跑到底；
   日志在 `…\project\loongson.sim\sim_1\behav\xsim_cli\simulate.log`。
   GUI 入口：Vivado 打开 `_vivado\expN\soc_verify\soc_bram\run_vivado\project\loongson.xpr` → Run Simulation；
   自动生成的 `tb_top.tcl` 只跑了 `run 1000ns`，要接着在 Tcl 控制台 `restart` 后 `run -all`
   （**必须 restart**：否则前 1000 ns 带着旧状态继续，结果不作数）。
   判据：`----[1349305 ns] Number 8'd20 Functional Test Point PASS!!!` + `----PASS!!!`（exp8 实测；与 iverilog 历史结果一致，xsim elapsed 13 s、峰值内存 241 MB）。
   日志另存 `prj2/logs/expN_xsim_run.log`；tb 里 `$dumpvars` 会写出约 200 MB 的 `dump.vcd`（不要波形可删）。
   ⚠️ 三个坑：① `xvlog` 默认比工程模式严—— `mycpu_top.v` 有一处前向引用（`if_req_allowin` 用到还没声明的 `if_req_valid`），
   必须带 `--relax`（工程模式自动带）；② 仿真前 `_vivado\expN\` 必须有 `gettrace\golden_trace.txt`（及 `func\obj\*.mif`），
   **缺了 tb 打不开参考流会每周期刷 `$fscanf` 错**（2026-09-15 实测：20 秒写出 1.5 GB 日志）；exp8 的 `gettrace/` 已补进工程树。
   ③ **GUI 下 `$finish` 不收尾**：Vivado IDE 里 Run Simulation，测试全过、也打了 `$finish called at time : 1350285 ns`，
   但交互会话不退出，tb 的 `forever` 打印会一路刷 `Test is running`（实测刷到 46.5 ms 后卡死：日志最后一行是半截的 `debug_wb_p`、
   `xsimk` 进程 CPU 停住）。**看到 `----PASS!!!` 就是过了，按 ■ 手动停**；或直接用 `run_sim_cli.bat`（`-R` 跑完自动退出）。
   （旧流程参考：WSL 里 `cd testbench && make`，或 `prj2/exp7_refactor/sim.sh`。）
4. **同步进 Vivado 工程并出 bit**：
   ```bash
   # 1) 把 prj2/expN/myCPU 四个文件复制到 _vivado\expN\myCPU\
   # 2) 构建
   cd _vivado\expN\soc_verify\soc_bram\run_vivado
   C:\Application\Xilinx\Vivado\2019.2\bin\vivado.bat -mode batch -source build_all.tcl
   ```
   产物：`...\project\loongson.runs\impl_1\soc_lite_top.bit`。判据：日志中综合/实现 0 Error、时序 WNS > 0。
   ⚠️ Vivado 工程里的 `myCPU` 副本比工作区多一行 `` `timescale ``（纯仿真指令，综合时无影响），代码其余部分逐字节等价；**以工作区为准**，别反向覆盖。
5. **上板验证**（按需；脚本与手动流程见 §八）：日志出现 `=== PROGRAM DONE ===`；板卡数码管停在 `0x14000014`、双绿灯亮 = n1~n20 全 PASS。
6. **打包提交**（命名 `prjN_expM_箱子号.zip`；2026-10-27 起小组实验不再带学号，见 §二十一）：`myCPU/`（四文件）+ `patch/`（相对上一实验的 git 风格 unified diff，做法见 `ref/课程讲义/A03_提交patch指导/`）+ `soc_lite_top.bit`。成品放 `patch/`（工作区根的提交归档目录），包内顶层目录 `prjN_箱子号/`。
7. **写报告**：复制 `reports/报告模板.md` 为 `reports/NN_<专题>_实验报告.md`，插图放 `reports/figures/`（详见 §九）。

### 4.3 常用命令与善后

- 清理仿真产物：`dump.vcd` 常有几百 MB，在 `soc_verify/soc_bram/testbench/project/` 下，跑 `make clean` 即可删除（下次 `make` 会重建）。
- 看波形：`prj2/exp7_refactor/watch_wave.sh`（在 WSLg 里打开 GTKWave）。
- 上板：上板脚本已删（恢复说明见 §八）；需要时从 git 历史取回或走 Vivado GUI。

## 五、2026-09-08 重构归档记录

课程目录现只保留课程主线内容；以下各项整体**移动**（未删除任何文件，移回即恢复）：

| 原位置 | 现位置 | 说明 |
|---|---|---|
| 本目录根 exp1/6/7/8/9.zip | `ref/课程发布包/`（课程目录内） | 课程网站原件，唯一正本，SHA256 见资料库整理记录 |
| prj2/exp7~9.zip | `资料库\prj2_zip历史副本_已核对/` | 与课程发布包逐文件 SHA256 一致 |
| 官方实验包/ | `资料库\官方实验包/` | Lab01~Lab09_exp20 全套（zip + _extracted + README，约 510 MB） |
| prj3~prj7/ | `资料库\prj3_7_超前实验_未发布/prj3~prj7/` | exp10~20 超前工作副本（含 myCPU/logs，勿删） |
| tmpfig/ | `资料库\tmpfig/` | 板卡照片与调试临时件归档 |

- 文档同步：本 README 已按课程口径重写；旧全量版（含官方包对照与 exp10~20 完成表）存于 `资料库\研讨-计算机体系结构_README_20260904历史版.md`；资料库索引见 `资料库\README.md`。
- 外部镜像：旧 WSL iverilog 仿真镜像已于 2026-11-19 从 `C:\simw` 迁入 `C:\course_files\2026_autumn\资料库\simw_旧iverilog镜像_已停用\`（2026-09-15 起停用，仅历史留档）；**Vivado 工程已于 2026-11-17 迁到本目录 `_vivado\expNN`**（原 `C:\vivado_prj` 已撤），课程主线仅 prj1/prj2 与之保持同步。

## 六、外部环境约定与历史记录

- Vivado：`C:\Application\Xilinx\Vivado\2019.2`（xc7a200tfbg676-1）；license `C:\Application\vivado\vivado的lic文件\xilinx_ise_vivado.lic`（HOSTID=ANY/2037.05，安装包 2026-11-19 已删、license 保留）；旧仿真镜像 `..\资料库\simw_旧iverilog镜像_已停用\`；Vivado 工程与 bit `_vivado\expNN`。
- 2026-09-02：exp1/exp6~9 全部完成综合+实现+bit，均已上板全 PASS（n1~n20，数码管 14000014 = 第 20 点）。
- 2026-09-03~04：官方全套入库对照、exp10~20 超前完成（功能仿真全 PASS + bit），README 于 09-04 汇总重写（细节见历史版）。
- 2026-09-08：确立“课程网站包为准”口径；官方包与超前内容归档 资料库；exp7 验收复跑 PASS（日志 `prj2/logs/exp7_acceptance_sim.log`）；验收专用副本目录已删除，提交包并入 `patch/`（见 §七）。
- 2026-09-15：Smart App Control（约 09-10 由 Windows 自动开启）开始拦截 Vivado 未签名 DLL `librdi_tcltasks.dll`（CodeIntegrity 事件 3077），Vivado 完全无法启动，出 bit 与上板全被堵；当日关闭 SAC（`HKLM\SYSTEM\CurrentControlSet\Control\CI\Policy` 的 `VerifiedAndReputablePolicyState`，1→0）后恢复。**排查提示：若 Vivado 突然报 `couldn't load library librdi_tcltasks.dll: invalid argument`，先查这一条。**

## 七、2026-09-08 晚：提交包与验收副本合并

- 正式提交包：`patch/prj2_exp7_3_2024K8009929018.zip`（作业命名 prj2_exp7_箱子号_学号：箱子号 3，学号 2024K8009929018）；同内容解包目录 `patch/prj2_3_2024K8009929018/` 便于现场检查。
- 结构：`myCPU/`（alu/regfile/tools/mycpu_top）+ `patch/mycpu_exp7_pipeline_vs_exp6.patch`（exp6 完成版 `prj1/exp6_wt_answer/myCPU` → exp7，git 风格 unified diff，仅 alu.v/mycpu_top.v 有改动）+ `soc_lite_top.bit`。
- 核验：zip 内 myCPU 四文件与 bit 均与 2026-09-08 13:45 烧板全 PASS（0x14000014 + 双绿，`prj2/logs/exp7_program_20260908.log`）所用文件 SHA256 逐字节一致。
- 原 `C:\course_files\2026_autumn\exp7_acceptance\` 验收副本已删除（内容均为课程发布包/工作区派生件，无独有文件）；验收仿真日志转存 `prj2/logs/exp7_acceptance_sim.log`。

## 八、上板（脚本已删除，按需恢复）

本工作区自 2026-10-14 起**不再保留上板脚本**（用户不常用）。需要烧板时按下面恢复或手动执行：

- **取回历史脚本**（git 历史里还有）：`git show 6ed35e9:上板工具/flash_board.sh > flash_board.sh`、`git show 6ed35e9:上板工具/flash_board.tcl > flash_board.tcl`；放回任意目录后在 Git Bash / WSL 里 `bash flash_board.sh [bit路径]`（脚本自定位，默认烧 `_vivado\exp7\soc_verify\soc_bram\run_vivado\project\loongson.runs\impl_1\soc_lite_top.bit`）。
- **手动等效（GUI）**：Vivado → Open Hardware Manager → Open target → Auto Connect → Program Device，选 `impl_1\soc_lite_top.bit`。
- **成功判据**：日志出现 `=== PROGRAM DONE ===`、`End of startup status: HIGH`；板卡数码管停在 `0x14000014`、双绿灯亮 = n1~n20 全 PASS。
- **常见坑**：板未供电 / JTAG 线未插 / 目标被占用（关掉 Vivado GUI 连接，或清掉残留 `hw_server`、`cs_server` 进程后重试）。
## 九、实验报告（2026-09-10 新建）

课程口径（`ref/课程讲义/00_课程介绍ppt.pdf`）：**每个实验专题提交一份书面实验报告，全课程共 6 个专题；第 1 个专题个人独立完成，后 5 个专题分组完成**；实验任务主观分的判分依据包含实验报告撰写质量。体例要求见 `ref/课程讲义/A01_实验报告撰写建议.pdf`：题目须标明是哪个实践专题、写明姓名学号、是文章不是幻灯片、**不放目录**、格式自定但全篇统一、图尽量用 visio / draw.io 等工具画。

报告区 `reports/`：

| 路径 | 说明 |
|---|---|
| `README.md` | 报告要求摘要（6 个专题 × 实践任务 × 周次对照表）+ 任务编号对照 + 索引 |
| `报告模板.md` | 通用模板，写新专题报告时复制一份改名即可 |
| `prj1/` | 前置任务（实践 1 / 6）——无专题报告（占位说明） |
| `prj2/` | 专题一《流水线CPU设计》（实践 7/8/9）：报告 md + PDF（10 页，2026-10-13 定稿、2026-10-14 增补助教反馈优化章节）+ `figures/` |
| `prj3/` | 专题二《添加用户态指令设计》（实践 10/11）：预留，组队后成稿 |

- 报告正文按真实 RTL（`prj2/exp7`、`exp8`、`exp9`，与 `patch/` 里提交版功能等价）与仿真、上板日志写实；第五节「调试记录」已于 2026-10-13 补全（四个真实案例：三阶段重构与增量补丁为空、参考流缺失、`xvlog` 前向引用、GUI `$finish` 不退出），并已出 PDF：`01_流水线CPU设计专题_实验报告_林岳_2024K8009929018.pdf`（页脚+页码；2026-10-13 版 8 页，2026-10-14 增补章节后重出为 10 页）。
- 插图是矢量 SVG，可用浏览器 / Inkscape / draw.io 直接查看与再编辑；导出 PNG 后可插入 Word 或 PDF。

## 十、2026-09-10 整理记录

清理与归位（均为移动，或删除可再生的构建产物；无内容丢失）：

| 项 | 处理 | 说明 |
|---|---|---|
| `.Xil`、`webtalk.jou/.log`、`xelab.log/.pb`、`xvlog.log/.pb`（根目录） | 删除 | Vivado / xsim 运行期自动生成的临时件，下次运行会重新生成 |
| 5 份 `dump.vcd`（各 exp 的 `testbench/project/` 下 + 同学参考） | 删除 | 仿真波形，合计约 1.02 GB；跑 `make` 可随时重新生成 |
| `prj1/sim/sim_pipe.vvp` | 删除 | iverilog 编译产物，可重新生成 |
| `prj2_exp7_3_2024K8009929018.zip`、`prj2_3_2024K8009929018/` | 移入 `patch/` | 提交包与其解包核验副本成组存放 |
| `flash_board.sh` / `.tcl` / `.log` | 移入 `上板工具/` | 脚本自定位，移动后用法不变（见 §八） |
| `prj2/sim.log` | 移入 `prj2/logs/sim.log` | 与其余仿真日志同处 |
| `同学参考/exp7-2_myCPU/` | 删除 | 与 `同学参考/exp7-2/myCPU/` 四文件 + patch **逐字节一致**（SHA256 核对），纯重复 |
| `同学参考/*.log`（3 个）、3 个 `.DS_Store` | 移入 `logs/` / 删除 | 验证日志集中存放；`.DS_Store` 是 macOS 元数据垃圾 |
| — | 新建 `reports/` | 见 §九 |

根目录现只保留 `README.md` 与 8 个内容目录（课程发布包 / 课程讲义 / 实验报告 / prj1 / prj2 / patch / 上板工具 / 同学参考）。

## 十一、2026-09-15 exp7/8/9 三阶段重构

背景：原先三个实验共用同一份“完整处理冒险”的 RTL，exp8 / exp9 相对上一实验的 patch 因而几乎为空，与课程“每次实验相对上一实验做增量、提交逐文件 patch”的口径不符。本次把 RTL 拆成三个**真实增量**的版本（课程口径：exp7 不考虑冒险 → exp8 cancel + 阻塞 → exp9 前递），并重出各自的 bit：

| 版本 | 相对上一版新增 | myCPU（`prj2/expN/myCPU`） | patch | 功能仿真 |
|---|---|---|---|---|
| exp7 | 五级流水骨架；不处理冒险（`id_stall=0`、无前递、无冲刷） | mycpu_top.v 15367 B | `patch/exp6_to_exp7.patch`（exp6 修正版 → exp7；554 行；仅 alu.v / mycpu_top.v） | PASS，2058995 ns |
| exp8 | `!br_taken` 冲刷解控制冒险 + 阻塞解数据冒险 | 16069 B | `patch/exp7_to_exp8.patch`（66 行；单文件） | PASS，1349305 ns |
| exp9 | EX / MEM / WB 三路前递，只剩 load-use 停一拍 | 16723 B | `patch/exp8_to_exp9.patch`（67 行；单文件） | PASS，639855 ns |

- patch 链逐条验证过：在基线版本上 `git apply` 后与目标版本**逐字节一致**。注意本机 `core.autocrlf=true` 会把产出写成 CRLF 造成假阴性，校验要加 `-c core.autocrlf=false`。
- 对照实验（证明三阶段不能合并）：`prj2/logs/exp7_on_exp8image_fail_20260915.log` —— exp7 的 RTL 放进 exp8 镜像，第 2077 ns 报 `Error!!!`。
- 仿真日志：`prj2/logs/exp{7,8,9}_run.log`（重构后重跑；旧版留档 `*_20260902_fullver.log`）；构建日志 `prj2/logs/exp{7,8,9}_vivado_20260915.log`。
- bit：三版均已重出（`_vivado\exp{7,8,9}`，WNS 3.922 / 2.499 / 2.112 ns，时序全部收敛）；旧 bit 备份为 `soc_lite_top_20260908_backup.bit`（exp7）与 `soc_lite_top_20260902_backup.bit`（exp8 / exp9）。
- 提交包：`patch/prj2_exp8_3_2024K8009929018.zip`、`patch/prj2_exp9_3_2024K8009929018.zip` 已按新 RTL 打包（结构同 exp7 包：myCPU/ + patch/ + soc_lite_top.bit，zip 条目用正斜杠），并各留一份解包核验目录（哈希逐文件核对一致）；exp7 旧包（09-08 的旧版 RTL + 旧 patch，与新 patch 链基线不一致）暂保留，是否重制见下条复盘。 2026-09-15 交件前把 patch 里的 `100755` 归一为 `100644`（消除 `git apply` 模式告警）并重打包复验：patch 应用后与目标 RTL 逐字节一致、bit 与工程一致；exp8 包 md5 `e36733b817aa`、exp9 包 md5 `e651374f7e5b`，原包备份在 `patch/backup_20260915/`。
- 工程同步：`_vivado\exp{7,9}\myCPU` 已换为新 RTL，旧文件保留 `.bak_20260908` / `.bak_20260902` 后缀。
- 旧包复盘（2026-09-15）：09-08 旧 exp7 包 patch 共 1030 行（+515/−486），其中已有 **24 处 `fwd_` 前递标记**——exp7 一版就把 exp9 的前递写完，这是 exp8 / exp9 patch 几乎为空的根因。检测法：数 patch 里关键机制标记的出现次数（新链为 exp6→exp7 `fwd_`=0、exp7→exp8 `fwd_`=0 且 `_hit`=6、exp8→exp9 才 `fwd_`=12）。旧 patch 对 exp6 基线 `git apply --check` 退出码 0，基线无问题，属“增量一口气写到底”。exp7 旧包保留不删；是否按新链重制，待与老师确认口径后定。
- 仿真流程改口径（2026-09-15 晚，用户要求）：**以后仿真一律在 Vivado（xsim）里做**，WSL iverilog 流程停用（仅作应急）。改动：① 把 `gettrace/`（`golden_trace.txt`）补进 `_vivado\exp8\`——工程树原来缺它，tb 打不开参考流会每周期刷 `$fscanf` 错（20 秒 1.5 GB 日志，已清）；② 新增 `run_sim_cli.bat`（`xvlog --incr --relax` → `xelab` → `xsim -R`，参数为实验号）。结果：xsim 全流程跑通 `----PASS!!!`（1349305 ns，与 iverilog 历史结果一致；elapsed 13 s，峰值内存 241 MB），日志 `prj2/logs/exp8_xsim_run.log`；GUI 入口为 Run Simulation（注意自动 tcl 只 `run 1000ns`，要 `restart` + `run -all`）。
- 验收准备（2026-09-15 晚）：`验收准备/exp8_典型指令数据通路与冒险例子.md` —— 先对齐 RTL 命名（rj / rd / rk 字段、rf_raddr/rdata、各级寄存器与 valid / allowin 握手），再给 R 型 / I 型 / 分支跳转的逐级 datapath，最后是两个逐拍冒险例子（数据：add.w 撞车停 3 拍；控制：beq taken 作废两条 + 改道）；同目录 `任务8_五级流水线数据通路.png` 为彩色总图。另：原先的 `任务8_五级流水线与改动_验收准备.md` 按用户要求删除（不看的文档不留）。
- GUI 仿真 `$finish` 不收尾（2026-09-15 晚实测）：Vivado IDE 里 Run Simulation（`xsim tb_top_behav -tclbatch tb_top.tcl`）跑到 1349305 ns 全 20 点 PASS，`$finish` 也在 1350285 ns 打印了，但交互会话不结束，tb 的 `Test is running` 一直刷到 46.5 ms 后**卡死**（日志末行是半截的 `debug_wb_p`，`xsimk` 进程 CPU 停在 267 s、日志 3 分钟不增长）。逐事件比对证明：GUI 这次与 `run_sim_cli.bat` 那次**逐字相同**，属 IDE 收尾问题、不是设计问题。处置：`Stop-Process -Id <xsimk>` 杀掉即可（不动 IDE）；以后一律用 `run_sim_cli.bat`，或在 GUI 里看到 `----PASS!!!` 就手动停。 另：死会话会占着 `xsim` 目录与工程状态，IDE 报“已有仿真在运行/`simulate.log` 被占用”时，先杀残留 `xsimk`；若启动仿真的那个 `vivado.exe` 已卡死（`Stop-Process` / `taskkill` 都杀不掉、仍占着 `simulate.log` 与 `*.wdb`），用 WMI `Invoke-CimMethod -InputObject (Get-CimInstance Win32_Process -Filter "ProcessId=NNNN") -MethodName Terminate` 杀掉（2026-09-15 实测，无需重启）；2026-09-15 20:39 清掉残留后 CLI 复跑一次 PASS（15 s，日志 `prj2/logs/exp8_xsim_run.log`）。GUI 那次还留下 `tb_top_behav.wdb` 1.48 GB（波形库，可删）。
- 板子重烧（2026-09-15 20:22）：板子接回后重烧 exp8 的 bit（`impl_1/soc_lite_top.bit`，md5 `5a4a6484…826b`，与提交包内逐字节一致），`xc7a200t_0`、`End of startup status: HIGH`、`=== PROGRAM DONE ===`；日志 `prj2/logs/exp8_program_20260915b.log`。首连报 `jsn1 may be locked by another hw_server`，清掉残留 `hw_server` / `cs_server` 进程后重试即过（与 §八 记录的现象一致）。
- exp8 阅读版注释（2026-09-15 晚，用户要求）：`prj2/exp8/myCPU/mycpu_top.v` 加了**行尾中文注释**（标 `【阻塞】` / `【cancel】` 两类冒险的处理点，503 → 509 行；剔除注释后代码逐行不变、xvlog 0 ERROR）。**注意**：该文件因此不再与提交包内同名文件逐字节一致（另外三个 `.v` 仍一致），也已与 `_vivado\exp8\myCPU\` 分叉 —— 交付包 / 包内 patch / 仿真源一律未动，此文件仅供阅读；原件备份 `%TEMP%\mycpu_top.v.bak_pre_zh_20260915`。
- **exp7 包按新链重制 + 三链闭环复验（2026-09-29，用户要求）**：`patch/prj2_exp7_3_2024K8009929018.zip` 重打包 = 新链 exp7 RTL（`myCPU/`，mycpu_top.v 15367 B）+ `patch/mycpu_exp7_pipeline_vs_exp6.patch`（新链 exp6→exp7，551 行；**基线 = exp6 修正版单周期 `prj1/sim/ref_sc`**）+ 2026-09-15 重出 bit（WNS 3.922 ns）；解包核验目录 `patch/prj2_exp7_3_2024K8009929018/`；新包 md5 `0c5175ff…`，旧包（09-08 旧口径，md5 `b2602354…`）改名保留为 `patch/prj2_exp7_3_2024K8009929018_old20260908.zip`。闭环复验（`git -c core.autocrlf=false apply`）：`ref_sc` + 包内 patch → exp7 包 myCPU；+ `prj2_exp8…zip` 包内 patch → exp8 包 myCPU；+ `prj2_exp9…zip` 包内 patch → exp9 包 myCPU，三段逐字节一致。
- exp6→exp7 patch 基线说明（2026-09-29 取证）：课程包 `ref/课程发布包/exp6.zip` 内 `exp6_wt_answer/myCPU/mycpu_top.v` 为 8415 B **单周期**版；`prj1/sim/ref_sc/` 是其修正版（+2/−1 行），即本次 patch 的基线。`prj1/exp6_wt_answer/myCPU`（15588 B）是当年做旧链 exp7 时留下的**流水线工作稿**，勿与单周期修正版混淆。
- 同学材料（2026-09-29）：exp8/9 提交包 `给同学_exp8or9_提交包_20260929.zip` 放课程根目录（传用；副本与记录见 `同学参考/README.md`）。

## 十二、2026-10-12 exp10/11 课程包入库与超前版对照

- **来源与入库**：`C:\Users\17613\Downloads\download_from_edge_server\exp10.zip`（SHA256 1CB2A569…F0E）、`exp11.zip`（SHA256 C5DE1BF2…33A）已复制入 `ref/课程发布包/`；解出工作副本 `prj3/exp10`（122 文件）、`prj3/exp11`（120 文件）并建 `prj2/logs/`；解包与源 zip 逐文件哈希核对 diff=0。
- **全量扫描：exp10/11 已跑过（超前版）**——`资料库\prj3_7_超前实验_未发布\prj3\` 内为超前完成版（myCPU 四文件已填）：exp10 n1~n36 全 PASS（`资料库\prj3_7_超前实验_未发布\prj3\logs\exp10_run.log`，2026-09-03）、exp11 n1~n46 全 PASS（`资料库\prj3_7_超前实验_未发布\prj3\logs\exp11_run.log`）；bit 已出（`_vivado\exp10`、`_vivado\exp11`，50 MHz：exp10 WNS+0.925/WHS+0.077、exp11 WNS+0.448/WHS+0.084，0 违规）；均未上板（当时板级未要求）。全量记录见 `资料库\研讨-计算机体系结构_README_20260904历史版.md`。
- **课程包 vs 超前版（官方包口径）对照**：新课程包与官方包 87 个文件不同（func 的 include / init.S / start.S / Makefile / 全部 n*.S / obj 镜像、gettrace 的 golden_trace.txt 与参考核 SimpleLACoreWrapRAM.v、sync_ram.v、create_project.tcl 等），且测试框架与课程 exp7~9 所用框架**逐字节同源**（asm.h、cpu_cde.h、test_config.h、n*.S 样例、sync_ram.v、mycpu_tb.v 均已哈希核对一致）——新课程包 = 课程修订框架 + 实验 10/11 镜像。`mycpu_tb.v` 与官方完全相同，**旧 myCPU 接口可直接复用**；但旧仿真与 bit 基于官方环境，对课程包**不直接生效，需按课程包复验**（测试范围不变：exp10 n1~n36、exp11 n1~n46；2026-10-12 复验通过，见下）。
- **复验结果（2026-10-12）**：超前版 myCPU 已拷入 `prj3/exp10`、`prj3/exp11`，课程包的 testbench / gettrace / inst_ram.mif 已同步进 `_vivado\exp10`、`exp11` 工程树；用 `run_sim_cli.bat 10` / `11`（Windows Vivado 2019.2 xsim）复跑：**exp10 n1~n36 全 PASS（1126075 ns）**、**exp11 n1~n46 全 PASS（1419475 ns）**，耗时 16 / 21 s、峰值约 224 MB；日志 `prj3/logs/exp10_xsim_run_20261012.log`、`exp11_xsim_run_20261012.log`。
- **待办**：① 课程包口径重出 bit（工程树已课程化，可跑 `build_all.tcl`）；② 之后再定提交与报告安排。
- **代码仓库（2026-10-13 建立；2026-10-14 重构为「工作区=仓库根」）**：远端 GitHub 公开仓库 https://github.com/tryone667/tmp--calab-ucas （main 分支）。2026-10-14 起本目录整体即仓库工作树；结构、两条线与清理记录见 §十五。

## 十三、2026-10-13 验收记录（exp7~11 全部通过）与 exp11 改进意见

- **验收通过**：截至 2026-10-13，exp7、exp8、exp9、exp10、exp11 全部通过验收（exp10/11 于 2026-10-13 课堂验收通过）。
- **exp11 改进意见（助教，用户转述）**：主题为「接口、模块、实例化、定义重复、信号空置」，具体例子：
  - ① 乘法（的模块化）实现可以放进 ALU、不必都堆在一个 always 里（除法同理，宜做成独立单元）；
  - ② 除法相关信号定义很冗余；
  - ③ 存在定义后未使用的信号，如 `alu_op[18]` 等（div/mod 编码进了 ALU 的 one-hot，但 ALU 根本不使用）；
  - ④ 重复定义，如 `ex_alu_is_div` 与 ID 侧同义判断（`id_is_divmod`）看起来一模一样。
- **处理与复验（2026-10-13 完成）**：
  - ① 除法抽成独立模块：`mycpu_top.v` 内新增 `module divider`（接口 `clk / reset / start / unsign / mod / a / b / busy / result`），`mycpu_top` 内 `u_divider` 实例化；原 FSM 全部收进模块（不再都堆在一个 always 里）。
  - ② 乘法保持 ALU 内实现（`alu.v` 的 `alu_op[15:17]`），本轮补注释、明确与除法的分工。
  - ③ `alu_op` 从 22 位收窄到 **18 位 `[17:0]`**：删掉 ALU 内从不使用的 div/mod 四个 one-hot 位（助教所指 `alu[18]` 一类空置信号）；div/mod 改由单一判断 `id_alu_is_div` 表达。
  - ④ 去重复定义：删除 `id_is_divmod` 与 `ex_alu_is_div = |ex_alu_op[21:18]` 两处同义写法，改为单一定义 `id_alu_is_div` + 流水线寄存器 `ex_alu_is_div`；中途引入又未用的 `id_alu_is_mod` / `ex_alu_is_mod` 一并去除（mod 选择由 divider 内部完成）。
  - ⑤ 全量审计：对 `mycpu_top.v` / `alu.v` 做「定义了但未使用」扫描，无残留。
  - **复验**：Vivado xsim 复跑 exp11，**n1~n46 全 PASS**，`$finish` = **1419475 ns，与改动前完全一致**（逐拍等价）；日志 `prj3/logs/exp11_xsim_run_20261013_clean.log`。改动量：alu.v +4/−4、mycpu_top.v +122/−83（721 → 760 行，净增即 divider 模块；2026-10-14 另修正一处残留注释 +2/−2）。
- **提交仓库**：exp11 清理后的 RTL、重制的 `exp10_to_exp11.patch` 与复验日志已同步推送（GitHub `tryone667/tmp--calab-ucas`；2026-10-14 起仓库即工作区根目录）。

## 十四、2026-10-13 助教反馈讨论记录（补充留档）

- **来源与话题**：用户就 exp11 乘法/除法/ALU 的信号组织（除法器现为 `mycpu_top.v` EX 段内联状态机；`alu_op[21:18]` 传入 ALU 但内部未使用；顶层另行拼接 div 结果）请助教评估，助教回复如下五个关键词。
- **助教意见（原话关键词，用户转述，逐字）**：接口、模块、实例化、定义重复、信号空置。
- **关联备注（整理时按讨论语境补充，供后续与助教核对）**：
  - **接口 / 模块 / 实例化**：除法器宜做成独立 module（`div_unit`，或将 mul 一并收进的 `mdu`）并显式例化——接口最小化、职责清晰；避免在顶层 EX 内联裸状态机（现 `mycpu_top.v` L489-557 一带）。
  - **信号空置**：`alu_op[21:18]`（div 家族四位独热）在 `alu.v` 内无人消费（其注释即 "handled in EX, not here"）；div 执行期间组合 ALU 的输出被 L606 的结果 mux 丢弃。
  - **定义重复**：同一信息多套表达——div 家族在 `alu_op` 独热与除法器 accept 时翻译出的内部状态位（unsigned / mod / q_neg / r_neg）各存一份；46 条 `inst_*` 与 22 位 `alu_op` 亦属两级重复编码（对应两级译码 / 字段化压缩方向）。
- **相关代码位置（exp11）**：`prj3/exp11/myCPU/mycpu_top.v` L466、L479、L586、L489-557、L597-607；`prj3/exp11/myCPU/alu.v` `alu_op[15..17]`（乘法）、`[21..18]`（未用）。
- **处理结果（2026-10-13 晚，见 §十三）**：div 已独立成 `divider` 模块并显式例化；`alu_op` 中 div/mod 四位直接删除（收窄到 18 位；因 ALU 内无消费者，比「收敛为两位」更彻底）；去重与空置信号清理完成，xsim 复验逐拍等价。`mul/div 共享 MDU`（`mdu` 命名）仍为长线方向，未做。


## 十五、2026-10-14 结构整理：工作区 = 仓库、两条线分离

- **工作区即仓库**：`C:\course_files\2026_autumn\研讨-计算机体系结构\` 自 2026-10-14 起就是 git 工作树（`.git` 在根目录）；以后各机器 **`git pull` 即直接铺平更新**，新机器 `git clone` 到任意目录即得工作区骨架（课程发布包等本地件按需自备）。远端不变：`tryone667/tmp--calab-ucas`。
- **prj 平铺（按提交批次，2026-10-14 晚修正）**：`prj1` = exp1/6，`prj2` = exp7/8/9，`prj3` = exp10/11，`prj4` = exp12/13（后续顺延）；每 exp 收录 `myCPU/` + `patch/`（部分带 `reading/`），日志集中在 `prjN/logs/`；exp6 基线归位 `prj1/exp6/ref_sc`（exp6→exp7 patch 的应用对象，原 `exp7/baseline_ref_sc`）。
- **两条线**：`prj1/`~`prj4/` = 代码线；`viz/`（verilog-viz + datapath-preview）= 可视化线。viz 自包含，对代码只有单向、按需的低耦合（刷新预览时由 `datapath_gen.py` 重新生成），互不改写。
- **删除（用户确认不再需要）**：`同学参考/`、根目录 `给同学_exp8or9_提交包_20260929.zip`（2026-10-13）；`上板工具/`、`验收准备/`、`exp8_RTL设计说明.md`（2026-10-14 追加，说明/验收类文件不再保留；上板流程见 §八，文件可从 git 历史找回）。
- **本地保留但不入库**（见 `.gitignore`）：`ref/`（课程发布包 + 课程讲义，`ref/README.md` 除外）、`patch/`、各 exp 的 `func/ gettrace/ soc_verify/ module_verify/`（课程包重内容）、历史遗留目录（`prj1/exp6_wt_answer/`、`prj1/sim/`、`prj1/sim_exp1/`、`prj2/exp7_refactor/`）。
- **对应关系**：批次正式口径 = `prj1=exp1/6、prj2=exp7/8/9、prj3=exp10/11、prj4=exp12/13`（10-14 早先曾把 exp10/11 并入 prj2，晚间已归位；以本口径为准）；原独立仓库目录 `loongarch-cpu-labs/` 已并入工作区根（即本目录）。
- **补丁链（仓库内）**：`prj1/exp6/ref_sc` —`exp6_to_exp7`→ exp7 —`exp7_to_exp8`→ exp8 —`exp8_to_exp9`→ exp9 —（`mycpu_exp10_11_vs_exp9.patch`，exp10/11 合并提交、相对 exp9）→ exp11 —`exp11_to_exp12`→ exp12 —`exp12_to_exp13`→ exp13 —`exp13_to_exp14`→ exp14；exp10 仅为中间检查点（仓库内保留 `exp9_to_exp10.patch` 作记录，不属提交链）。
- **本次重构提交**：`6ed35e9`（远端 main）。

## 十六、2026-10-14 晚：prj 批次修正与 exp12/13 课程包入库

- **批次口径修正（用户确认）**：`prj1` = exp1/6；`prj2` = exp7/8/9；`prj3` = exp10/11；`prj4` = exp12/13。当日早些时候的「exp10/11 并入 prj2」已回退——`prj3/exp10`、`prj3/exp11` 与 `prj3/logs/`（3 个 xsim 日志）就位；`reports/` 的 prj 分法与此一致（prj2=专题一、prj3=专题二、prj4=专题三预留）。
- **exp12/13 入库**：源 `C:\Users\17613\Downloads\download_from_edge_server\exp12.zip`（SHA256 `533441148D0E2B3A3B293725484E0DACD7138C4067FE26259712E2FFED21A8BC`）、`exp13.zip`（SHA256 `7656EA67260FCF0A7F17A56C789ED7A8CC033879077D09C45622EE5FB680F47A`）已复制入 `ref/课程发布包/`，解出工作副本 `prj4/exp12`、`prj4/exp13`（各 120 文件，与 zip 逐文件哈希核对 diff=0）+ `prj4/logs/`。测试范围：exp12 = n1~n47（TEST1~4）、exp13 = n1~n58（TEST1~5）。
- **对照结论（同 exp10/11 模式）**：新课程包 vs 官方 Lab06 包 87 个文件差异、vs 超前版同款 87 差异；框架文件（`asm.h` / `cpu_cde.h` / `test_config.h` / `mycpu_tb.v` / `sync_ram.v`）与课程 exp11 **逐字节一致**；`mycpu_tb.v` 与官方相同 → **超前版 myCPU 接口可直接复用；但旧仿真对课程包不直接生效，需按课程包复验**。
- **超前版记录（资料库 prj4）**：exp12 n1~n47 全 PASS（1438135 ns）、exp13 n1~n58 全 PASS（2041805 ns）；bit 已出（WNS+0.403/WHS+0.108、WNS+0.279/WHS+0.115），未上板。`prj4/logs/` 已留档 4 份运行/综合日志。
- **复验结果（2026-10-14）**：已完成——超前版 `myCPU/` 拷入 `prj4/exp12`、`prj4/exp13`，课程包 testbench / gettrace / inst_ram.mif 同步进 `_vivado\exp12`、`exp13`。**exp12 n1~n47 全 PASS（1424705 ns）**；**exp13 首跑在 n49 失败**：`csrwr $r12,0x4`（ECFG）旧值参考 0x1bff vs 实现 0x1fff——手册表 7-5 规定 **ECFG bit10 为保留位 R0（恒读 0）**，我们的写路径把它当普通位存了；修复（`ectl_w` 结果掩 `& 13'h1bff`）后 **n1~n58 全 PASS（2029595 ns）**。日志：`prj4/logs/exp12_xsim_run_20261014.log`、`prj4/logs/exp13_xsim_run_20261014.log`；失败版留档 `exp13_xsim_run_20261014_fail_ecfg_bit10.log`。
- **待办**：课程包口径重出 bit（工程树已课程化，跑 `build_all.tcl`）；之后按批打包提交（exp12/13 增量 patch 待生成）。

## 十七、2026-10-14 晚（二）：exp11 优化与 prj3/4 报告 Demo

- **exp11 除法器优化（prj3）**：`divider` 重构——① 平凡快速路径（除数/被除数 0、`|被除数| < |除数|` 当拍完成、不停顿）；② 对齐迭代（除数左移对齐被除数最高位，只产生有效商位；平均迭代数 32 → 个位数，上界仍 32）。结构上移除 64 位 `acc` 与步进计数。
- **复验**：课程包 xsim **n1~n46 全 PASS**；`$finish` **1419475 → 1234675 ns（约 -13%）**；日志 `prj3/logs/exp11_xsim_run_20261014_opt.log`（优化前版 `exp11_xsim_run_20261013_clean.log` 保留）。`exp10→exp11` 补丁已重制（25324 B）并闭环复验（逐字节一致）。
- **报告 Demo（待优化）**：`reports/prj3/02_添加用户态指令设计专题_实验报告.md`（实践 10/11）、`reports/prj4/03_异常与中断设计专题_实验报告.md`（实践 12/13）——均标注「Demo v0：已跑通；报告待优化」；prj4 稿已含 ECFG 保留位（R0）bug 的完整定位/修复记录。（更新：prj3 稿已升级 v1——新增「课上助教反馈与对应优化」核心章节并整理排版，出 3 页 PDF；顺带修复 prj2 的 01 报告 PDF 一处误生成水印。）
- **待办**：① 报告打磨（补图、补调试案例、统一体例）；② 课程包口径 bit 重出（exp10/11/12/13）；③ exp12/13 增量 patch 生成。

## 十八、2026-10-14 晚（三）：exp9 前递选路优化（prj2）

- **背景（助教反馈）**：exp9 验收后助教建议——三路前递的四选一优先级链把“不前递”（占比最高的常见情形）压在了链条末端；应改为**先判断“要不要前递”**：不前递直接读寄存器堆，需要前递再走 EX > MEM > WB 优先级链。
- **改动**（`prj2/exp9/myCPU/mycpu_top.v`，`id_rj_value` / `id_rkd_value` 两处）：拆成“hit 判定 + 两级选择”——`rj_fwd_hit = fwd_ex | fwd_mem | fwd_wb`、内层 `fwd_ex ? ex : (fwd_mem ? mem : wb)`、末级 `hit ? 前递值 : rf_rdata`。语义不变；寄存器堆读出值由穿三级选择链变为只过一级 2:1 选择。
- **等价性复验**：课程包 xsim **n1~n20 全 PASS**，20 个测试点时刻与 `$finish`（640355 ns）与改前**逐点一致**（逐拍等价）；日志 `prj2/logs/exp9_xsim_run_20261014_fwdopt.log`（基线 `exp9_xsim_run_20260929.log`）。
- **时序**：重跑综合 / 实现 / 出 bit（2026-10-14 17:26）——布线后 **WNS 2.067 / TNS 0.000 / WHS 0.063 ns**（优化前 2.112 / 0.000 / 0.085；差异约 0.2% 周期，属实现重排与布线波动量级，两版均满收敛）；日志 `prj2/logs/exp9_vivado_20261014_fwdopt.log`。新 bit 在 `_vivado\exp9\soc_verify\soc_bram\run_vivado\project\loongson.runs\impl_1\soc_lite_top.bit`（未上板）。
- **补丁链**：`exp8_to_exp9.patch` 重制（4051 → 4361 B）并全链闭环复验——`ref_sc → exp7 → exp8 → exp9` 三段 `git -c core.autocrlf=false apply` 后与各目标版本逐字节一致。
- **报告**：prj2 报告升级——新增「四、课上助教反馈与对应优化」章节（优化前后对照 + 关键路径说明），验证表补优化行；重出 PDF（初版 10 页，当日晚按提交口径精简为 7 页，见下条）。
- **报告提交版重排（当日晚续，用户对照同学参考件口径）**：prj2 报告全文精简（10 → 7 页），删除全部内部路径引用（日志/工程/补丁链等提交后读者看不到的引用，改用文字描述）；PDF 换素色排版（标题/表格不再用蓝色主题；三张插图为报告自身内容，保留原配色）。生成工具 `md2pdf_report.py` 新增可选样式参数 `plain`（不传时仍为原彩色版，供后续报告选用）。
- **待办**：① 报告打磨（补图、补调试案例、统一体例）；② 课程包口径 bit 重出（exp10/11/12/13）；③ exp9 提交包按新 RTL + 新 bit 重打包；④ exp12/13 增量 patch 生成。

## 十九、2026-10-14 晚（四）：prj3 报告提交版重排

- 与 prj2 同一口径重排 `reports/prj3/02_添加用户态指令设计专题_实验报告.md`：去内部路径引用、压缩语言、统一编号与表格；PDF 换素色排版（主题不蓝；本报告无插图）。出 3 页 PDF：`reports/prj3/02_添加用户态指令设计专题_实验报告_林岳_2024K8009929018.pdf`。
- 复核：乘法→8 个 DSP48E1（综合利用率报告核对）；`divider` 接口与 `prj3/exp11/myCPU/mycpu_top.v` 中实例化逐字一致；WNS +0.925 / +0.448 ns 取自超前版综合日志（课程包口径 bit 重出待办仍有效）。
- **组内报告**：作者栏暂留林岳/学号占位，待小组名单确定后替换；`reports/prj3/README.md` 已同步状态。

## 二十、2026-10-26：exp13 提交包与 bit 重出（10-27 验收）

- **验收安排**：课程进度表第 9 周（2026-10-27，周二）检查实践任务 12、13 上板演示并总结评价；当前进度到 exp13（exp14 课程包尚未发布）。
- **exp13 提交包**：`patch/prj4_exp13_3.zip`（结构同前：`prj4_3/{myCPU,patch,soc_lite_top.bit}`）；patch 为 `exp12→exp13`（15966 B，仅 `mycpu_top.v`，+166/−28），闭环复验逐字节一致。
- **bit 重出**（课程包 RTL，含 ECFG bit10 修复）：综合/实现 0 Error，布线后 WNS 0.081 ns / TNS 0.000 / WHS 0.111 ns（约束满足，余量较紧）；日志 `prj4/logs/exp13_vivado_20261026.log`。
- **exp12/13 验证**：exp12 n1~n47 PASS（1424705 ns）；exp13 n1~n58 PASS（2029595 ns）。

## 二十一、2026-10-27：小组实验提交命名规则变更（去掉学号）

- **规则**：从 2026-10-27 起，本课程实验均为**小组实验**，提交物命名不再带个人学号——把原来命名的最后一串学号删掉即可：
  - 提交包：`prjN_expM_箱子号.zip`（原 `prjN_expM_箱子号_学号.zip`）
  - 包内顶层目录：`prjN_箱子号/`（原 `prjN_箱子号_学号/`）
  - patch 文件名本来就不含学号，保持不变（如 `mycpu_exp13_vs_exp12.patch`）
- 历史提交包（exp7~exp12）保留原名不动；从 exp13 起按新规则命名——exp13 已重打包为 `patch/prj4_exp13_3.zip`（包内顶层 `prj4_3/`），旧名文件已删除。
- 以后新建提交包、写报告、整理目录时，一律不再添加学号。

## 二十二、2026-11-02：prj5（exp14/15/16）课程包入库与复验

- **课程包入库**：`ref/课程发布包/exp14.zip`、`exp15.zip`、`exp16.zip`（SHA256：exp14 `A37638A5…DF0E62`、exp15 `B9990B31…C9E0D6`、exp16 `E868F31F…C44DB20`；**exp15 与 exp16 包内容逐字节相同**）。
- **工作区**：按批次新建 `prj5/exp14~16`（myCPU + patch；func/gettrace/soc_verify 本地保留不入库）；myCPU 采用资料库超前版，并补上 exp13 的 ECFG bit10 修复（`& 13'h1bff`）。
- **复验（iverilog 11，课程包新 func/gettrace/tb）**：

  | 实验 | 结果 | 最后测试点 |
  |---|---|---|
  | exp14 | n1~n58 全 PASS | 9834235 ns（流水化除法版） |
  | exp15 | n1~n58 全 PASS | 7870555 ns |
  | exp16 | n1~n58 全 PASS | 7870555 ns |

  日志 `prj5/logs/exp14_iverilog_20261102_pipelined.log`、`exp15_iverilog_20261102.log`、`exp16_iverilog_20261102.log`。
- **包/代码问题与处理**：
  1. 新 exp14 包 `confreg.v` 缺 `wire conf_we;`（exp15/16 有），在 `default_nettype none` 下 iverilog 无法隐式建网 → 本地补声明（课程包缺陷，记录备查）。
  2. 超前版 exp14/15/16 的 CSR 未带 exp13 的 ECFG bit10 屏蔽，n49 读到 0x1fff（参考 0x1bff）→ 三份 myCPU 均补 `& 13'h1bff` 后全过。
  3. 新 tb 使用 `$fscanf(...)` 语句形式（Vivado 允许、iverilog 11 不接受）→ 本地改为返回值赋值（仅仿真兼容，不影响逻辑）。
- **exp15/16 同源**：两包 119 个文件逐字节相同；超前版 exp15/16 的 `mycpu_top.v` 也相同（单拍 AXI4，len=0/INCR）。若课程要求 exp16 做性能优化（burst/outstanding），当前版本尚未体现——待与课程口径确认。
- **exp14 代码优化（出 patch 前）**：把 exp11 已验收的清理移植到 exp14——除法器抽成独立 `divider` 模块并显式例化、`alu_op` 22→18 位、div 判定单一化；并在模块内实现**流水化 clz 快路径**（平凡情形当拍完成；非平凡分 SHIFT/LOAD/ITER 三拍后逐位迭代）。
- **除法算法落地**：直接搬运的单拍 clz 版本组合路径无法满足 50 MHz；改为流水化实现后通过综合与时序验证。复跑 **n1~n58 全 PASS，9834235 ns（较改造前 9946285 ns 约 -1.1%）**，仿真日志 `prj5/logs/exp14_iverilog_20261102_pipelined.log`。
- **exp14 bit 重出（2026-11-02）**：post-physopt **WNS +0.006 / TNS 0.000 / WHS +0.036 ns**（约束满足、0 失败端点；余量极小，上板需实测）；日志 `prj5/logs/exp14_vivado_20261102_opt.log`。
- **exp14 提交包**：`patch/prj5_exp14_3.zip`（`prj5_3/{myCPU, patch/mycpu_exp14_vs_exp13.patch, soc_lite_top.bit}`）；13→14 patch 26286 B，闭环复验逐字节一致。
- **待办（2026-11-10/11-17 已处理 ①②）**：① exp15/16 仍为旧内联除法器，后续套用 exp14 的清理与流水化除法；② exp15/16 的 bit 与 patch 链；③ exp16 与课程确认是否需要 burst/outstanding —— ①②见 §二十六（exp15 已重做；exp16 承接 exp15），③ 两课程包逐字节相同，暂无线索。

## 二十三、2026-11-02 晚：exp14 之前按验收版本定版（血缘澄清）

- **定版原则**：exp14 之前（prj2/prj3/prj4）的 myCPU 与 patch 一律以**验收时提交的 zip** 为准，不再改动。
- **恢复内容**：
  - `prj2/exp9`：myCPU 与 `exp8_to_exp9.patch` 从 `patch/prj2_exp9_3_2024K8009929018.zip` 还原（撤掉 10-14 的 hit-first 课后实验）。
  - `prj3/exp11`：myCPU 与提交 patch 从 `patch/prj3_exp10_11_3_2024K8009929018.zip` 还原（撤掉课后清理与 clz 实验）；提交 patch 名为 `mycpu_exp10_11_vs_exp9.patch`（**相对 exp9 的合并 patch**）。
  - `prj2/exp7`、`prj2/exp8`、`prj3/exp10`、`prj4/exp12`、`prj4/exp13` 经哈希比对已与提交包一致，未动。
- **真实提交链**：`exp6 → 7 → 8 → 9 →（exp10+11 合并 patch，相对 exp9）→ 12 → 13 →（13→14，含类 SRAM 接口 + 清理）→ 14`。`prj3/exp10` 只是中间检查点（n1~n36），没有单独的提交 patch。
- **血缘说明（重要）**：
  - exp12/13 的 RTL 来自 `资料库\prj3_7_超前实验_未发布\prj4` 的独立超前版（旧内联除法器），不是从 exp11 课后优化版继续做的；
  - exp14 同样来自 `资料库\...\prj5` 的超前版，今天补了 ECFG 修复并把 exp11 的结构清理移植进来（于是 13→14 patch 里包含清理）；
  - 因此“代码血缘”与“提交 patch 链”是两回事：patch 链连续，但每个实验最初都从各自的独立超前版起步。
- **课后实验作废**：exp9 的 hit-first 前递优化、exp11 的清理+clz 除法，均未进入任何提交包；clz 综合不收敛（WNS −4.026），已放弃。
- **报告已收敛（2026-11-02）**：prj2/prj3 按验收版 RTL 重写并重出 PDF（6 页 / 2 页），不再写课后实验；prj4 升级为提交版（2 页，含血缘说明）；prj5 初版已出（3 页）。

## 二十四、2026-11-02：实验工作规矩（定死）

1. **旧实验冻结**：exp14 之前的 myCPU / patch / 提交包一律以验收时提交的 zip 为准，不再改动。
2. **报告与 patch 对齐、优化要有下落**：报告可以记录验收后完成的优化，但必须在下一份报告中写清它是否落地（已合并进哪个 patch，或因时间/协作原因未合并）；不允许“上一份报告写了、下一份悄悄消失”。
3. **不得无脑从超前包拉**：从 exp14 起，每个实验必须延续上一版**验收 RTL**，在理解设计的基础上做优化和拓展；超前包只作参考，不直接整包替换。
4. **课后实验不混入交付**：未进入提交 patch 的课后探索（如 exp9 的 hit-first、exp11 的除法器算法试验）不写进报告；失败的方案直接废弃，不留记录、不进 patch。
5. **本组结构清理的归属**：exp11 验收后提出的结构清理（独立 `divider` 模块、18 位 `alu_op`、判定去重）未进 exp12/13（组内同学版本），已在 exp13→exp14 的 patch 中统一补入，并在专题四报告中说明。
6. **命名**：小组实验不再带学号，提交包 `prjN_expM_箱子号.zip`，包内顶层 `prjN_箱子号/`（见 §二十一）。

## 二十五、2026-11-02：优化台账与当前缺口（2026-11-17 更新 exp15/16 两行）

| 优化 | 状态 | 落在哪里 |
|---|---|---|
| exp9 前递 hit-first | 课后实验，未进 exp9/exp10 patch；报告不写 | 无（工作副本已还原为验收版） |
| exp11 结构清理（divider 模块、`alu_op` 18、去重） | **exp11 验收后助教建议加**，当时准备加；但 exp12/13 由组内同学完成、没加上；**到 exp14 才补入**（提交基线里 11/12/13 均无） | exp13→exp14 patch / exp14 提交包 |
| exp11 除法 clz 对齐迭代 | **已在 exp14 落地（流水化 SHIFT/LOAD/ITER）**；仿真 -1.1% | exp13→exp14 patch / exp14 包 |
| exp14 类 SRAM 握手 + 清理 + 流水化除法 | 已进 13→14 patch、bit、包（WNS +0.006） | prj5/exp14 |
| exp15/16 结构补齐 | **exp15 已完成（2026-11-10，远程 agent 重做为单 AXI4 主口，保留 exp14 的 `divider`/18 位 `alu_op`）；exp16 承接 exp15，并补做助教提的 fetch 结构整理** | `prj5/exp15/patch/exp14_to_exp15.patch`（12461 B）/ exp15；`prj5/exp16/patch/exp15_to_exp16.patch`（4149 B：注释 + fetch 控制/pc/inst 分块）/ exp16 |
| exp15/16 AXI 功能 | **新版 RTL 已用 Vivado xsim 复验 n1~n58 PASS（2026-11-17，7733045 ns，两版逐点一致）**；**exp15、exp16 两版上板均跑通（2026-11-17）**；11-02 的 7870555 ns 与 09-04 的 bit 属超前版，**作废** | `prj5/logs/exp15_xsim_20261117.log`、`exp16_xsim_20261117.log`；提交包 `prj5_exp15_3.zip` / `prj5_exp16_3.zip` |

- **助教在 exp14 验收后提的四点（2026-11-17 补记）**：
  1. 请求和发起重新定义、合成一个 always 块；
  2. 信号与 `pc`、`inst` 拆开；
  3. “exp11 完的优化版本没进 exp12/13”；
  4. “15 里加上优化”。
  其中 **③④ 经核对 exp14 实际已包含**（当时以为漏加了，其实没漏），如实保留现状即可，忽略。**①② 只在 exp16 落地**（exp15 的 patch 已提交、不能改）：fetch 的请求/发起/响应/冲刷控制合成一个 always 块，PC 数据通路与 instruction 数据通路各拆一个独立 always 块；重跑 xsim **n1~n58 PASS、最后测试点 7733045 ns、`$finish` 7735215 ns，与 exp15 逐点一致**——纯结构等价改写，行为不变。

- **当前待办**：`reports/prj5/04_*.md` 验证表仍是 11-02 旧版数字，待按新 RTL 重写；其余事项均已闭合。
- exp10 没有单独 patch 是提交方式决定的（exp10/11 合并提交，patch 相对 exp9），不算缺口。

## 二十六、2026-11-10/11-17：exp15 按 exp14 基线重做、验收，exp16 承接

- **执行方式**：2026-11-10 由远程 agent（SSH 到本机）直接改写工作区，未留文档；2026-11-17 本次逐项核对代码/日志后补记本节。
- **exp15 RTL 重做（11-10 17:35）**：`prj5/exp15/myCPU` 换成“exp14 核心 + 单一共享 AXI4 主口”版本（`mycpu_top.v` 50786 B / 1315 行，端口为 `aclk/aresetn` + AR/R/AW/W/B 全通道）。流水线内部仍驱动**虚拟类 SRAM 握手**（`inst_sram_*`/`data_sram_*`），文件末尾新增 AXI 适配器：读通道单笔在途（`rd_st` 0/1/2；`rd_is_if` 区分取指/访存；重定向时 `rd_discard` 丢弃迟到的 R 响应），写通道 AW/W 各自握手后再等 B；EX 数据请求优先于 IF 取指。`alu.v` 同步为 exp14 的 18 位 `alu_op` 版本；`divider` 模块与 `id_alu_is_div` 去重全部保留（`id_alu_is_div` 只是从 ID 段移到除法器旁，纯位置调整）。**相对 exp14 的实质新增只有 AXI 适配器**——`divider`、18 位 `alu_op`、判重都是 exp14 就有的，本版只是承接（旧版 exp15/16 是超前包的内联除法器版，所以看起来像“新加了个 divider”）。
- **14→15 patch**：`prj5/exp15/patch/exp14_to_exp15.patch`（12461 B，仅 `mycpu_top.v`，**+232/−34**）。**基线核对**：patch 头 `index a3488f6..1c39f53`，`a3488f6` 实测正是 `exp14/myCPU/mycpu_top.v` 的 blob、`1c39f53` 是 exp15（旧 exp15 的 blob 是 `25cacdd`）；把它套到**旧 exp15** 上 `git apply --check` 直接失败，套 exp13/exp16 也失败，只有套 exp14 通过——所以它是 **14→15**，不是“15 旧→15 新”（后者是 +173/−87，与 patch 的 +232/−34 无关，别混）。本次复核闭环：`exp14/myCPU` + patch → 与 `exp15/myCPU` 四文件**逐字节一致**（SHA256）。
- **全链重建（2026-11-17 复核）**：从 `prj1/exp6/ref_sc` 起**只用 patch** 依次 `6→7→8→9→（10+11 合并）→12→13→14→15→16`，每一步都与目标版四文件逐字节一致，最终等于 `prj5/exp16/myCPU`——链上无缺口。exp10 只是记录分支（`exp9_to_exp10.patch` 能闭环但未进提交链）。
- **exp15 bit（11-10 17:36~17:57）**：工程 `_vivado\exp15_g`（`build_all.tcl`：综合 → 实现 → 布线后 `phys_opt_design -directive Explore` → 重写 bit）。布线后 **WNS +0.223 / TNS 0.000 / WHS +0.025 ns**，约束全满足；bit `soc_verify/soc_axi/run_vivado/soc_lite_top.bit`（9 730 761 B）。
- **验收（11-17）**：exp15 **通过**；课程口径 exp15/exp16 **合并验收**。
- **exp16 承接 + 结构整理（11-17）**：`prj5/exp16/myCPU` 先承接 exp15 的 RTL（四文件逐字节相同），再按助教在 exp14 验收后提的 ①② 做**纯结构改写**（详见 §二十五）：fetch 的**请求/发起/响应/冲刷控制合成一个 always 块**，**PC 数据通路与 instruction 数据通路各拆一个独立 always 块**（原先把控制与 pc/inst 全挤在一个块里）。`prj5/exp16/patch/exp15_to_exp16.patch` 重制为 **4149 B（`mycpu_top.v`，+36/−15）**，闭环复验逐字节一致。行为不变：重跑 xsim **n1~n58 PASS、最后测试点 7733045 ns、`$finish` 7735215 ns，与 exp15 逐点一致**（日志 `prj5/logs/exp16_xsim_20261117_refactor.log`）。bit 在 `_vivado\exp16_g` 重出（`build_all.tcl` 同 exp15）：布线后 **WNS +0.083 / TNS 0.000 / WHS +0.037 ns**，约束全满足，bit 9 730 761 B，日志 `prj5/logs/exp16_vivado_20261117_refactor.log`；提交包 `patch/prj5_exp16_3.zip` 已按新 RTL/patch/bit 重打（673 195 B）；exp15 包 `patch/prj5_exp15_3.zip` 不动。
- **验证（新版口径，2026-11-17，Vivado xsim）**：exp15、exp16 各跑一遍课程包 `soc_axi` 测试台（行为级 `axi_crossbar_1x2.v` / `axi_ram.v`，`SIMU_USE_PLL=0`，tb 传 `SIMULATION=1`，故不例化 PLL）：两版均 **n1~n58 全 PASS**，最后测试点 **7733045 ns**、`$finish` 7735215 ns（两版逐点一致）；exp16 结构改写后又单独复跑一次，仍是同两点同一时刻。日志 `prj5/logs/exp15_xsim_20261117.log`、`exp16_xsim_20261117.log`、`exp16_xsim_20261117_refactor.log`。综合/实现：exp15 WNS +0.223 / WHS +0.025，exp16（改写后）WNS +0.083 / WHS +0.037，均 0 失败端点、约束满足。
- **超前版作废（用户 2026-11-17 口径）**：超前版的综合与上板记录一律无效——**2026-09-04 的 `_vivado\exp15`、`exp16` 两套 bit，以及 11-02 的 iverilog PASS（7870555 ns）都不能当验证依据**；只有 11-10 的 `exp15_g` 与 11-17 的 `exp16_g` 这一轮算数。**2026-11-17 已把作废工程归档**：`_vivado\_archive_20261117\`（含 exp15/exp16/exp17~20 超前版、exp14_prev20261102、重复的 exp14_opt、exp7_cls/exp8_cls，附 README 说明）；有效工程为 `_vivado\exp14`、`exp15_g`、`exp16_g`、`div_check`。
- **提交包**：`patch/prj5_exp15_3.zip`、`patch/prj5_exp16_3.zip`（结构同前，含对应新版 bit）。**exp16 结构改写后的新 bit 上板也跑通（2026-11-17，用户确认）**——即 exp15、exp16 两版、含 exp16 整理后的版本，上板全部通过。
- **工作规矩重申（用户 2026-11-17 口径）**：以后每个实验一律从**上一实验的代码**往后改（适配、优化），不得从超前实验包整包抄；exp16 即按此执行（从 exp15 承接，而不是从资料库超前版重来）。
## 二十七、2026-11-17：实验规矩定死（patch 唯一基线、禁止抄超前包）

1. **patch = 唯一历史基线**：prjN/expM/patch/*.patch 的内容就是该实验相对上一实验的全部改动，**一字不改**；exp15 及之前已提交的 patch 全部冻结，今后核对一律以 patch 为准，不以任何旧副本/旧工程为准。15→16 是唯一还可改的一条（现为：注释 + fetch 请求/发起控制合块、pc/inst 数据通路拆块，4149 B）。
2. **禁止整包抄超前实验**：每个实验必须从**上一个实验的验收代码**（= 已提交 patch 应用后的结果）出发，理解后修改、适配、优化；资料库\prj3_7_超前实验_未发布 等超前包只作参考，**不得整包替换**。
3. **先跑通、再优化**：每个实验先把功能仿真跑到全 PASS（Vivado xsim 为准）再谈优化；优化必须做逐点/逐拍等价复验 + 综合时序达标才算落地，没落地的只能写成“评估”。
4. **废弃版本不留副本**：被否决的实现（如 clz 单拍组合版）不得留在工作树或工程树里被误当基线；失败记录只保留日志。
5. **命名定死（团体实验不带学号）**：从 **exp13**（第一个去学号的包 patch/prj4_exp13_3.zip，2026-10-27）起，所有团体实验统一：
   - 提交包 prjN_expM_箱子号.zip；包内顶层 prjN_箱子号/；包内 patch 名 mycpu_expM_vs_expN.patch；
   - 一律**不写学号**、不加描述后缀；历史包（exp7~exp12）原名保留不动。
   - 现状：patch/prj5_exp15_3.zip、patch/prj5_exp16_3.zip 均符合。
6. **报告**：各专题报告归档后由本人逐份 merge，agent 只维护索引、不代改内容。

- **patch 链（唯一基线）**：
ef_sc → 7 → 8 → 9 →（10+11 合并）→ 12 → 13 → 14 → 15 → 16。2026-11-17 复核：从 prj1/exp6/ref_sc 起只用 patch 逐段重建，每段与目标版四文件逐字节一致，最终等于 prj5/exp16/myCPU；exp10 仅记录分支（exp9_to_exp10.patch），不单独提交。
- **废弃清单（只作历史，禁止作为起点）**：
  - 超前版 exp14/15/16（资料库\prj3_7_超前实验_未发布\prj5，旧 exp15 blob 25cacdd）与 `_vivado\_archive_20261117\` 下的 exp15、exp16、exp14_prev20261102 旧工程；
  - exp11 课后清理版（_vivado\exp11\myCPU 的 27 246 B 副本，含 divider 模块，不是提交基线）；
  - **clz 单拍组合版**：源码只存在于 git 历史（35da262 加入、175c40 回退），工作区/资料库/Vivado 工程树内已无副本；保留失败日志 prj5/logs/exp14_vivado_20261102_fastdiv_wns-4.026.log 作证据；
  - 旧链提交包 patch/prj2_exp7_3_2024K8009929018_old20260908.zip。
- **patch 里有没有 clz 失败场景**：没有。10 份 patch 中只有 exp13_to_exp14.patch（6 处 clz，均为流水化 SHIFT/LOAD/ITER）与 exp14_to_exp15.patch（1 处，仅头部注释提到“pipelined clz fast path”）；其余 0 处。失败的单拍组合版从未进入任何 patch，跑通的流水化版不算。

## 二十八、2026-12-08：prj7（exp20~23）发布、exp20 Cache 模块（2 路/硬件初始化）跑通并上板

- **拉仓库（12-08 12:50）**：origin 新增 `67f3b82 Create prj6`、`010d6a5 prj6`（作者 Gsbt，组内同学）= `prj6/exp19`（myCPU 集成 TLB、`exp16_to_exp19.patch` 588 行、`tests/tlb_tb.v` 单测与两份 Vivado 日志）；本地已 fast-forward 到 `010d6a5`。拉取前 `~/.ssh/config` 首字节带 UTF-8 BOM 导致 `git pull` 报 `Bad configuration option: \357\273\277host`，本次用 `ssh -F <无 BOM 临时副本>` 绕过，**未改用户 `.ssh/config`**。
- **新包入库（prj7 = exp20~23）**：`ref/课程发布包/` 新增 `exp20.zip`~`exp23.zip`，另补 prj6 口径的 `exp17/18/19.zip`；`ref/课程讲义/` 新增 `prj7_CACHE设计实验.pdf`（17 页：RAM 组织、访问行为、流水线时序、替换/填入、硬件初始化、non-cacheable、CACOP）。exp20 = **Cache 模块设计**（module_cache，单独开发，非 func 测试）。
- **exp20 包内容**（11 KB，5 文件）：`rtl/cache_top.v`（自检测试平台 + 数码管）、`testbench/testbench.v`、`constraints/cache_top.xdc`、`rtl/xilinx_ip/clk_pll.xci`（100M→50M）、`run_vivado/create_project.tcl`（显式加 `myCPU/cache.v`）。要写的就是 `cache.v`。
  - 平台语义：每组写 4 个同 index 不同 tag 的行（tag/data 由 `pseudo_random_23` 生成），第 4 个 word 只给 `wstrb=0111`（留 byte3=0xff 验字节使能）；写阶段内存回读恒 `32'hffffffff`，读阶段再逐行比对；失败判据 `replace_wrong`（写回数据不符）/ `cacheres_wrong`（读数据不符）。
  - 判据：仿真 `index ff finished` + `----PASS!!!`；板卡数码管停在 `ff`。
- **按 PPT 对齐后的设计**（`prj7/exp20/myCPU/cache.v`，重写；9 月超前版是 4 路轮询，已弃用）：
  - **2 路组相联 × 256 组 × 16 B 行**（8 KB）：tag 20 / index 8 / offset 4；
  - 存储按 PPT 第 6 页的 RAM 组织：每路一片 **{tag, V} 21 位**、两片 **64 位 data**（word0/1 与 word2/3）、一片 **1 位 Dirty**；lookup 同时读两路 tag/V；
  - **写回 + 写分配**、**伪随机替换**（16 位 LFSR，PPT 第 14 页推荐）；被替换行先整行读进 128 位寄存器再写回，refill 先用等宽 MissFillBuffer 收齐再一次性写入；
  - **硬件初始化**（PPT 第 15 页推荐）：复位后由初始化序列遍历 512 个 {set, way} 条目，复用 refill 的 tag/V+Dirty 写口清 0，完成才放行访存——**按复位 = 冷启动**；
  - CPU 侧 1 拍 `valid/addr_ok` 握手 + 单拍 `data_ok`；访存侧 4 拍读填充 + 单笔 128 位写回。
  - 为什么不是 4 路：PPT 的 2 路 × 128 组只是"RAM 组织方案"的示例，没写死路数；但 exp20 平台每组写 4 个 tag，**只有路数 < 4 才会真正触发替换与写回**（4 路下 `replace_wrong` 成了死代码）。组数取 256 是为对齐平台的 8 位 index。
- **仿真（Vivado xsim）**：`prj7/logs/exp20_xsim_2way_20261208.log`：**256/256 index PASS**，`$finish` 349495 ns（含初始化与替换/写回）；复位重跑 `exp20_xsim_2way_reset_replay_20261208.log`：RUN1 348.1 µs 到 ff → 拉低复位 → RUN2 698.2 µs 再次到 ff **PASS**。
  - 旧版（4 路）踩的坑：`valid/dirty` 只在 `initial` 清零，复位不初始化 → 第二次跑命中旧行、逐出脏行时写回地址的 tag 不在当前 index 的 4 个 tag 里，平台 `data_right` 永不成立 → `do_wr` 卡死（板卡现象：按复位后卡在 00）。第一次修复把清零写成独立 `always` 块，Vivado 判为多驱动、**把 valid/dirty 整个优化掉**（网表里 `valid_mem/dirty_mem` 0 个节点）；最终改为"初始化序列写同一写口"，才既综合正确又有复位语义。
- **综合/实现**：仍需在 ASCII 路径 `C:\course_files\_tmp\exp20_build\` 建工程（含中文路径时 IP 综合崩 `TclStackFree`）：布线后 **WNS +6.757 / TNS 0.000 / WHS +0.069 ns**；资源 LUT 4199（3.14%）、LUTRAM 2784、FF 1163、BRAM 0；bit `cache_top.bit`（9 730 758 B，SHA256 `9D1DEB33…`），已拷回 `_vivado\exp20\run_vivado\`。
- **上板（12-08 13:47:57）**：JTAG `xc7a200t_0`，烧 `cache_top.bit` → `=== PROGRAM DONE ===` + `End of startup status: HIGH`；板卡现象：数码管 00→ff 约 16 s，**按复位后重新从 00 数**（初始化序列约 10 µs）。
  - 坑：Vivado Tcl 读 UTF-8 脚本里的中文路径会乱码（`File ... not found`），烧写先把 bit 拷到 ASCII 路径。
- **提交口径（patch）**：prj7 课件（17 页）与课程介绍 PPT **都没提 patch 要求**；只有 `ref/课程讲义/A03_提交patch指导/代码patch生成方法说明.pdf`（1 页）讲**怎么生成**——meld（Comparison → Format as Patch，一次一个文件）或 git（`git format-patch HEAD^` / `git diff > filename.patch`），配 `git tutorial.mkv`、`meld tutorial.mkv` 与 Meld 安装包。exp20 是新建文件、没有"上一版"可 diff，按模块实验口径**不交 patch**；patch 链从 exp21（CPU 集成 Cache，基线 exp19）起才有意义。
- **作业提交口径（2026-12-08 题目原文）**：压缩包名 `prj7_exp20_箱子号.zip`，顶层目录 `prj7_exp20_箱子号/`，内含 `myCPU/`（RTL 源码）与 `soc_lite_top.bit`。题目里的"myCPU"是沿用了 CPU 实验的模板，但 exp20 的官方环境确实把 `cache.v` 放在 `myCPU/` 下（课程包 `create_project.tcl` 引用的就是 `../../../myCPU/cache.v`），所以按模板放即可；bit 也按模板名 `soc_lite_top.bit` 提交。成品：`patch/prj7_exp20_3.zip`（149 704 B，`prj7_exp20_3/{myCPU/cache.v, soc_lite_top.bit}`，两文件与工作区/工程树同哈希；14:35 重构后已重打，含新 bit）。
- **12-08 14:35 代码可读性整理（纯重构，逐拍等价）**：`cache.v` 重排为"0 规模参数 / 1 存储体 / 2 请求锁存 / 3 查表与替换函数 / 4 数据通路 / 5 对外握手 / 6 主状态机"，命名统一（`line_lo`/`line_hi`、`way_sel`、`beat`、`fill_buf`、`victim_buf`、`set_base`、`init_ptr`），去掉魔法数（`WAYW`、`INIT_LAST`），文件头补了地址划分 / 行格式 / 状态表 / 时序说明（361 行，其中注释 75 行）。等价性：xsim 仍 **349495 ns PASS**、复位重跑仍 **698225 ns PASS**；重出 bit **WNS +6.004 / WHS +0.034**（LUT 4206、LUTRAM 2784、FF 1163），`cache_top.bit` SHA256 `45B120A3…`，已同步为 `soc_lite_top.bit`。14:40 已补烧到板（`PROGRAM DONE` + startup HIGH），板上即为该 bit；提交包 14:41 重打（149 704 B，SHA256 `D66A77D8…`）。
- **设计讲解文档（2026-12-08 建）**：`prj7/exp20/CACHE讲解.md` —— 按"硬件布局（横 way、竖组）→ tag/组号/偏移 → 写回策略 → 算法 → 数据结构 → 代码 → 问答/坑/自测"组织，验收答辩和 exp21/22 都能用；随时维护。
- **现场演示（vivado 仿真 + 上板）**：工程在 ASCII 路径 `C:\course_files\_tmp\exp20_build\run_vivado\project\loongson.xpr`（中文路径会崩 IP 综合）；打开后 Run Simulation（behavioral）自动只跑 1000 ns，在 Tcl 控制台 `restart` 再 `run -all`，看到 `----PASS!!!` 即完成；上板烧 `_vivado\exp20\run_vivado\soc_lite_top.bit`（= `cache_top.bit`）。
## 二十九、2026-12-08 晚：exp21 指令 Cache 接入（n1~n72 PASS）

- **工作区**：`C:\course_files\2026_autumn\_vivado_exp21\`（ASCII 路径，按用户同意建在 26autumn 下、课程目录外，规避 Vivado 中文路径问题）：`{func, gettrace, myCPU, soc_verify}`；工程在 `soc_verify\soc_axi\run_vivado`。
- **基线**：exp21 包的 `myCPU/` 是空的，直接拿 `prj6/exp19` 的 TLB 版 CPU（alu/regfile/tools/tlb/mycpu_top）放进 exp21 SoC → **n1~n72 PASS @ 8,208,015 ns**。
- **设计**：新增 `prj7/exp21/myCPU/icache.v`（2 way × 256 组 × 16 B，PIPT，只读：无 D、无写回；miss 时顺序 4 次单字读填行；512 拍硬件初始化清 V）；在 `mycpu_top.v` 里插在取指引擎与 `inst_sram_*`（AXI 适配器）之间，CPU 侧沿用原 SRAM 握手。
  - 坑：实例最初放在 `fetch_paddr` 声明之前 → Verilog 隐式 1-bit 网线，32 位地址被截断，CPU 卡在 PC=0；把实例移到 `fetch_paddr/fetch_fault` 定义之后才正常。
- **结果**：n1~n72 全 PASS，`$finish` **12,757,965 ns**；统计 131,773 次取指，命中 101,986（77.4%）、缺失 29,787，日志 `prj7/logs/exp21_xsim_icache_20261208.log`。
- **遗留问题（性能）**：带 cache 反而比基线慢（12.76 ms vs 8.21 ms）——refill 用 4 次独立的单拍 AXI 读（每次约 8 拍握手），而基线本身一次取指只要 1 次读，miss 惩罚约 4 倍于收益。下一步三选一：
  1. **分段填充**（每行 4 个 word 各自 valid，miss 只读当前 word）——改动小，预计能跑到基线以下；
  2. **AXI burst refill**（适配器支持 len=3 的一行读）——一次 AR 收 4 拍，miss 惩罚降到约 12 拍；
  3. 加长行（32 B）方向相反，不合适。
- 提交：`prj7/exp21/myCPU/{icache.v, mycpu_top.v}`；exp21 包其余内容（func/gettrace/soc_verify）按惯例不入库。
- **2026-12-08 晚的优化实验（半小时窗口）**：为把 exp21 的 I-cache 做快，试了三版并实测（同一 testbench，n1~n72 均 PASS）：
  | 版本 | 命中率 | `$finish` |
  |---|---|---|
  | 基线（无 cache） | — | 8,208,015 ns |
  | 整行填充（4 次单拍读） | 77.4% | 12,757,965 ns |
  | 分段填充（每 word 独立 valid，无预取） | ≈0%（顺序取指每个 word 都是新 word） | 12,462,015 ns |
  | 分段填充 + 接收拍即查（命中 1 拍） | ≈0% | 11,313,095 ns |
  - **第四版（burst refill，已落地）**：改 AXI 适配器读通道支持 `arlen=3` 的整行突发（IF 读一次 AR 收 4 拍），icache 改成"接收拍即查（命中 1 拍）+ 突发整行填充"：**7,150,045 ns**，n1~n72 全 PASS，比基线快 **12.9%**，日志 `prj7/logs/exp21_xsim_burst_20261208.log`。
  | 版本 | `$finish` | 相对基线 |
  |---|---|---|
  | 基线（无 cache） | 8,208,015 ns | 1.00× |
  | 整行填充（4 次单拍读） | 12,757,965 ns | 1.55× |
  | 分段填充（无预取） | 12,462,015 ns | 1.52× |
  | 分段 + 1 拍命中 | 11,313,095 ns | 1.38× |
  | **突发 refill + 1 拍命中（16 B 行）** | 7,150,045 ns | 0.87× |
  | **32 B 行（ARLEN=7）** | 6,429,735 ns | 0.78× |
  | **64 B 行（ARLEN=15）** | **6,071,675 ns** | **0.74×** |
  | 128 B 行（ARLEN=31） | 挂死（PC=0） | — |
  - **结论**：瓶颈确实是"单拍读"——突发把 miss 的多次 AR/握手压成 1 次，行越长 miss 率越低（1/4 → 1/8 → 1/16），所以 16 B→32 B→64 B 一路变快；**128 B 行会挂死**（AXI 交叉开关/行为 RAM 对 ARLEN=31 的突发支持有限，PC=0），64 B 是这块平台上能跑的甜点。
  - 当前仓库保留 **64 B 行 + 突发 refill 版**（`icache.v` + `mycpu_top.v` 的适配器改动）；日志 `exp21_xsim_16B/32B/64B` 都在 `prj7/logs/`。
- **2026-12-08 21:10 综合/实现（64 B 行版）**：bit 已出（`_vivado_exp21/.../impl_1/soc_lite_top.bit`，9 730 761 B），但**时序不收敛**：WNS **−7.3 ns**（TNS −17 294）。查关键路径：`u_alu/prod_u__1/CLK`（ALU 乘法器 DSP）→ `npc_reg CE`，35 级逻辑，**这条路径属于 exp19 CPU 自身**（分支/重定向用 ALU 结果），不是 icache 引入的；加不加 cache 都存在。结论：
  - 仿真功能/性能对比有效（64 B 行 6.07 ms，基线 0.74×）；
  - **上板前必须先解决 CPU 这条 ALU→npc 路径**（或降频），否则 50 MHz 下时序违例；
  - 另做了"命中判定打一拍"的版本（仿真 7.20 ms），对该路径无改善（−7.3 ns 不变），已回退到快的 6.07 ms 版本。
- **2026-12-08 21:45 时序修复尝试（分支转发停顿）**：给 `mycpu_top.v` 加 `id_br_ex_hazard`——分支/`jirl` 的操作数若来自 EX 的 ALU 输出，就停 ID 一拍改用 MEM/WB 转发，同时用 `~id_br_ex_hazard` 屏蔽该拍的 `br_taken`。效果：
  - 仿真仍 **n1~n72 PASS，6,069,225 ns**（与 6.07 ms 基本一致，停顿代价可忽略）；
  - 综合 WNS 从 **−7.3 → −6.33 ns**，有改善但仍不收敛；
  - 新关键路径：`u_alu/prod_u__1/CLK → u_icache/line_base_reg/CE`，本质仍是 `ALU 结果 → 例外/重定向判断（ID 级）→ 取指请求/状态`，属于 exp19 CPU 的结构问题（异常检查、`id_redirect` 都在 ID 用 ALU 结果组合判断）。
  - 结论：**50 MHz 下要真正收敛，需要把重定向/例外检查从 ID 挪到 EX（或加一级流水）**，这是 CPU 结构改动，不是 cache 能解决的；临时方案是降频（约 33 MHz 可过）。
- **2026-12-08 21:55 时序修复尝试二（load/store 转发停顿）**：类比分支，给 load/store 的地址/写数据也加 `id_mem_ex_hazard`（操作数来自 EX ALU 时停一拍）。结果：仿真仍 PASS 6.069 ms，但 **WNS 反而 −7.31 ns**，关键路径换成了 `ALU → TLB entries CE`——说明 ALU→ID 的组合路径不止一条（例外、TLB 查找、重定向都在 ID 用 ALU 结果）。已回退该改动，只保留分支停顿版（WNS −6.33 ns）。
  - **总结**：exp19 CPU 把地址生成/例外/TLB 查找/重定向全放在 ID 组合完成，靠加 stall 修不干净；要收敛必须把这些挪到 EX（或加流水级），属于 CPU 结构重构，不是 cache 或局部补丁能解决的。临时可行方案：降频（约 33 MHz）或接受 50 MHz 时序违例。
- **2026-12-15 16:30 降频到 33.33 MHz 收时序 + 上板**：只改 `soc_verify/soc_axi/rtl/xilinx_ip/clk_pll/clk_pll.xci` 的 `CLKOUT1_REQUESTED_OUT_FREQ`（50 → 33.333），RTL 一行没动。重建结果：**WNS +0.676 / TNS 0.000 / WHS +0.039 ns**（时序收敛）、bit `impl_1/soc_lite_top.bit`（9 730 761 B，SHA256 `3FCBE2FC…`）；**16:32:52 已烧板**（`DEVICE=xc7a200t_0`，`PROGRAM DONE`，startup HIGH）。板子现在跑的是 n1~n72 的 SoC 测试镜像（`func/obj/inst_ram.coe` 编进 axi_ram）。板钟 33.33 MHz，整机时间约为 50 MHz 设计的 1.5 倍。
- **2026-12-15 16:42 上板结果**：数码管停在 **48**（= 0x48 = 十进制 72）。按 `start.S`，num_data = `(测试号<<24)|得分`，72 正是 exp21 的 `TEST_NUM`（TEST1*20+TEST2*16+TEST3*10+TEST4*1+TEST5*11+TEST6*12+TEST7*2 = 72），说明 72 个测试全部跑完；若全过，数码管应为 **0x48000048**（高字节测试号 72、低字节得分 72），且 `test_end` 判定 `s0==TEST_NUM` 成功时 `led_rg0/led_rg1` 写 1（绿），失败写 2（红）。旧仿真日志可对照：tb 在 confreg_num[31:24] 从 1 递增到 72 时逐项打印 `Number 8'dNN PASS`。
- **2026-12-15 17:00 exp21 提交包**：`patch/prj7_exp21_3.zip`（798 769 B，SHA256 `1D52CF49…`；同副本在桌面），顶层 `prj7_exp21_3/`：
  - `myCPU/`：alu.v、icache.v（7 636 B）、mycpu_top.v、regfile.v、tlb.v、tools.v；
  - `patch/mycpu_exp21_vs_exp19.patch`（15 529 B，`diff --git a/myCPU/...`；已验证：对 exp19 的 myCPU 干净 apply 后，icache.v / mycpu_top.v 与工作区逐字节一致）；
  - `soc_lite_top.bit`（9 730 761 B，SHA256 `3FCBE2FC…`，即 33.33 MHz 收敛版，16:32 上板的那块）。
  - 提交前用最终源码重跑了一次完整仿真：n1~n72 全 PASS，`$finish` 6,069,225 ns（日志 `prj7/logs/exp21_xsim_final_20261215.log`）；icache.v 该日仅改了注释（32 B→64 B、8 拍→16 拍、256→128 拍）与 LF 行尾，逻辑未动；bit 是注释修改前由同一逻辑综合的。
- **2026-12-15 17:00 改 VIPT（老师要求）**：`icache.v` 端口由 `cpu_addr` 拆成 `cpu_vaddr`（来自取指 `npc`）/`cpu_paddr`（TLB 翻译后的 `fetch_paddr`）：
  - **index/offset 用虚拟地址**（`req_vaddr[11:6]` / `[5:2]`），**tag 和整行突发读的地址用物理地址**（`req_paddr[31:12]` / `line_base = {cpu_paddr[31:6],6'b0}`）；
  - index 位 [11:6] 全部在 4 KB 页内，与物理地址的 [11:6] 天然相同，所以不会出现同义项（synonym）问题；
  - 命中判定仍是接收拍比较（虚拟 index 选 set、物理 tag 比较）；替换/初始化/突发不变。
  - 仿真：n1~n72 全 PASS，`$finish` 6,069,225 ns（与 PIPT 版一致）。
  - 33.33 MHz 重建：**WNS +0.333 / WHS +0.038 ns**；17:00:04 已烧板（`PROGRAM DONE`，startup HIGH）。
  - 提交包已按 VIPT 重打：`patch/prj7_exp21_3.zip`（791 051 B，SHA256 `7AD1E26A…`；桌面同步）；`mycpu_exp21_vs_exp19.patch` 384 行（apply 验证一致）；`soc_lite_top.bit` SHA256 `498192D2…`。
- **2026-12-15 18:40 提交包定稿**：仅修 mycpu_top.v 两处注释（rd_len 说明 4-beat→64B/ARLEN=15；R 等待注释改为单拍/突发），逻辑未动；patch 重生成（387 行），zip 重打（791115 B，SHA256 `192E48A180941C92…`），bit 不变。
- **2026-12-15 18:35 再次烧板**：VIPT bit（SHA256 `498192D2…`）已重新 PROGRAM DONE（第一次因 GUI 占用 jsn1 锁失败，清掉旧 hw_server 后成功）。
## 三十、2026-12-22：exp22 数据 Cache（D-Cache，n1~n72 PASS）

- **工作区**：`C:\course_files\2026_autumn\_vivado_exp22\`（ASCII 路径；按 exp22 发布包解包，myCPU 以 exp21 为基线）。
- **新增 `myCPU/dcache.v`**（2 way × 256 组 × 16 B = 8 KB，tag 20 / index 8 / offset 4）：
  - VIPT：index/word 用 EX 带来的虚拟地址 `ex_vaddr`，tag / 缺失读内存用物理地址 `ex_paddr`；
  - 写回（write-back）+ 写分配（write-allocate），每路一个 dirty 位；每 set 一个 LRU 位，优先空路、否则 LRU 替换；
  - 缺失：脏 victim 先写回 4 个单字，再读回 4 个单字（4 拍），装行后返回；store miss 在装行时按 `wstrb` 合并；
  - cacheable 判定：`paging && MAT==01`（DMW 用 `csr_dmw[5:4]`，TLB 用 `s1_mat`）；DA 模式 / MAT!=01 走 bypass；
  - **不可缓存访问的一致性**：bypass 前先查 cache，命中则（脏行先写回）作废该行，再走总线——否则会读到旧缓存值（n71 就靠这个修好）；
  - 复位后 512 拍清 tag/V/D，清完才收请求。
- **`mycpu_top.v` 改动**：ID 里算 `data_cacheable` 并随指令锁进 EX（`ex_vaddr` / `ex_cacheable`）；在 EX 数据口与 AXI 数据通道之间插 `dcache`；适配器数据侧改用 `dmem_*`（数据请求由 dcache 发起，读仍是单拍）；指令 I-Cache 不动。
- **仿真**：n1~n72 全 PASS，`$finish` **6,250,405 ns**，日志 `prj7/logs/exp22_xsim_20261222.log`。
  - 坑：第一版在 n71 停在 handler 的 `GET_EXIMM`（PC 0x1c008004）：前面用 MAT=01 的映射缓存了 DATABASE 的旧值，后面用 DA 模式/不可缓存写改了内存，handler 再从缓存命中读到旧值；加“不可缓存访问命中缓存时先写回并作废”后通过。
- 提交：`prj7/exp22/myCPU/`（含 dcache.v）；patch `prj7/exp22/mycpu_exp22_vs_exp21.patch`（573 行；已验证对 exp21 myCPU apply 后逐字节一致）。板子暂时不在，只做了仿真，未综合/烧板。
## 三十一、2026-12-22：exp23 Cache 维护指令 CACOP（n1~n79 PASS）

- **工作区**：`C:\course_files\2026_autumn\_vivado_exp23\`（exp23 发布包，myCPU 以 exp22 为基线）。
- **实现 CACOP**（编码 `0000011000 code[4:0] rj[4:0] si12`）：code[2:0]=0 选 I-Cache、=1 选 D-Cache；code[4:3]=0 Store Tag、1 按 index 作废+写回、2 按命中作废+写回。
  - 解码：`inst_cacop = (if_inst[31:22] == 10'h018)`；加到 `inst_any`、从 `gr_we` 排除（不写 GPR），`id_uses_rj` 默认包含。
  - 执行：当作 ID 级串行指令（`mmu_refetch` 包含 it，排空 EX/MEM/WB 后执行、完成后 refetch `if_pc+4`）；op2 走 ID 的虚→实翻译路径，TLB refill/invalid 异常同普通 load（`excp_data_tlb` 增加 `cacop_tlb_op` 条件）。
  - cache 维护端口：`icache`/`dcache` 各加 `cacop_valid/op/vaddr/paddr/done`；op0/op1 按地址 index 直接操作，op2 用物理 tag 命中操作。I-Cache 64 B 行实现中 op0/op1 按 index[11:6] 同时作废两路（测试的 WAY=2 两次循环均能命中同一行）；D-Cache 16 B 行按 spec 取 `way=VA[0]`、`index=VA[11:4]`。
  - D-Cache 维护：op0 clear V/D；op1/op2 若脏则先 4 个字写回再作废；I-Cache 只有作废（无写回）。
- **仿真**：n1~n79 全 PASS，`$finish` **6,314,045 ns**，日志 `prj7/logs/exp23_xsim_20261222.log`（n73~n79 的 icacop/dcacop op0/op1/op2 与 cache_writeback 全过）。
- 提交：`prj7/exp23/myCPU/`；patch `prj7/exp23/mycpu_exp23_vs_exp22.patch`（344 行；已验证对 exp22 myCPU apply 后逐字节一致）。未综合/烧板（板子不在）。
- **2026-12-22 18:34 exp22 出 bit + 提交包**（PLL 改成 33.333 MHz，只改 `clk_pll.xci`）：
  - 综合/实现：**WNS +0.484 ns / WHS +0.044 ns**（TNS/THS 0），`write_bitstream Complete`；bit `prj7/exp22/soc_lite_top.bit`（9 730 761 B，SHA256 `1BA93E80…`）。日志 `prj7/logs/exp22_vivado_20261222.log`。
  - patch：`prj7/exp22/mycpu_exp22_vs_exp21.patch`（573 行，`myCPU/dcache.v` 新增 + `myCPU/mycpu_top.v` 改动；SHA256 `A38261A6…`）。
  - 提交包：`patch/prj7_exp22_3.zip`（930 262 B，SHA256 `7145F21D…`；桌面同步），顶层 `prj7_exp22_3/{myCPU/*, patch/mycpu_exp22_vs_exp21.patch, soc_lite_top.bit}`；未上板。

## 三十二、2026-12-23 结课整理（全部验收结束）

- **仓库状态**：exp22 / exp23 代码、patch、日志已推送到 `origin/main`（`c8d3916`、`6cf907a`、`01ccff5`；exp22 bit 在 `6cf907a`，exp23 未综合）；远端与本地一致。
- **删除外部 ASCII 工作区**：`C:\course_files\2026_autumn\_vivado_exp21/22/23`。其中可复用的构建/仿真脚本（`build_all.tcl` / `set_33m.tcl` / `sim_base.tcl` / `create_project.tcl`）已抽存到 `资料库\vivado_scripts_exp21_23_20261223\`；myCPU、patch、bit、日志均已在 `prj7/`。
- **可再生产物清理**
  - 本目录 `_vivado`：删除 vcd / wdb / bit / dcp / rpx / 日志 / `project`、`xsim.dir`、`*.runs`、IP 生成文件等，共 4 736 文件约 **5.05 GB**（剩 2 464 文件约 0.3 GB 的 myCPU / 课程包源码 / 脚本 / xci）；`project` 工程可由各 `run_vivado\create_project.tcl` 重建。
  - `资料库`：删除 vcd / wdb / dcp / vvp / pb / jou，共 67 文件约 **3.53 GB**；归档源码与超前实验保留。
  - TEMP 下本次课程的 32 个临时目录（`exp20_*`~`exp23_*`、`prj7_inspect`，约 42 MB），以及散落文件 `C:\course_files\set33.jou`、`C:\course_files\.Xil`，已删；TEMP 的 `loongarch_vol1_r1p10.pdf` 移入 `ref\参考资料\`（改名 `龙芯架构参考手册卷一_r1p10.pdf`）。
  - 桌面 3 个提交包（`prj7_exp20/21/22_3.zip`）及 Downloads 的 26 个发布包/讲义副本，已逐个 SHA-256 确认与课程目录副本一致后删除。
- **仓库整理**：与课程无关的 `solutions/`（2 个 C 文件）移到 `C:\course_files\_explore\solutions_20261015\`；删除 `prj6/exp19/tests/tlb_work/`（Vivado 生成目录，16 文件，验证结果与日志另有留存）；`.gitignore` 增加 Vivado 生成目录通配。
- 说明：本文中 `_vivado\...` 下的 bit / project / 日志路径均为结课清理前的历史位置，产物已删；可用各 exp 的 myCPU + `ref\课程发布包` 重建。`资料库\` 按 2026_autumn 工作区约定仍是本课程归档区（见其 README）。

## 三十三、2026-12-24 收尾整理（可视化线 / 课外学习移出，raingpro 并集）

- **可视化线移出**：`viz/datapath-preview/` → `C:\course_files\_explore\verilog-viz\datapath-preview\`（其 README 里 build.py 相对路径同步改为 `../tools/build.py`）；`viz/verilog-viz/` 与 `_explore\verilog-viz\` 逐文件一致（仅换行差异），去重后删（`.gitignore` 补入 _explore 副本）；`viz/README.md` → `_explore\verilog-viz\README_viz_line.md`。本仓库不再含 `viz/`。
- **课外学习移入 _explore**：`2026_autumn\课外学习\` → `C:\course_files\_explore\课外学习\`；Codex QQ bridge 停止 → 移动 → 按新路径重注册 `CodexQQBridge` 计划任务 → 重启；其 README 的绝对路径已同步；`2026_autumn\AGENTS.md` 与操作系统/计网 README 的引用已改。
- **与 raingpro 旧工作区按内容取并集**：raingpro `C:\course_files\2026_autumn\研讨-计算机体系结构\` 是 2026-10-13 旧快照（5604 文件，986,603,997 B）。SHA-256 与 本目录 + `资料库` + `_explore` 对比：5477 个文件已有、60 个内容本机没有；不再按来源机器单列目录，而是按内容并入——
  - `ref\`（上板工具、同学参考）→ 本目录 `ref\`；旧版 `build.py`（带 `find_yosys()` 的新版）→ `_explore\verilog-viz\tools\build.py`；旧可视化产物 `viz-exp` → `_explore\verilog-viz\datapath-preview\legacy_20261013\`；
  - 旧文档 → `资料库` / `reports\README_20261013历史版.md` 等历史版本名；`提交物` 里的 `prj5_exp14_3_核验` / `prj5_exp15_3_核验` → `patch\`；
  - 代码冲突以最终 patch 链为准：`prj1/exp6/ref_sc → exp7 → exp8 → exp9` 用最终 patch 重建后与本目录 RTL 逐字节一致（`exp7/exp8/exp9` 均匹配）；旧 exp7 提交版（自带前递的 superset）及其 patch、旧 backup zip、旧 bit、exp8 只差一行注释的旧副本均视为失效版本不再保留；
  - 未取 3 个 `dump.vcd` 与 64 个 Vivado/iverilog 生成文件；raingpro 上的原工作区已删除。
- **压缩存档**：本目录整棵打包为 `C:\course_files\2026_autumn\研讨-计算机体系结构.zip`（含 `.git` 与全部本地文件；原目录保留）。

## 三十四、2026-12-24 再并集：raingpro 的 loongson 超前包

- raingpro `C:\course_files\2026_autumn\资料库-loongson超前实验包\`：3780 文件 / 3,660,534,915 B。与 本目录 + `资料库` + `_explore` 做 SHA-256 比对后，只有 67 个文件内容本机没有；其中 62 个是可再生的 vcd / wdb / dcp / vvp / pb / jou 及 build 中间产物，不取。
- 5 个文档并入 `资料库\`：`20261013_整理记录.txt`、`研讨-计算机体系结构_README_20261013历史版.md`、`README_20261013历史版.md`、`官方实验包\README_20261013历史版.md`、`tmpfig\_archive_20260902\manifest_20261013版.txt`。
- 代码无冲突（本地 RTL 与最终 patch 链一致）；raingpro 上该归档目录已删除。

## 三十五、2026-12-30 终版整理、远端核查与本地总归档

- **性能评测与结课探索（`perf/`、`exp24`、`exp25`）**：`ae9508b` 补入 CoreMark / Dhrystone 2.1 与 AXI SoC 验证工程（`perf/`）；`b522cbc` 补入 D-Cache 命中路径优化对比（`prj7/exp24/`）；`a8ed85c` 补入 `prj7/exp25/`（切断 EX→ID 前递长路径与双路同步 D-Cache 50 MHz 实现）。
- **报告定稿与统一命名**：全 6 份书面报告按工作区文件夹统一命名为 `prj2`～`prj7`（`prj2` 5 页、`prj3` 3 页、`prj4` 3 页、`prj5` 4 页、`prj6` 3 页、`prj7` 5 页；`prj3`～`prj7` 署名林岳 / 王煜皓 / 高山巴图），重写去除了模板化表述与无效术语并逐页复核 PDF；最终提交包打包为 `patch/exp9补丁与全部实验报告_3_林岳_2024K8009929018.zip`（含 `mycpu_exp9_forward_vs_exp8.patch` 与 6 份展开 PDF，已验证对 `prj2/exp8/myCPU` `git apply` 与 `prj2/exp9/myCPU` 逐字节一致），同步复制一份到桌面便于提交。
- **远端 SSH 核查与冗余清理**：检查 `asus`（`LAPTOP-AHJME2IO`，0 个课程相关文件）与 `raingpro`（仅剩与本地 `_explore\loongson\cdp_ede_local` ref 完全一致的 `C:\course_files\self_study\loongson\` 及 `Temp\exp14_patch` 临时残余）；清理 `raingpro` 上述冗余及本机 `%TEMP%` 临时残余。
- **本地总归档**：将本目录更新提交并推送至 `origin/main` 后，与 `..\资料库\` 一并完整打包为本地唯一归档 `C:\course_files\2026_autumn\研讨-计算机体系结构.zip`（仅留本地，不上传远端），并清理旧 12-24 归档与原展开目录。


