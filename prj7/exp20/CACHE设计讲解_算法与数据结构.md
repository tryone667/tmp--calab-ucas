# Cache 设计讲解：先讲算法，再讲数据结构，最后落到代码

> 以 exp20 的 [`myCPU/cache.v`](myCPU/cache.v) 为例（2 路 × 256 组 × 16 B 行、写回 + 写分配、伪随机替换、硬件初始化）。
> 文中的行号以 2026-12-08 版为准（该版 361 行）；代码改了行号会漂，按"区名 + 函数名"找即可。
> 讲解顺序刻意按 **算法 → 数据结构 → 代码** 走，不按文件顺序走。

---

## 0. 一句话结论

**cache = 一个查找结构（数据结构）+ 一套访问协议（算法）。**

- **算法**回答：命中怎么办？缺失怎么办？写怎么办？满了踢谁？什么时候把数据写回内存？怎么初始化？
- **数据结构**回答：怎么在一拍里判断命中？怎么知道哪一行"脏"？怎么记住该踢哪一路？怎么在一次访问跨好几拍时把请求和中间结果存住？

先有算法，才需要 `V`、`D`、`tag`、`way`、`LFSR` 这些字段——它们是**为算法服务的**，不是凭空定义的。下面按这个逻辑讲。

---

## 1. 算法层：cache 到底要做什么

### 1.1 它对外只有两个接口

**CPU 侧（被服务方）**：一次访问给它

| 信号 | 含义 |
|---|---|
| `op` | 读还是写 |
| `tag` / `index` / `offset` | 地址切成的三段 |
| `wstrb` / `wdata` | 写哪些字节、写什么 |
| `valid` → `addr_ok` | 请求有效 / 被接收（一拍握手） |
| `data_ok`（+ `rdata`） | 完成脉冲，读时带回数据 |

**内存侧（它去求人）**：

| 信号 | 含义 |
|---|---|
| `rd_req` / `rd_rdy` | 我要读一行 |
| `ret_valid` / `ret_data` × 4 拍 | 一行分 4 拍回来 |
| `wr_req` / `wr_rdy` | 我要整行写回（128 位一次） |

注意两个协议不一样：**读是一行分 4 拍**，**写是一整行一次**。这是因为写回发生在"替换"时，手上已经有一整行了。

### 1.2 四条主干算法（一张决策表就能说清）

| 场景 | 算法动作 | 内存访问 | 结束时 |
|---|---|---|---|
| **读命中** | 比 tag → 选中那一路 → 按 offset 取 word | 无 | `data_ok` 带回数据 |
| **读缺失** | 选 victim → 脏就先写回 → refill 4 拍 → 装行（V=1, D=0） | 可能 1 次写 + 1 次读 | `data_ok` 带回数据 |
| **写命中** | 按 `wstrb` 合并字节 → 置 D=1 | **无**（写回策略） | `data_ok` |
| **写缺失** | 选 victim → 脏就先写回 → refill → 把 store 数据合进去 → 装行（V=1, D=1） | 可能 1 次写 + 1 次读 | `data_ok` |
| **初始化** | 512 拍把每个 entry 的 V/D 清 0 | 无 | 放行访问 |

四条的共性：**先判命中，命中就地完成；缺失就走"腾位置 → 取整行 → 装回去"**。差别只在写的时候多一步"合并字节"和"D=1"。

### 1.3 伪代码（算法视角，不含时序）

```
访问(addr, op, wstrb, wdata):
    (tag, index, offset) = 切分(addr)

    way = 查表(index, tag)              # 一拍内并行比较所有 way 的 {tag,V}
    if way != 无:                       # ---------- 命中 ----------
        if op == 写:
            data[way] = 按字节合并(data[way], offset, wstrb, wdata)
            D[way] = 1
        return 读字(data[way], offset)
    else:                               # ---------- 缺失 ----------
        v = 选victim(index)             # 空路优先，全满用伪随机
        if V[v] and D[v]:
            写回内存(整行 128 位)
        行 = 读内存(addr)                # 4 拍
        if op == 写:
            行 = 按字节合并(行, offset, wstrb, wdata)
            d = 1
        else:
            d = 0
        装入(index, v, tag, 行, d)       # V=1
        return 读字(行, offset)
```

