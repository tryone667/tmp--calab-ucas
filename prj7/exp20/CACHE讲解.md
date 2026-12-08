# Cache（exp20）设计讲解

> 布局按约定：**从左往右是一个 way，一个 way 里有很多组**。
> 本设计 2 way × 256 组 × 16 B = 8 KB，写回 + 写分配，硬件初始化。
> 代码：[`myCPU/cache.v`](myCPU/cache.v)（行号以 2026-12-08 版为准）。

---

## 0. 一段话讲完

按地址读写；用 **index 找到组**，用 **tag 在这个组的 2 个 way 里认出是哪一块**：

- **认出来（命中）**：读就直接给数据；写就改这一块，并把 D 置 1；
- **认不出来（缺失）**：去内存把这一块取回来（refill）。组里 2 个 way 都占着，就踢掉一个；
- **被踢的那块如果 D=1（改过）**：先把它的改动写回内存，再让新块住进去；D=0 就直接丢。

就这四步。下面全是这四步的细节。

---

## 1. 硬件布局

一个**项（entry）**里就四样东西：

```
┌───┬────────┬──────────────────────────┬───┐
│ V │  tag   │ 数据块 16 B（128 bit）      │ D │
│ 1 │ 20 bit │ = 4 × 32 bit             │ 1 │
└───┴────────┴──────────────────────────┴───┘
```

cache = **256 个组，每组 2 个 way**（每个 way 放一个项）：

```
           组 0                组 1         ...        组 255
  ┌─────────────────┬─────────────────┬─────┬─────────────────┐
way0 │ 项               │ 项               │ ... │ 项               │
  ├─────────────────┼─────────────────┼─────┼─────────────────┤
way1 │ 项               │ 项               │ ... │ 项               │
  └─────────────────┴─────────────────┴─────┴─────────────────┘
```

- **组（set）**：256 个；地址的 index 直接选中其中一个组；
- **way（路）**：每个组里有 2 个项，编号 way0 / way1；
- **项**：某个组里、某个 way 的那一格。

### 查找（总共三步）

1. index 选中**一个组**；
2. 这个组里 **2 个 way 的项同时比 tag**（还要求 V=1）；
3. 相等的那一个 way → 命中；两个都不等 → miss，挑一个 way 替换（空项优先，否则伪随机）。

### tag 是"项"的属性，不是 way 的属性

| | way0 | way1 |
|---|---|---|
| 组 3 | tag = 0x10 | tag = 0x2F |
| 组 4 | tag = 0x7A | tag = 0x05 |

- **同一 way 在不同组里，tag 不一样**（way0 在组 3 是 0x10、在组 4 是 0x7A）；
- **同一个组里，两个 way 的 tag 也不一样**（0x10 ≠ 0x2F）；
- 只有"**同一个组内、某个 way 的 tag == 地址 tag**"才算命中；跨组、跨 way 的 tag 互不相干。

### 尺寸

| 项 | 值 |
|---|---|
| 地址 | 32 位 |
| tag | 20 位 |
| index | 8 位（256 组） |
| offset | 4 位（16 B 块） |
| 数据块 | 128 位 = 4 × 32 位 |
| 一个项 | 1 + 20 + 128 + 1 = 150 位 |
| 数据总量 | 2 × 256 × 16 B = **8 KB** |
| 标签总量 | 2 × 256 × 21 = 10 752 位 |
| 脏位总量 | 2 × 256 = 512 位 |

---
## 2. tag、index、offset：各从哪来、各干什么

```
 31              12 11         4 3      0
+-----------------+------------+--------+
|    tag (20b)    | index (8b)  | offset 4b |
+-----------------+------------+--------+
        │              │           │
        │              │           └─ 块内哪个字节：A[3:2] 选 32 位字，A[1:0] 选字节
        │              │              （不参与命中判断）
        │              └─ 选哪个组：256 组，正好 8 位
        └─ 身份：装块时写进项的 tag，查找时和项的 tag 比
```

**tag 位宽 = 32 − log2(组数) − log2(块字节数)**：

| 结构 | 组数 × way | index 位 | tag 位 |
|---|---|---|---|
| 直接映射 | 512 × 1 | 9 | 19 |
| **2 way × 256 组（我们）** | 256 × 2 | 8 | **20** |
| 全相联 | 1 × 512 | 0 | 28 |

- **为什么 tag 不是完整地址**：index 由"在哪个组"隐含，offset 由本次访问给出，只剩高位是身份；
- **为什么要 V**：空项的 tag 是上电垃圾，可能碰巧相等 → 假命中；
- **为什么 offset 不参与命中**：命中是"这一块在不在"，和块里第几字节无关。

---

