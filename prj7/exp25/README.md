# exp25 · LoongArch CPU 的 50 MHz 实现

在 exp24 上修改了两个 RTL 文件，顶层接口仍为 mycpu_top。使用 xc7a200tfbg676-1，板上输入时钟 100 MHz，PLL 产生 CPU 50 MHz 和计时器 100 MHz。使用 perf 随包的 XDC、共享程序镜像和参考 trace。没有更改 DRC 严重性或添加时序例外。

## 复现

从仓库根目录用 PowerShell 执行下面的命令，输出路径选尚不存在的短英文目录。脚本需要 Git 和 Vivado 2019.2。已配置 Vivado 环境时可以省略 -Vivado。

    ./prj7/exp25/build.ps1 -OutputDir D:/calab/run25 -Vivado E:/VIVADO/Vivado/2019.2/bin/vivado.bat

脚本从 Git 提交 ae9508b 导出干净的 perf，用当前 exp25 的 myCPU 建立独立工程，避免使用已有工程中的旧 CPU、缓存 IP 或改过的 PLL。浅克隆若缺少该提交，可指定 -Revision HEAD，须确保该版本含 50 MHz 版 perf。实现策略为 Performance_Explore。检查通过后文件位于输出目录的 perf/soc_verify/soc_axi/run_vivado/exp25_50MHz.bit。脚本不连接或写入开发板。

只准备文件时追加 -PrepareOnly。要使用 GUI，在新的 Vivado 会话中用 Tcl Console 进入上面输出目录里的 perf/soc_verify/soc_axi/run_vivado，首次执行 source create_project.tcl。已有 project 时请打开 project/loongson.xpr，重复执行课程建工程脚本会清除原工程。选择 soc_lite_top 作为综合顶层、tb_top 作为仿真顶层。确认 Design Sources 只有一套 myCPU，Constraints 包含 soc_lite_top.xdc。

行为仿真选择 Run Behavioral Simulation 和 Run All。副本中 testbench/mycpu_tb.v 的 PERF_SIM_BENCH 设 0 跑 CoreMark，设 1 跑 Dhrystone，改动后重新启动仿真。检查日志中的 PERF TEST PASS、匹配写回条数、CRC 或校验和。仿真默认直通 100 MHz，绝对分仅对应短仿真。上板时拨码开关低 7 位全松开跑 CoreMark，仅拨下 switch[0] 跑 Dhrystone，切换后复位。等待 LED[1] 亮后拨下 switch[7] 查看每 MHz 分数，末两位为小数。

## RTL 改动

- **mycpu_top.v** 去掉 EX 组合结果回到 ID 的前递。检测到真实寄存器相关时等待 MEM，保留 MEM 和 WB 前递。访存地址先寄存再翻译，CACOP 的操作码和地址也寄存后发出一次。乘法指令语义和 ALU 保持原样。
- **mycpu_top.v** 下游可接收时，取指结果直接进入 IF/ID，阻塞时保存在原来的单项缓冲中。重定向时丢弃错误路径的指令，已经握手的 AXI 突发仍接收完毕。数据响应到达的当拍可以送进 MEM，保留反压时的暂存逻辑。
- **dcache.v** 保持 8 KiB、两路、256 组、16 B 行、写回和写分配。两路数据同步并行读，命中后选择数据，写命中在响应拍按字节使能更新。两路同时初始化，256 拍清除有效位和脏位。旁路、替换和 CACOP 共用写回逻辑，脏数据写回后才结束维护或发出旁路请求。

## 仿真记录

| 测试 | exp24 周期 | exp25 周期 | 周期降幅 | 每 MHz 得分变化 | 匹配写回 |
| --- | ---: | ---: | ---: | --- | ---: |
| CoreMark，1 次 | 1,025,308 | 737,202 | 28.10% | 0.98 → 1.36 CoreMark/MHz | 446,998 |
| Dhrystone 2.1，20 次 | 35,911 | 27,622 | 23.08% | 0.32 → 0.41 DMIPS/MHz | 6,831 |

周期取 rdcntv 的性能窗口，写回比对包含测试台开启 trace 的全部窗口。results 目录保存日志摘录。另用本机已有的两组课程功能镜像及各自配套的 trace 跑过 n1～n58 和 n1～n72，功能仿真关闭 RUN_PERF_TEST。两套功能镜像不随本目录发布。未运行课程 n73～n79。D-Cache 单测单独覆盖了 CACOP 操作 0、1、2、部分写、替换和旁路一致性。

在 Vivado 命令行环境里，从独立工作目录运行下面三条命令即可重跑单测。将路径改成自己的仓库位置。

    xvlog -sv D:/tmp--calab-ucas/prj7/exp25/myCPU/dcache.v D:/tmp--calab-ucas/prj7/exp25/tests/cache_tb.sv
    xelab cache_tb -s unit
    xsim unit -R