这段伪代码和 `cache.v` 的状态机是**一一对应**的：`查表` = S_LOOKUP，`命中` = S_HIT，`写回` = S_EVICT_REQ/WAIT，`读内存` = S_REFILL_REQ/REFILL，`装入` = S_DONE。

### 1.4 每条算法的时序成本

| 动作 | 拍数 | 说明 |
|---|---|---|
| 接受请求 | 1 拍 | `valid` 与 `addr_ok` 同拍 |
| 命中 | 再 2 拍 | LOOKUP 1 拍 + HIT 1 拍出 `data_ok` |
| 写回 | 2 拍握手 | 发 `wr_req`，等 `wr_rdy` 接受、再等它落下 |
| refill | 1 + 4 拍 | 发 `rd_req`，收 4 拍数据 |
| 一次缺失总计 | 约 8–10 拍 | 看要不要写回 |
| 初始化 | 512 拍（50 MHz 下 10.2 µs） | 只在上电/复位后一次 |

### 1.5 为什么选这几条算法（动机）

- **write-back（写回）**：一行通常会被写多次（循环里的 `a[i]`），只改 cache、走的时候写一次，比"每次写都捅内存"省带宽。
- **write-allocate（写分配）**：写缺失时先把整行取回来，之后再读写这一行的其他字节就命中了；代价是第一次写要等 refill。
- **伪随机替换**：不需要给每一路维护"年龄"，一个 16 位 LFSR 的一位就够了，面积和控制都最省（课件原话："初次设计采用伪随机替换算法是最容易实现的"）。
- **空路优先**：空行不需要写回，白省一次 128 位写。
- **整行缓冲（victim_buf / fill_buf）**：把"读旧行"和"写新行"拆成两拍各自完成，控制简单，不会出现半行状态。
- **硬件初始化**：RAM 上电内容不确定，V 可能是 1，必须先清；走一遍写口即可，几乎不花时间。

---

## 2. 数据结构层：每个字段都是为算法而生

### 2.1 一行（cache line）：算法的搬运单位

算法说"缺失要取一整行"，那就得有地方放一整行：

```
line (16 B = 128 bit)：  | word3 | word2 | word1 | word0 |
                           31:0    31:0    31:0    31:0
```

实现上拆成两片 64 位（`line_lo` = {word1,word0}，`line_hi` = {word3,word2}），原因是算法每次只访问**一个 word**：

- `offset[3]` 选哪片（0=lo，1=hi）；
- `offset[2]` 选片内高/低 32 位。

如果做成一片 128 位，每次也要切出 32 位用，位宽大、扇出大、没必要。

### 2.2 tag + V：为了"一拍判命中"

算法第一句是"查表"，要在一拍内回答两个问题：

1. **这一路有没有东西？** → 需要 **V（valid）**。没有它，RAM 上电的随机内容会被当成有效行，出现"假命中"。
2. **这一路是不是我要的那个地址？** → 需要 **tag**。index 只决定"在哪一组"，同一组里可能住着别的地址。

两者拼在一起存（`{tag, V}` 共 21 位），一次读出、一次比较就够：

```verilog
if (tagv_mem[base + k][0] && (tagv_mem[base + k][20:1] == t))
```

> 注意位序：`{tag, V}` 拼接后 **V 在 bit0、tag 在 [20:1]**。这是实现细节，但写错就会"永远 miss"。

### 2.3 D（dirty）：为了 write-back 算法

write-back 的核心是"写的时候不碰内存"，那什么时候碰？——**这一行被踢出去的时候**。于是算法需要记住"这行自打进来以后被改过吗"：

- **D = 0**：和内存一致，踢掉直接丢，不用写回；
- **D = 1**：改过，踢之前必须整行写回。

维护规则（对应算法）：

| 事件 | D |
|---|---|
| 写命中 | 置 1 |
| 写缺失（refill 后合并 store 数据） | 置 1 |
| 读缺失（refill 装进来） | 置 0 |

