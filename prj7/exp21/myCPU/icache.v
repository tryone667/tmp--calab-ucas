// ============================================================================
//  icache.v -- exp21 指令 Cache（只读，PIPT）
// ----------------------------------------------------------------------------
//  * 2 way × 256 组 × 16 B 行 = 8 KB；tag 20 / index 8 / offset 4
//  * 只读：没有 D 位、没有写回；miss 时顺序读 4 个 word 填一行
//  * 硬件初始化：复位后用 512 拍把每个 entry 的 V 清 0
//  * CPU 侧：与原来的 SRAM 口同协议（req/addr/addr_ok/data_ok/rdata）
//    访存侧：单字读（mem_req/mem_addr/mem_addr_ok/mem_data_ok/mem_rdata）
// ============================================================================
`timescale 1ns/1ps

module icache(
    input  wire        clk,
    input  wire        resetn,

    // ---- CPU 侧（取指引擎）----------------------------------------------
    input  wire        cpu_req,
    input  wire [31:0] cpu_addr,
    output wire        cpu_addr_ok,
    output wire        cpu_data_ok,
    output wire [31:0] cpu_rdata,

    // ---- 访存侧（单字读）------------------------------------------------
    output reg         mem_req,
    output reg  [31:0] mem_addr,
    input  wire        mem_addr_ok,
    input  wire        mem_data_ok,
    input  wire [31:0] mem_rdata
);

// ---------------------------------------------------------------------------
// 0. 参数
// ---------------------------------------------------------------------------
localparam SETS    = 256;
localparam WAYS    = 2;
localparam WAYW    = 1;                 // log2(WAYS)
localparam ENTRIES = SETS * WAYS;

localparam [9:0] INIT_LAST = ENTRIES - 1;

localparam [2:0] S_IDLE      = 3'd0;
localparam [2:0] S_LOOKUP    = 3'd1;
localparam [2:0] S_HIT       = 3'd2;
localparam [2:0] S_REF_REQ   = 3'd3;
localparam [2:0] S_REF_WAIT  = 3'd4;
localparam [2:0] S_INSTALL   = 3'd5;

// ---------------------------------------------------------------------------
// 1. 存储：每项 {tag, V} + 两块 64b 数据
// ---------------------------------------------------------------------------
reg [20:0] tagv_mem [0:ENTRIES-1];
reg [63:0] line_lo  [0:ENTRIES-1];
reg [63:0] line_hi  [0:ENTRIES-1];

integer init_i;
initial begin
    for (init_i = 0; init_i < ENTRIES; init_i = init_i + 1) begin
        tagv_mem[init_i] = 21'b0;
        line_lo[init_i]  = 64'b0;
        line_hi[init_i]  = 64'b0;
    end
end

// ---------------------------------------------------------------------------
// 2. 状态与寄存器
// ---------------------------------------------------------------------------
reg [2:0]  st;
reg [31:0] req_addr;
reg [31:0] line_base;      // miss 时的行基址（已按 16B 对齐）
reg [1:0]  way_sel;
reg [1:0]  beat;
reg [127:0] fill_buf;

reg [9:0]  init_ptr;
reg        init_done;

reg  [15:0] lfsr;
wire        lfsr_fb = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];

wire [7:0]  req_index  = req_addr[11:4];
wire [19:0] req_tag    = req_addr[31:12];
wire [1:0]  req_word   = req_addr[3:2];
wire [8:0]  set_base   = {req_index, {WAYW{1'b0}}};

// ---------------------------------------------------------------------------
// 3. 命中 / 替换
// ---------------------------------------------------------------------------
function hit_ok(input [8:0] base, input [19:0] t);
    integer k;
    begin
        hit_ok = 1'b0;
        for (k = 0; k < WAYS; k = k + 1)
            if (tagv_mem[base + k][0] && (tagv_mem[base + k][20:1] == t))
                hit_ok = 1'b1;
    end
endfunction

function [1:0] hit_way_of(input [8:0] base, input [19:0] t);
    integer k;
    begin
        hit_way_of = 2'd0;
        for (k = 0; k < WAYS; k = k + 1)
            if (tagv_mem[base + k][0] && (tagv_mem[base + k][20:1] == t))
                hit_way_of = k[1:0];
    end
endfunction

function [1:0] victim_sel(input [8:0] base);
    integer k;
    begin
        victim_sel = lfsr[0] ? 2'd1 : 2'd0;
        for (k = 0; k < WAYS; k = k + 1)
            if (!tagv_mem[base + k][0])
                victim_sel = k[1:0];
    end
endfunction

// ---------------------------------------------------------------------------
// 4. 取字（命中从数据阵列，INSTALL 从 fill_buf）
// ---------------------------------------------------------------------------
wire [1:0]  word_sel = req_word;
wire        half_sel = req_word[1];
wire [63:0] hit_pair = half_sel ? line_hi[set_base + way_sel]
                                : line_lo[set_base + way_sel];
wire [31:0] hit_word = req_word[0] ? hit_pair[63:32] : hit_pair[31:0];

// ---------------------------------------------------------------------------
// 5. 对外
// ---------------------------------------------------------------------------
assign cpu_addr_ok = init_done && (st == S_IDLE) && cpu_req;
assign cpu_data_ok = (st == S_HIT) || (st == S_INSTALL);
assign cpu_rdata   = (st == S_INSTALL) ? fill_buf[word_sel*32 +: 32]
                                       : ((st == S_HIT) ? hit_word : 32'b0);

// ---------------------------------------------------------------------------
// 6. 主状态机
// ---------------------------------------------------------------------------
always @(posedge clk) begin
    if (!resetn) begin
        st         <= S_IDLE;
        req_addr   <= 32'b0;
        line_base  <= 32'b0;
        way_sel    <= 2'd0;
        beat       <= 2'd0;
        fill_buf   <= 128'b0;
        init_ptr   <= 10'b0;
        init_done  <= 1'b0;
        lfsr       <= 16'hACE1;
        mem_req    <= 1'b0;
        mem_addr   <= 32'b0;
    end
    else begin
        lfsr <= {lfsr[14:0], lfsr_fb};

        if (!init_done) begin
            // 硬件初始化：清 V（复用装入时的 tag/V 写口）
            tagv_mem[init_ptr] <= 21'b0;
            init_ptr           <= init_ptr + 10'd1;
            if (init_ptr == INIT_LAST)
                init_done <= 1'b1;
        end
        else begin
            case (st)
                // ---- 收取指请求 ------------------------------------------
                S_IDLE: begin
                    mem_req <= 1'b0;
                    if (cpu_req) begin
                        req_addr <= cpu_addr;
                        st       <= S_LOOKUP;
                    end
                end

                // ---- 查 tag ----------------------------------------------
                S_LOOKUP: begin
                    if (hit_ok(set_base, req_tag)) begin
                        way_sel <= hit_way_of(set_base, req_tag);
                        st      <= S_HIT;
                    end
                    else begin
                        way_sel   <= victim_sel(set_base);
                        line_base <= {req_tag, req_index, 4'b0};
                        beat      <= 2'd0;
                        st        <= S_REF_REQ;
                    end
                end

                // ---- 命中：给数据 ----------------------------------------
                S_HIT: begin
                    st <= S_IDLE;
                end

                // ---- 缺失：逐字读满 4 拍 ---------------------------------
                S_REF_REQ: begin
                    mem_req  <= 1'b1;
                    mem_addr <= line_base + {beat, 2'b00};
                    if (mem_addr_ok) begin
                        mem_req <= 1'b0;
                        st      <= S_REF_WAIT;
                    end
                end

                S_REF_WAIT: begin
                    if (mem_data_ok) begin
                        fill_buf[beat*32 +: 32] <= mem_rdata;
                        if (beat == 2'd3) begin
                            st <= S_INSTALL;
                        end
                        else begin
                            beat <= beat + 2'd1;
                            st   <= S_REF_REQ;
                        end
                    end
                end

                // ---- 装入整行，并给发起者数据 -----------------------------
                S_INSTALL: begin
                    line_lo[set_base + way_sel] <= fill_buf[63:0];
                    line_hi[set_base + way_sel] <= fill_buf[127:64];
                    tagv_mem[set_base + way_sel] <= {req_tag, 1'b1};
                    st <= S_IDLE;
                end

                default: st <= S_IDLE;
            endcase
        end
    end
end

endmodule