## 3. 写：write-through 和 write-back

cache 里存的是内存的**复印件**。CPU 写数据，先改复印件。问题只有一个：**什么时候把改动同步回内存？**

### 两种做法

- **write-through（写直达）**：每次改复印件，都同时把数据写进内存。
- **write-back（写回，我们用）**：只改复印件，给它记一个"改过"的标记（D=1）；等这块被替换出去时，才把整块写回内存。

### 例子：连写同一块的 4 个 word

（一块 16 B，CPU 依次写 0x1000、0x1004、0x1008、0x100C 四个字）

| | 第 1 次写 | 第 2~4 次写 | 这块被替换时 | 内存共被写 |
|---|---|---|---|---|
| write-through | 写 cache + 写内存 | 每次都要写内存 | 不用再写（内存已是最新） | **4 次** |
| write-back | 写 cache，D=1 | 只写 cache | D=1，写回整块 16 B | **1 次** |

这块要是一直没被替换：write-back 内存写 **0 次**，write-through 已经写了 4 次。

### D 位：只是"改过没有"的标记

| 时刻 | D |
|---|---|
| 刚从内存取回来 | 0（和内存一样） |
| CPU 写过它 | 1（内存那份是旧的） |
| 被替换时 | D=1 → 先把整块写回内存；D=0 → 直接丢，内存那份本来就是对的 |

### 写命中、写缺失分别做什么

| | 写命中（块已在 cache） | 写缺失（块不在 cache） |
|---|---|---|
| write-through | 写 cache + 写内存 | 直接写内存（不取块） |
| write-back（我们） | 只写 cache，D=1 | 先从内存取回整块（refill），改掉要写的字节，D=1 |

### 为什么真实 CPU 用 write-back

数组、结构体常常连着写同一块里的好几个字：write-back 把 4 次写合并成 1 次 16 B 写回，省内存带宽；write-through 每次都要走一遍内存。

write-through 留给小单片机，或者"内存必须立刻是最新"的场合（比如 DMA 直接读内存）。

---

## 4. 算法（一次访问怎么走）

| 场景 | 动作 | 内存访问 |
|---|---|---|
| 读命中 | 比 tag，选中 way，按 offset 取字 | 无 |
| 读缺失 | 选 way → 脏则写回 → refill 4 拍 → 装入（V=1, D=0） | 可能 1 写 + 1 读 |
| 写命中 | 按 `wstrb` 合并字节，D=1 | **无** |
| 写缺失 | 选 way → 脏则写回 → refill → 合并 → 装入（V=1, D=1） | 可能 1 写 + 1 读 |
| 初始化 | 512 拍把每个项的 V/D 清 0 | 无 |

伪代码：

```
访问(addr, op, wdata, wstrb):
    (tag, index, offset) = 切分(addr)
    way = 查组(index, tag)                 # 这一组两个 way 并行比 tag
    if way != 无:                        # 命中
        if op == 写: 数据[way] = 合并(数据[way], offset, wstrb, wdata); D[way] = 1
        return 读(数据[way], offset)
    else:                                # 缺失
        v = 选 victim(index)                # 空项优先，否则伪随机
        if V[v] && D[v]: 写回(v)         # 128 位整块
        块 = 读内存(addr)                # 4 拍
        if op == 写: 块 = 合并(块, offset, wstrb, wdata); d = 1
        else: d = 0
        装入(index, v, tag, 块, d)
        return 读(块, offset)
```

时序：

| 动作 | 拍数 |
|---|---|
| 收请求 | 1 |
| 命中 | 再 2 拍（lookup 1 + 出数据 1） |
| 写回 | 2 拍握手 |
| refill | 1 + 4 拍 |
| 一次缺失 | 约 8–10 拍 |
| 初始化 | 512 拍（50 MHz 下 10.2 µs） |

---

## 5. 数据结构：每个字段为哪个算法服务

| 数据 | 位宽 | 作用 |
|---|---|---|
| `tagv_mem` | 21 位 × 512 | `{tag, V}`，一拍判命中 |
| `line_lo` / `line_hi` | 64 位 × 512 × 2 | 数据块（16 B 拆成两片 64 位） |
| `dirty_mem` | 1 位 × 512 | write-back 的"要不要写回" |
| `way_sel` | 1 位 | 记住命中/替换的 way |
| `beat` | 2 位 | refill 收到第几拍 |
| `fill_buf` | 128 位 | refill 先收齐再装入 |
| `victim_buf` | 128 位 | 被替换的整块先读出来再写回 |
| `req_*` | — | 请求参数跨拍保持 |
| `st` | 4 位 | 状态机进度 |
| `lfsr` | 16 位 | 伪随机替换 |
| `init_ptr` / `init_done` | 10 / 1 位 | 初始化进度 |