**如果没有 D 位**：要么改成 write-through（每次写都写内存，带宽翻倍），要么每次替换都写回（干净的也写，浪费带宽）。所以 D 不是"多出来的一个位"，它是 write-back 算法的**必要状态**。

### 2.4 index / way：为了"组相联"

算法需要在"有限的槽位"里找位置，这就需要把 cache 组织成二维：

```
256 个 set（组），每组 2 个 way（路）

set 0:  way0 [tag,V | 16B data | D]   way1 [tag,V | 16B data | D]
set 1:  ...
...
set 255
```

- **index（8 位）** 选组：`set_base = index × 2`；
- **way（0/1）** 是组内槽位：靠 `way_sel` 记住；
- 一条记录的数组下标 = `set_base + way`；
- 容量 = `2 × 256 × 16 B = 8 KB`。

**为什么需要 way（而不是直接映射）**：直接映射时，两个地址只要 index 相同就互相踢，冲突太多。2 路让同一组能同时住两行，冲突率明显下降；代价是每次要并行比两个 tag、替换时要挑一个。

### 2.5 替换状态：LFSR

算法说"满了要挑一个 victim"，那就得有个"挑"的依据。LRU 需要给每路存"年龄"、每次访问更新，面积和控制都重；伪随机只需要一个移位寄存器：

```verilog
reg  [15:0] lfsr;
wire        lfsr_fb = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];
lfsr <= {lfsr[14:0], lfsr_fb};        // 每拍移一位
victim_sel = lfsr[0] ? 1 : 0;         // 取一位当"随机"选择
```

再叠加"空路优先"：

```
victim = lfsr[0] 选的那一路；
如果组里有空路（V=0），就用空路。
```

### 2.6 缓冲与锁存：算法的"中间变量"

一次缺失要走 8–10 拍，算法执行到一半时，"请求参数"和"中间结果"必须有地方放：

| 结构 | 存什么 | 服务于哪一步算法 |
|---|---|---|
| `req_op/tag/index/offset/wstrb/wdata` | 本次请求的参数 | 整条流程（CPU 早把请求撤了） |
| `way_sel` | 命中路 / 选中的 victim 路 | 命中写、装行、写回定位 |
| `beat` | refill 收到第几拍（0~3） | 4 拍拼行 |
| `fill_buf` | MissFillBuffer：拼好的整行 | 装行（写缺失还要先合并） |
| `victim_buf` | 被替换行的整行快照 | 写回时一次 128 位发出 |
| `st` | 当前状态 | 记住算法走到哪一步 |
| `init_ptr` / `init_done` | 初始化进度 | 上电清 V/D |

这些都不是"有语义的数据"，而是**算法的中间状态**——没有它们，多拍流程就接不起来。

### 2.7 对照表：数据结构 → 支撑哪个算法

| 数据结构 | 位宽/规模 | 支撑的算法步骤 |
|---|---|---|
| `tagv_mem` | 21 位 × 512 | 一拍判命中（tag 比较 + V 检查） |
| `line_lo` / `line_hi` | 64 位 × 512 × 2 | 整行搬运、按 word 取数、按字节合并 |
| `dirty_mem` | 1 位 × 512 | write-back 的"要不要写回" |
| index（地址字段） | 8 位 | 定位组（`set_base`） |
| way / `way_sel` | 2 路 | 组内选择、替换选择 |
| `lfsr` | 16 位 | 伪随机替换 |
| `fill_buf` / `victim_buf` | 128 位 × 2 | refill 收齐、写回整行 |
| `req_*` / `beat` / `st` | — | 跨拍保持请求与进度 |

---

## 3. 落到代码

### 3.1 文件分区（先看骨架）

