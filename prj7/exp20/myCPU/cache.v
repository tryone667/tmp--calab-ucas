// ============================================================================
//  cache.v -- exp20 Cache module (prj7)
// ----------------------------------------------------------------------------
//  结构：2 路组相联 × 256 组 × 16 B 行（8 KB），写回 + 写分配
//
//  地址划分 (32 bit)   | tag[31:12] 20b | index[11:4] 8b | offset[3:0] 4b |
//  cache line (16 B)   | word3 | word2 | word1 | word0 |        (每 word 32b)
//
//  存储（按 prj7 课件第 4~8 页的 RAM 组织，每个 entry = {index, way} 一组）：
//      tagv_mem [20:0]   {tag[19:0], V}      两路同时读出 -> 并行比较
//      line_lo  [63:0]   {word1, word0}      offset[3]=0 时用的 64b 数据片
//      line_hi  [63:0]   {word3, word2}      offset[3]=1 时用的 64b 数据片
//      dirty_mem[0]      写回标记
//
//  状态机（一次访问走完，接口全部单请求串行）：
//      IDLE       收 CPU 请求（valid / addr_ok 一拍握手），锁存请求字段
//      LOOKUP     并行比较两路 tag/V：命中 -> HIT
//                 缺失 -> 选 victim（空路优先，否则伪随机）；脏行 -> EVICT_*，
//                 干净/无效 -> REFILL_*
//      HIT        读：直接给出命中路的数据（data_ok）
//                 写：按 wstrb 合并进命中的 64b 数据片，置 D
//      EVICT_REQ  发出 128b 整行写回（wr_req，等 wr_rdy 接受）
//      EVICT_WAIT 等写回请求被取走（wr_rdy 再次拉高）
//      REFILL_REQ 发出 4 拍读请求（rd_req，等 rd_rdy）
//      REFILL     收 4 拍数据进 fill_buf（MissFillBuffer）
//      DONE       把 fill_buf（store miss 先按 wstrb 合并）写进 line_lo/hi，
//                 写 {tag,V} 与 D，给出 data_ok，回 IDLE
//
//  复位：init FSM 用 512 拍把每个 entry 的 V/D 清 0（硬件初始化，课件第 15 页），
//        因此按复位键 = 冷启动；t_AG 见 README 的仿真/上板记录。
// ============================================================================
`timescale 1ns/1ps

module cache(
    input  wire        clk,
    input  wire        resetn,

    // ---- CPU 侧请求 -------------------------------------------------------
    input  wire        valid,
    input  wire        op,          // 1 = 写, 0 = 读
    input  wire [ 7:0] index,
    input  wire [19:0] tag,
    input  wire [ 3:0] offset,      // 行内字节偏移
    input  wire [ 3:0] wstrb,
    input  wire [31:0] wdata,

    // ---- CPU 侧响应 -------------------------------------------------------
    output wire        addr_ok,     // 请求被接收（与 IDLE 同拍）
    output wire        data_ok,     // 完成脉冲（读时 rdata 有效）
    output wire [31:0] rdata,

    // ---- 访存侧读（refill） ----------------------------------------------
    output reg         rd_req,
    output reg  [ 2:0] rd_type,
    output reg  [31:0] rd_addr,
    input  wire        rd_rdy,
    input  wire        ret_valid,
    input  wire        ret_last,
    input  wire [31:0] ret_data,

    // ---- 访存侧写（write-back） ------------------------------------------
    output reg         wr_req,
    output reg  [ 2:0] wr_type,
    output reg  [31:0] wr_addr,
    output reg  [ 3:0] wr_wstrb,
    output reg  [127:0] wr_data,
    input  wire        wr_rdy
);

// ============================================================================
// 0. 规模参数
// ============================================================================
localparam SETS    = 256;
localparam WAYS    = 2;
localparam WAYW    = 1;                    // log2(WAYS)
localparam ENTRIES = SETS * WAYS;

localparam [9:0] INIT_LAST = ENTRIES - 1;  // 初始化序列的最后一个 entry

// 状态编码
localparam [3:0] S_IDLE       = 4'd0;
localparam [3:0] S_LOOKUP     = 4'd1;
localparam [3:0] S_HIT        = 4'd2;
localparam [3:0] S_EVICT_REQ  = 4'd3;
localparam [3:0] S_EVICT_WAIT = 4'd4;
localparam [3:0] S_REFILL_REQ = 4'd5;
localparam [3:0] S_REFILL     = 4'd6;
localparam [3:0] S_DONE       = 4'd7;

// ============================================================================
// 1. 存储体
// ============================================================================
reg [20:0] tagv_mem  [0:ENTRIES-1];   // {tag[19:0], V}
reg [63:0] line_lo   [0:ENTRIES-1];   // {word1, word0}
reg [63:0] line_hi   [0:ENTRIES-1];   // {word3, word2}
reg        dirty_mem [0:ENTRIES-1];
//不用定制的bank可能失去保护
// 上电初值（综合成 RAM 的 INIT；运行期清理由下面的 init FSM 完成）
integer init_i;
initial begin
    for (init_i = 0; init_i < ENTRIES; init_i = init_i + 1) begin
        tagv_mem[init_i]  = 21'b0;
        line_lo[init_i]   = 64'b0;
        line_hi[init_i]   = 64'b0;
        dirty_mem[init_i] = 1'b0;
    end
end

// ============================================================================
// 2. 请求锁存与流水寄存器
// ============================================================================
reg [3:0]  st;

reg        req_op;
reg [7:0]  req_index;
reg [19:0] req_tag;
reg [3:0]  req_offset;
reg [3:0]  req_wstrb;
reg [31:0] req_wdata;

reg [1:0]  way_sel;     // LOOKUP 选中的路（命中路或 victim）
reg [1:0]  beat;        // refill 已收到的拍数
reg [127:0] fill_buf;   // MissFillBuffer：refill 数据先收齐再写入
reg [127:0] victim_buf; // 被替换行：整行读进寄存器后再写回

// 硬件初始化（课件第 15 页）：复位后用 512 拍把每个 entry 的 V/D 清 0
reg [9:0]  init_ptr;
reg        init_done;

// 伪随机替换（课件第 14 页）：16 位 LFSR，取 lfsr[0] 做 victim 选择
reg  [15:0] lfsr;
wire        lfsr_fb = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];

// ============================================================================
// 3. 查表 / 替换：以函数实现，调用时读到的就是当前 RAM 内容
// ============================================================================
wire [8:0] set_base = {req_index, {WAYW{1'b0}}};   // 该组 0 号 entry

// 命中探测：遍历该组所有路，V=1 且 tag 相等即命中
function hit_ok(input [8:0] base, input [19:0] t);
    integer k;
    begin
        hit_ok = 1'b0;
        for (k = 0; k < WAYS; k = k + 1)
            if (tagv_mem[base + k][0] && (tagv_mem[base + k][20:1] == t))
                hit_ok = 1'b1;
    end
endfunction

// 命中路号（只在 hit_ok=1 时有意义）
function [1:0] hit_way_of(input [8:0] base, input [19:0] t);
    integer k;
    begin
        hit_way_of = 2'd0;
        for (k = 0; k < WAYS; k = k + 1)
            if (tagv_mem[base + k][0] && (tagv_mem[base + k][20:1] == t))
                hit_way_of = k[1:0];
    end
endfunction

// victim 选择：优先空路，全满时用伪随机位决定
function [1:0] victim_sel(input [8:0] base);
    integer k;
    begin
        victim_sel = lfsr[0] ? 2'd1 : 2'd0;
        for (k = 0; k < WAYS; k = k + 1)
            if (!tagv_mem[base + k][0])
                victim_sel = k[1:0];
    end
endfunction

// ============================================================================
// 4. 数据通路：行内选字 + 按 wstrb 合并
// ============================================================================
wire [1:0]  word_sel = req_offset[3:2];            // 行内第几个 32b word
wire        half_sel = req_offset[3];              // 0=line_lo, 1=line_hi
wire [63:0] sel_pair = half_sel ? line_hi[set_base + way_sel]
                                : line_lo[set_base + way_sel];
wire [31:0] sel_word = req_offset[2] ? sel_pair[63:32] : sel_pair[31:0];

// 32b 字内按字节使能合并
function [31:0] merge_word(input [31:0] word, input [3:0] strb, input [31:0] din);
    begin
        merge_word = word;
        if (strb[0]) merge_word[7:0]   = din[7:0];
        if (strb[1]) merge_word[15:8]  = din[15:8];
        if (strb[2]) merge_word[23:16] = din[23:16];
        if (strb[3]) merge_word[31:24] = din[31:24];
    end
endfunction

// 64b 片内按 sel32 选一个字再合并
function [63:0] merge_pair(input [63:0] pair, input sel32, input [3:0] strb, input [31:0] din);
    begin
        merge_pair = sel32 ? {merge_word(pair[63:32], strb, din), pair[31:0]}
                           : {pair[63:32], merge_word(pair[31:0], strb, din)};
    end
endfunction

// 128b 整行内按 word 选择再合并
function [127:0] merge_line(input [127:0] line, input [1:0] wsel, input [3:0] strb, input [31:0] din);
    begin
        merge_line = line;
        merge_line[wsel*32 +: 32] = merge_word(line[wsel*32 +: 32], strb, din);
    end
endfunction

// 安装进 cache 的行：store miss 要先把 store 数据合并进 refill 数据
wire [127:0] install_line = req_op ? merge_line(fill_buf, word_sel, req_wstrb, req_wdata)
                                   : fill_buf;

// ============================================================================
// 5. 对外握手
// ============================================================================
assign addr_ok = init_done && (st == S_IDLE) && valid;   // 初始化期间不收请求
assign data_ok = (st == S_HIT) || (st == S_DONE);        // 读/写都在完成态给一拍
assign rdata   = (st == S_DONE) ? fill_buf[word_sel*32 +: 32]
                                : ((st == S_HIT) ? sel_word : 32'b0);

// ============================================================================
// 6. 主状态机（初始化序列 + 一次访问的完整流程都在这里）
// ============================================================================
always @(posedge clk) begin
    if (!resetn) begin
        st         <= S_IDLE;
        req_op     <= 1'b0;
        req_index  <= 8'b0;
        req_tag    <= 20'b0;
        req_offset <= 4'b0;
        req_wstrb  <= 4'b0;
        req_wdata  <= 32'b0;
        way_sel    <= 2'b0;
        beat       <= 2'b0;
        fill_buf   <= 128'b0;
        victim_buf <= 128'b0;
        rd_req     <= 1'b0;
        rd_type    <= 3'b0;
        rd_addr    <= 32'b0;
        wr_req     <= 1'b0;
        wr_type    <= 3'b0;
        wr_addr    <= 32'b0;
        wr_wstrb   <= 4'b0;
        wr_data    <= 128'b0;
        init_ptr   <= 10'b0;
        init_done  <= 1'b0;
        lfsr       <= 16'hACE1;
    end
    else begin
        rd_req <= 1'b0;                       // 请求默认只拉一拍
        wr_req <= 1'b0;
        lfsr   <= {lfsr[14:0], lfsr_fb};

        if (!init_done) begin
            // ---- 硬件初始化：逐 entry 清 V/D（复用 refill 的写口） ----
            tagv_mem[init_ptr]  <= 21'b0;
            dirty_mem[init_ptr] <= 1'b0;
            init_ptr            <= init_ptr + 10'd1;
            if (init_ptr == INIT_LAST)
                init_done <= 1'b1;
        end
        else begin
            case (st)
                // ---- 收请求 -------------------------------------------------
                S_IDLE: begin
                    if (valid) begin
                        req_op     <= op;
                        req_index  <= index;
                        req_tag    <= tag;
                        req_offset <= offset;
                        req_wstrb  <= wstrb;
                        req_wdata  <= wdata;
                        st         <= S_LOOKUP;
                    end
                end

                // ---- 比较 tag、决定命中/替换 ---------------------------------
                S_LOOKUP: begin
                    if (hit_ok(set_base, req_tag)) begin
                        way_sel <= hit_way_of(set_base, req_tag);
                        st      <= S_HIT;
                    end
                    else begin
                        way_sel <= victim_sel(set_base);
                        if (tagv_mem[set_base + victim_sel(set_base)][0] &&
                            dirty_mem[set_base + victim_sel(set_base)]) begin
                            // 脏 victim：整行先读进寄存器，下一状态写回
                            victim_buf <= {line_hi[set_base + victim_sel(set_base)],
                                           line_lo[set_base + victim_sel(set_base)]};
                            st         <= S_EVICT_REQ;
                        end
                        else
                            st <= S_REFILL_REQ;
                    end
                end

                // ---- 命中：读直接返回，写就地合并 ----------------------------
                S_HIT: begin
                    if (req_op) begin
                        if (half_sel)
                            line_hi[set_base + way_sel] <= merge_pair(sel_pair, req_offset[2], req_wstrb, req_wdata);
                        else
                            line_lo[set_base + way_sel] <= merge_pair(sel_pair, req_offset[2], req_wstrb, req_wdata);
                        dirty_mem[set_base + way_sel] <= 1'b1;
                    end
                    st <= S_IDLE;
                end

                // ---- 写回脏行：整行 128b -------------------------------------
                S_EVICT_REQ: begin
                    if (wr_rdy) begin
                        wr_req   <= 1'b1;
                        wr_type  <= 3'b0;
                        wr_addr  <= {tagv_mem[set_base + way_sel][20:1], req_index, 4'b0};
                        wr_wstrb <= 4'b1111;
                        wr_data  <= victim_buf;
                        st       <= S_EVICT_WAIT;
                    end
                end

                S_EVICT_WAIT: begin
                    if (wr_rdy) st <= S_REFILL_REQ;
                end

                // ---- 4 拍读 refill -------------------------------------------
                S_REFILL_REQ: begin
                    if (rd_rdy) begin
                        rd_req  <= 1'b1;
                        rd_type <= 3'b0;
                        rd_addr <= {req_tag, req_index, 4'b0};
                        beat    <= 2'b0;
                        st      <= S_REFILL;
                    end
                end

                S_REFILL: begin
                    if (ret_valid) begin
                        fill_buf[beat*32 +: 32] <= ret_data;
                        if (beat == 2'd3)
                            st <= S_DONE;
                        else
                            beat <= beat + 2'b01;
                    end
                end

                // ---- 安装：写数据片 + {tag,V} + D，返回完成 -------------------
                S_DONE: begin
                    fill_buf                    <= install_line;
                    line_lo[set_base + way_sel] <= install_line[63:0];
                    line_hi[set_base + way_sel] <= install_line[127:64];
                    tagv_mem[set_base + way_sel] <= {req_tag, 1'b1};
                    dirty_mem[set_base + way_sel] <= req_op;
                    st <= S_IDLE;
                end

                default: st <= S_IDLE;
            endcase
        end
    end
end

endmodule