---

## 6. 代码

### 分区

| 区 | 行号 | 内容 |
|---|---|---|
| 0 参数 | 71 起 | `SETS=256`、`WAYS=2`、`ENTRIES=512`、状态编码 |
| 1 存储 | 91 起 | 四个数组 + 上电初值 |
| 2 寄存器 | 110 起 | `req_*`、`way_sel`、`beat`、`fill_buf`、`victim_buf`、`init_ptr`、`lfsr` |
| 3 查表/替换 | 135 起 | `hit_ok`、`hit_way_of`、`victim_sel` |
| 4 数据通路 | 173 起 | 选字 + 三个 merge 函数 |
| 5 握手 | 213 起 | `addr_ok` / `data_ok` / `rdata` |
| 6 状态机 | 221 起 | 初始化 + 一次访问全流程 |

### 关键代码

**判命中**（140–148）：这一组两个 way 并行比 tag

```verilog
for (k = 0; k < WAYS; k = k + 1)
    if (tagv_mem[base + k][0] && (tagv_mem[base + k][20:1] == t))
```

**写命中**（297–306）：只改 cache、置 D，不碰内存

```verilog
if (req_op) begin
    if (half_sel) line_hi[set_base + way_sel] <= merge_pair(...);
    else          line_lo[set_base + way_sel] <= merge_pair(...);
    dirty_mem[set_base + way_sel] <= 1'b1;
end
```

**缺失三步**：脏才写回（284–288）、refill 4 拍（325–343）、装入并定 D（346–353）

```verilog
if (tagv_mem[set_base + victim_sel(set_base)][0] &&
    dirty_mem[set_base + victim_sel(set_base)]) begin
    victim_buf <= {line_hi[...], line_lo[...]};
    st <= S_EVICT_REQ;
end

fill_buf[beat*32 +: 32] <= ret_data;

line_lo[set_base + way_sel] <= install_line[63:0];
line_hi[set_base + way_sel] <= install_line[127:64];
tagv_mem[set_base + way_sel] <= {req_tag, 1'b1};
dirty_mem[set_base + way_sel] <= req_op;    // 读缺失 0 / 写缺失 1
```

### 逐拍例子

**读 0x0000_1234 命中**（tag=0x00001，index=0x23，offset=4）

| 拍 | 状态 | 动作 |
|---|---|---|
| T0 | IDLE | 收下请求，锁存 |
| T1 | LOOKUP | 组 0x23 里两个 way 比 tag，命中 way1 |
| T2 | HIT | 按 offset 取 word1，`data_ok` |

**写 0x0000_1238 缺失**（offset=8 → word2）

| 拍 | 状态 | 动作 |
|---|---|---|
| T0 | IDLE | 收下请求 |
| T1 | LOOKUP | 不命中，选 victim（脏） |
| T2 | EVICT_REQ | 发 128 位写回 |
| T3 | EVICT_WAIT | 等握手完成 |
| T4 | REFILL_REQ | 发 4 拍读 |
| T5–T8 | REFILL | 数据进 `fill_buf` |
| T9 | DONE | 合并 word2，装入 + V=1 + D=1，`data_ok` |

---

## 7. 验收问答

| 问题 | 回答 |
|---|---|
| 为什么 2 way × 256 组？ | 平台给 8 位 index；每组写 4 个 tag，只有 way < 4 才会触发替换与写回校验 |
| 为什么 16 B 一块？ | 课件例子；兼顾空间局部性与 tag 开销 |
| 为什么写回不是写直达？ | 同一块多次写只写回一次，省带宽；代价是 D 位和写回通路 |
| 为什么写分配？ | 写缺失先取整块，后续读写命中 |
| 为什么用 LUTRAM 不用 BRAM？ | 命中要一拍出数据（组合读）；BRAM 同步读多一拍 |
| 为什么伪随机替换？ | 面积/控制最省，课件推荐首次设计用 |
| 为什么硬件初始化？ | 上电 V 随机，不初始化会假命中；复位清 V/D = 冷启动 |
| 为什么 tag 只存 20 位？ | index 由组位置隐含，offset 由访问给出，只剩高位是身份 |

---

## 8. 踩过的坑

1. `{tag,V}` 的 **V 在 bit0**，不是 bit20；写反会永远 miss。
2. **复位不初始化**：第二次跑命中旧块，替换时写回的 tag 不在当前组的 4 个 tag 里，测试平台答不上来 → 卡死。
3. **清零写成独立 `always` 块**：Vivado 判多驱动，把 `valid/dirty` 整个优化掉；所有写同一数组的赋值必须在同一个 `always` 里。
4. **组合 `always @(*)` 读存储器**：仿真不重新求值 → 永远 miss；改用函数调用。
5. **Vivado 中文路径**：IP 综合崩 `TclStackFree`，工程放 ASCII 路径。