| 区 | 行号 | 内容 |
|---|---|---|
| 0 规模参数 | 71 起 | `SETS=256`、`WAYS=2`、`ENTRIES=512`、8 个状态编码 |
| 1 存储体 | 91 起 | `tagv_mem` / `line_lo` / `line_hi` / `dirty_mem` + 上电初值 |
| 2 请求锁存与寄存器 | 110 起 | `req_*`、`way_sel`、`beat`、`fill_buf`、`victim_buf`、`init_ptr`、`lfsr` |
| 3 查表/替换函数 | 135 起 | `hit_ok`、`hit_way_of`、`victim_sel` |
| 4 数据通路 | 173 起 | `word_sel`/`half_sel`/`sel_pair`/`sel_word`、三个 merge 函数 |
| 5 对外握手 | 213 起 | `addr_ok` / `data_ok` / `rdata` |
| 6 主状态机 | 221 起 | 初始化序列 + 一次访问的完整流程 |

### 3.2 五段关键代码

**① 存储（91–96）**——对应 2.1~2.4

```verilog
reg [20:0] tagv_mem  [0:ENTRIES-1];   // {tag[19:0], V}
reg [63:0] line_lo   [0:ENTRIES-1];   // {word1, word0}
reg [63:0] line_hi   [0:ENTRIES-1];   // {word3, word2}
reg        dirty_mem [0:ENTRIES-1];
```

**② 判命中（140–148）**——对应 2.2

```verilog
for (k = 0; k < WAYS; k = k + 1)
    if (tagv_mem[base + k][0] && (tagv_mem[base + k][20:1] == t))
```

循环在综合时展开成两套比较器**并联**，所以是一拍出结果，不是跑两遍。

**③ 取字与合并（175–179、182–210）**——对应 2.1

```verilog
wire [1:0]  word_sel = req_offset[3:2];       // 第几个 32b word
wire        half_sel = req_offset[3];         // 哪片 64b
wire [63:0] sel_pair = half_sel ? line_hi[...] : line_lo[...];
wire [31:0] sel_word = req_offset[2] ? sel_pair[63:32] : sel_pair[31:0];
```

`merge_word → merge_pair → merge_line` 三层，就是"字节 → 64 位片 → 整行"的合并。

**④ 命中（297–306）**——对应 1.2 的"写命中"

```verilog
if (req_op) begin
    if (half_sel) line_hi[set_base + way_sel] <= merge_pair(...);
    else          line_lo[set_base + way_sel] <= merge_pair(...);
    dirty_mem[set_base + way_sel] <= 1'b1;     // ← 只标脏，不写内存
end
```

**⑤ 缺失的三步（284–288 写回、325–343 refill、346–353 装行）**

```verilog
// 选 victim 时：脏才写回
if (tagv_mem[set_base + victim_sel(set_base)][0] &&
    dirty_mem[set_base + victim_sel(set_base)]) begin
    victim_buf <= {line_hi[...], line_lo[...]};     // 整行快照
    st <= S_EVICT_REQ;
end

// refill：4 拍拼行
fill_buf[beat*32 +: 32] <= ret_data;

// 装行：写缺失先合并，D 直接由 req_op 决定
line_lo[set_base + way_sel] <= install_line[63:0];
line_hi[set_base + way_sel] <= install_line[127:64];
tagv_mem[set_base + way_sel] <= {req_tag, 1'b1};
dirty_mem[set_base + way_sel] <= req_op;            // 读缺失 0 / 写缺失 1
```

### 3.3 逐拍追踪两个例子

**例 A：读 0x0000_1234 命中**（tag=0x00001, index=0x23, offset=0x4）

| 拍 | 状态 | 动作 |
|---|---|---|
| T0 | IDLE | `valid && addr_ok`，锁存请求 |
| T1 | LOOKUP | 比 `set 0x23` 两路 tag，命中 way1 |
| T2 | HIT | `half_sel=0` 选 lo 片、`offset[2]=1` 选高 32 位 → `data_ok`，回 word1 |

**例 B：写 0x0000_1238 缺失**（offset=0x8 → word2）

