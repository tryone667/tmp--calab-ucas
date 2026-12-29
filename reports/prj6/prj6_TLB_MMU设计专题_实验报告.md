# TLB MMU 设计专题实验报告

**作者**：林岳（2024K8009929018）、王煜皓（2024K8009916007）、高山巴图（2024K8009929016）

**专题范围**：实践任务 17、18、19（TLB 查找模块、TLB 指令与 MMU CSR、虚实地址转换与页例外）

## 一、任务与判据

本专题包含 TLB 查找维护模块（任务 17）、TLB 指令与 MMU 控制状态寄存器（任务 18），以及直通 / 直接映射窗口 / TLB 三模式虚实地址翻译与存储页例外（任务 19），功能测试由 n1~n58 扩至 n1~n72。

设计基于通过验收的任务 16 AXI 核集成 MMU 并交付 `exp19`：相对 `exp16` 的补丁 `exp16_to_exp19.patch`（588 行，需 `--ignore-whitespace`）新增双端口 `tlb.v`（150 行）并改 `mycpu_top.v`（+212/−44 行），其余模块与任务 16 一致。因发布包无任务 17 独立平台，除跑通 `soc_axi` n1~n72（`----PASS!!!`）外，另建含 111 项检查的 `tlb_tb.v` 做模块验证；本版未单独跑综合与上板，硬件时序放到下一专题统一完成。

## 二、设计思路

处理器主体沿用任务 16 的独立 `divider`、取指分块与单拍 AXI4 桥，在 `preIF`、ID 和 EX 间接入双端口全相联 TLB、8 个 MMU CSR 以及串行重取控制，总体结构如图 1 所示。

![图 1 exp17~19 双端口全相联 TLB、虚实地址转换与 ID 级精确异常/重取序列化架构](figures/fig1_mmu_tlb_datapath.svg)

### 2.1 双端口全相联 TLB 模块（任务 17）

`tlb.v` 按参数 `TLBNUM = 16` 实现 16 项全相联双页存储，每项包含 `{E, VPPN[18:0], PS(12|22), ASID[9:0], G}` 与奇/偶双页 `{PPN, PLV, MAT, D, V}`：

- 双端口组合查找：`s0` 供取指 `npc` 查表，`s1` 在访存、`tlbsrch` 与 `invtlb` 间共用。并行判 `tlb_e[g] && (tlb_g[g] || s*_asid == tlb_asid[g])`；`ps == 6'd22`（4 MB 大页）时跳过低 10 位 VPPN，依 `vppn[9]` 挑奇偶页（4 KB 页依 `va_bit12`）。**`s0_found / s1_found` 只看有效位 `E`，不能用页有效位 `V` 屏蔽命中**，否则 `V=0` 的表项会误判为没命中（TLBR），而非页无效例外（`PIF/PIL/PIS`）。
- 读写与子匹配无效化：读端口按 `r_index` 组合输出（`tlbrd`），写端口在时钟沿按 `w_index` 写入（`tlbwr / tlbfill`，`PS` 归一为 22 或 12）。`INVTLB` 对每项先算 `va_match`、`asid_match` 与 `tlb_g[g]`，再按 `invtlb_op (0..6)` 组合 `inv_match` 并时钟沿清 `tlb_e`。模块不设复位端口，启动靠软件 `invtlb` 清表。

### 2.2 TLB 指令与 MMU CSR 扩展（任务 18）

译码加入 `tlbsrch`、`tlbrd`、`tlbwr`、`tlbfill`、`invtlb` 五条指令。原有 `csrrd/csrwr/csrxchg` 只判 `if_inst[31:26] == 6'h01`，会与 `0x0648xxxx` 系列 TLB 指令和 `ertn` 撞码，遂把 `csrrd/csrwr` 收紧到 `[31:24] == 8'h04`、`csrxchg` 限定到 `[25:24] == 2'b00`，并在 `inst_invtlb && rd > 5'd6` 时报 `INE`；TLB 指令均计入 `inst_any` 且清 `gr_we`。

查表口 `search1_vppn / search1_asid` 用多路器在 `TLBEHI/ASID`（`tlbsrch`）、`rkd/rj`（`invtlb`）与 `id_mem_addr`（访存）间切换；`tlbfill` 用 4 位计数器 `tlb_fill_index` 循环替换。另扩展 8 个 MMU CSR：`TLBIDX (0x10)`、`TLBEHI (0x11)`、`TLBELO0/1 (0x12/13)`、`ASID (0x18)`（只读 `ASIDBITS=10`，高 16 位恒含 `0x000a`）、`TLBRENTRY (0x88)`、`DMW0/1 (0x180/181)`，完成保留位屏蔽、`tlbsrch` 写回及 `tlbrd` 无效清零。

### 2.3 三模式地址转换与精确页例外（任务 19）

分页开关为 `paging = !csr_crmd[3] && csr_crmd[4]`（`DA=0 && PG=1`）：未开分页直出虚地址；命中激活的 `DMW0/1`（按 `CRMD.PLV` 使能与 `[31:29]`）则高 3 位换为 `PSEG`；其余走 TLB 按 4 MB 或 4 KB 拼接物理地址。取指直出 `fetch_paddr`，访存在 ID 级产出 `data_paddr` 并锁存入 `ex_paddr`。

取指异常在 `preIF` 拦截：`fetch_adef`（非对齐与用户态 `npc[31]==1`）及取指页例外（`!s0_found → TLBR 63`、`!s0_v → PIF 3`、`PLV > s0_plv → PPI 7`）汇为 `fetch_fault`，拉低 `inst_sram_req` 不发 AXI 读，改由 `if_fault_accept` 在总线静止后将错误码随 `npc` 写入取指队列带至 ID。