---

## 9. 自测

1. 没有 V 位，上电后会发生什么？
2. 没有 D 位，write-back 还能实现吗？代价是什么？
3. 为什么写回是 128 位一次，refill 是 4 拍 32 位？
4. 做成 4 way，这套平台还能验证写回吗？为什么？
5. 读缺失和写缺失在状态机里差哪一步？
6. 地址 `0x0000_2A5C` 的 tag、index、offset各是多少？和 `0x0000_1A5C` 同一组吗？

<details>
<summary>答案</summary>

1. V 是随机值，空项会假命中，读到垃圾。
2. 不能只改 cache 不写内存；只能改成 write-through 或每次替换都写回。
3. 写回时整块已经在寄存器里，一次发完最省握手；refill 从内存来，接口按 32 位一拍、4 拍一块。
4. 不能。4 个 tag 正好填满 4 way，不发生替换，写回校验永不触发。
5. 写缺失在 DONE 里要按 `wstrb` 合并 store 数据，且 D 写 1；读缺失直接装、D 写 0。
6. tag=`0x00002`，index=`0xA5`，offset=`0xC`；`0x1A5C` index 也是 `0xA5`、tag=`0x00001`，**同一组、不同 tag**。

</details>

---

## 10. Vivado 手动仿真（GUI 里自己跑一遍）

工程：`C:\course_files\_tmp\exp20_build\run_vivado\project\loongson.xpr`
（**必须在 ASCII 路径**；含中文的目录里 IP 会崩 `TclStackFree`）

### 步骤

1. 打开 Vivado 2019.2 → **Open Project** → 选上面的 `loongson.xpr`。
2. 左侧 **Flow Navigator → SIMULATION → Run Simulation → Run Behavioral Simulation**。
3. 它会自动跑 **1000 ns** 就停——工程自带的 `tb_top.tcl` 只有一句 `run 1000ns`。
4. 在下方 **Tcl Console** 里敲两行（一行一回车）：
   ```
   restart
   run -all
   ```
   `restart` 必须敲，否则会从 1000 ns 的旧状态接着跑。
5. 几秒后 Tcl Console 出现：
   ```
   index 00 finished
   ...
   index ff finished
   ----PASS!!!
   $finish called at time : 696975 ns
   ```
   （696975 ns 是"工程流 + 真 PLL"的数；直接 `xvlog/xelab/xsim` 那条路是 349495 ns。）
6. GUI 里 `$finish` **不会自动关窗口**，看到 PASS 就行；不看波形就点 ■ 停。

### 看波形

- Scope 窗口展开：`tb_top` → `dut`（cache_top）→ 右键 `cache` → **Add to Wave Window**；
- 常看的信号：

| 信号 | 看什么 |
|---|---|
| `cache.st` | 状态机走到哪一步（0=IDLE, 1=LOOKUP, 2=HIT, 3=EVICT_REQ, 4=EVICT_WAIT, 5=REFILL_REQ, 6=REFILL, 7=DONE） |
| `cache.addr_ok` / `cache.data_ok` | 收请求 / 出结果 |
| `dut.test_index` | 跑到第几组测试（00~ff） |
| `cache.tagv_mem[0]` / `[1]` | 组 0 两个 way 的 tag 和 V |
| `cache.line_lo[0]` / `line_hi[0]` | 组 0 way0 的数据块 |
| `cache.dirty_mem[0]` | 组 0 way0 脏不脏 |

- 缩放：选中波形按 `F6` 全览；看细节先 `run 10us` 分段跑再放大。

### 常用 Tcl（直接敲在 Tcl Console）

| 命令 | 作用 |
|---|---|
| `restart` | 回到 0 时刻 |
| `run -all` | 跑到 `$finish` |
| `run 10us` | 再跑 10 µs（分段观察） |
| `step` | 单步 |
| `log_wave -r /` | 记录所有信号（工程 tcl 已带；波形很大、会慢） |

### 坑

1. **不 `restart` 就 `run -all`**：从 1000 ns 的旧状态继续，结果不作数。
2. **`$finish` 后窗口不退出**：正常，别以为卡死。
3. **工程放中文路径**：IP 综合/仿真会崩，保持 `_tmp\exp20_build` 这个 ASCII 路径。
4. **提示 project locked**：关掉另一个 Vivado（GUI 或批处理）再开。
5. 别改 `tb_top.tcl` 的 `run 1000ns`（重开工程会被覆盖），要跑长就在 Tcl 里 `run`。