| 拍 | 状态 | 动作 |
|---|---|---|
| T0 | IDLE | 收请求，锁存 |
| T1 | LOOKUP | 不命中，选 victim（假设脏） |
| T2 | EVICT_REQ | `wr_req` 发出整行 128 位写回 |
| T3 | EVICT_WAIT | 等 `wr_rdy` 落下 |
| T4 | REFILL_REQ | `rd_req`，地址 `{tag,index,0000}` |
| T5–T8 | REFILL | 4 拍数据进 `fill_buf` |
| T9 | DONE | `install_line` 合并 word2，写两片 data + `{tag,1}` + D=1，`data_ok` |

---

## 4. 设计取舍问答（验收常问）

| 问题 | 回答 |
|---|---|
| 为什么 2 路？ | 测试平台每组写 4 个 tag，只有路数 < 4 才会触发替换和写回校验；2 路也是课件示例的相联度 |
| 为什么 256 组？ | 平台给 8 位 index，一一对应，避免地址混叠 |
| 为什么 16 B 一行？ | 课件例子（4 word），LA32R 常见；兼顾空间局部性和带宽 |
| 为什么写回而不是写直达？ | 同一行多次写只写回一次，省带宽；代价是要 D 位和 evict 通路 |
| 为什么写分配？ | 写缺失先取整行，后续读写命中；代价是第一次写要等 refill |
| 为什么 data 用 LUTRAM 不用 BRAM？ | 命中要一拍出数据（组合读）；BRAM 同步读会多一拍 |
| 为什么伪随机而不是 LRU？ | 面积/控制最省，课件推荐首次设计用；LRU 要维护年龄 |
| 为什么整行缓冲？ | 写回一次发出、refill 收齐再装，避免半行状态，控制简单 |
| 为什么硬件初始化？ | RAM 上电内容不定，V 可能为 1；复位后清 V/D，按复位 = 冷启动 |

---

## 5. 踩过的坑（可以当调试经历讲）

1. **`{tag,V}` 的 V 在 bit0，不在 bit20**：按 bit20 取 V 会永远 miss，第一组就 `replace_wrong`。
2. **复位不初始化**：第二次跑命中旧行，逐出时写回地址的 tag 不在当前 index 的 4 个 tag 里，测试平台的"内存"答不上来，`do_wr` 卡死 → 板子按复位后卡在 00。修法：硬件初始化序列。
3. **清零写成独立 `always` 块**：Vivado 判成多驱动，把 `valid/dirty` 整个优化掉（网表里一个节点都不剩），仿真对、综合错。修法：所有对同一数组的赋值放进同一个 `always`。
4. **组合 `always @(*)` 读存储器**：仿真不重新求值，永远 miss。改成函数调用。
5. **Vivado 中文路径**：IP 综合会崩 `TclStackFree`，工程放 ASCII 路径。

---

## 6. 自测（想清楚这几题就真懂了）

1. 如果没有 `V` 位，上电后会发生什么？
2. 如果没有 `D` 位，write-back 还能实现吗？代价是什么？
3. 为什么写回是 128 位一次，而 refill 是 4 拍 32 位？
4. 如果做成 4 路，这套测试平台还能验证写回吗？为什么？
5. 读缺失和写缺失在状态机里差哪一步？只差 `install_line` 的合并和 `D` 的取值吗？
6. 如果把 `set_base = {req_index, 1'b0}` 写成 `{req_index, 2'b00}`（假设 WAYS 仍是 2），会错在哪？

<details>
<summary>参考答案</summary>

1. RAM 上电内容随机，V 会被当成 1，出现假命中，读到垃圾数据；所以必须初始化清 V。
2. 不能"只改 cache 不写内存"；要么每次写都写内存（write-through），要么每次替换都写回（干净行也写）。
3. 写回的来源是 victim 整行（已经缓存住了，一次发完最省握手）；refill 的来源是内存，接口按 32 位一拍、4 拍传一行。
4. 不能。4 个 tag 正好填满 4 路，不发生替换，`replace_wrong` 永远不触发。
5. 只差两步：写缺失在 DONE 里要把 store 数据按 `wstrb` 合并进 refill 行，并且 `D` 写 1；读缺失直接装、`D` 写 0。
6. entry 下标会变成 `index*4`，但数组只有 512 项、两路，等于跳着用、一半空间浪费，组号也对不上。

</details>