数据侧在 ID 并行判 `excp_ale`（9）、`excp_adem`（`Ecode=8/EsubCode=1`）与 `excp_data_tlb`（`!s1_found → TLBR 63`、`!s1_v → PIL 1 / PIS 2`、`PPI 7`、`PME 4`），均受 `!id_stall` 门控。仲裁顺序为 `INT > ADEF/IF_TLB > ALE > ADEM > DATA_TLB > SYS/BRK/INE`。触发 `excp_tlb` 写 `TLBEHI` 与 `BADV`；其中 `TLBR`（`Ecode=63`）须跳往 `csr_tlbrentry` 并切 `CRMD.{DA,PG}=2'b01`（直通物理模式），以免填表程序再访页触发死循环，执行 `ertn` 且 `ESTAT.Ecode==63` 时再还原为 `2'b10`。

ID 遇到 `inst_tlb` 或写映射相关 CSR（`CRMD / TLB* / ASID / DMW0~1`）时置 `mmu_refetch`，由 `id_serial_wait` 停住 ID 等 `EX/MEM/WB` 排空后再提交，并触发 `id_redirect`（配合 `rd_discard`）从 `if_pc + 4` 重取。

## 三、重点、难点与取舍

1. 取指异常在发起 AXI 前拦下：若对 `fetch_fault` 仍发总线读，不仅浪费周期，对未映射地址发读还可能卡死从设备。在 `preIF` 屏蔽 `inst_sram_req` 并借 `if_fault_accept` 走内部队列带到 ID 最稳妥，只要求提交在 `rd_idle && wr_st == 0`。
2. `mmu_refetch` 串行排空 vs 推测恢复：修改 `ASID`、页表或 `DMW` 后前端可能已按旧映射预取，遇到这类少见的特权操作直接等老指令排空再重取 `if_pc + 4`，逻辑简单也不会混用新旧映射。
3. ID 级组合路径加重：数据虚地址加法、`s1` 查表与页例外仲裁仍留在 ID 级同拍完成，功能一次全过但组合深度进一步增加，下一专题接 Cache 并跑 50 MHz 综合时会直接暴露。

## 四、验证与结果

因发布包不含任务 17 独立平台，自建 `tlb_tb.v` 在 Vivado xsim（2019.2）跑通 111 项功能检查（`$finish = 1561 ns`），覆盖空表、随机读写、4 KB 奇偶与 `V=0` 不遮蔽 `found`、ASID/G 匹配、4 MB 大页与 `invtlb op=0..7`。全系统验证运行 `exp19` 课程包 `func` 镜像与 `golden_trace.txt`（100 MHz 仿真时钟，开启 AXI 随机延迟屏蔽）：

| 验证对象 | 测试范围 | 测试点 n1 | 末点 PASS | `$finish` 时刻 | Trace 错码 |
|---|---|---|---|---|---|
| 独立模块（`tlb_tb.v`） | 111 项约束 | — | 111/111 PASS | 1561 ns | 0 |
| SoC 全系统（`exp19 soc_axi`） | n1~n72（TEST1~7） | 62595 ns | n72: 8205705 ns | 8208015 ns | 0 |

`exp19` 这一步仅完成上述模块及 SoC 级 xsim 功能仿真，未单独开展综合、出 bit 与上板，硬件时序分析统一放到下一专题并入 Cache 后执行。

## 五、调试记录

案例 1：`csrrd / csrwr / csrxchg` 与 `0x0648xxxx` 系列 TLB 指令撞码。原 CSR 解码只判 `if_inst[31:26] == 6'h01`，覆盖到了 TLB 维护与 `ertn` 编码空间，部分 TLB 指令被误判为 `csrxchg`。将 `csrrd/csrwr` 收紧到 `[31:24] == 8'h04`、`csrxchg` 限定到 `[25:24] == 2'b00` 后，n59~n72 顺利通过。

案例 2：`tlb.v` 里 `s*_found` 不可受页有效位 `V` 屏蔽。`E=0` 表示表项空，应走 TLB 重填（`TLBR=63` → `TLBRENTRY`）；`E=1 && V=0` 表示表项已装入但页面无效，应报 `PIF / PIL / PIS` 走 `EENTRY`。因此在 `match0/1` 只看 `tlb_e[g]` 与 `ASID/VPPN`，并在 `tlb_tb.v` 中单设 `V=0 && found=1` 断言防退化。

案例 3：取指 `ADEF / TLB` 异常不能先发 AXI 请求。若沿用“到 ID 再报异常”的惯性，`npc` 在 `preIF` 查出异常时仍会发出一笔非法物理地址读。用 `fetch_fault` 阻断 `inst_sram_req`、让 `if_fault_accept` 直接将错码入队带给 ID 后消除无效总线事务。

## 六、小结

1. 完成了 16 项双端口全相联 TLB、5 条维护指令、8 个 MMU CSR、三模式地址翻译与全部页例外，在 `soc_axi` 跑通 n1~n72 与 111 项独立模块测试。
2. 用 `if_fault_accept` 拦截非法取指事务，并以 `mmu_refetch + id_serial_wait` 串行切换映射并重取，虚存一致性控制稳妥。
3. 把虚实翻译和 TLB 查表留在 ID 级简化了流水控制，但拉长了 ID 组合关键路径，下一专题接入 Cache 后需重点处理其时序影响。
