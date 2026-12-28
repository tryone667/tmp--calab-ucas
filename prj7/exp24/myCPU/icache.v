// ============================================================================
//  icache.v -- exp21 指令 Cache（只读，VIPT，64 B 行 + 突发整行填充）
// ----------------------------------------------------------------------------
//  * VIPT：index/offset 用虚拟地址（fetch 的 npc），tag 用物理地址（TLB 翻译后的 fetch_paddr）
//    index 位 [11:6] 全部落在页内（页内 offset 12 位），所以同一物理页不会出现不同 set 的同义项
//  * 2 way × 64 组 × 64 B（8 KB），tag 20 / index 6 / offset 6
//    一行 = 16 个 word，顺序取指 miss 率进一步降到 1/16
//  * 命中 1 拍返回（接收拍就对 CPU 地址做 tag 比较，下一拍 data_ok）
//  * 缺失时一次「整行突发读」（16 拍数据，ARLEN=15）
//  * 复位后 128 拍硬件初始化，清 tag 和 valid
// ============================================================================
`timescale 1ns/1ps

module icache(
    input  wire        clk,
    input  wire        resetn,

    // ---- CPU 侧（取指引擎）----------------------------------------------
    input  wire        cpu_req,
    input  wire [31:0] cpu_vaddr,   // 虚拟地址：index/offset（VI）
    input  wire [31:0] cpu_paddr,   // 物理地址：tag/内存读（PT）
    output wire        cpu_addr_ok,
    output wire        cpu_data_ok,
    output wire [31:0] cpu_rdata,

    // ---- 访存侧（整行突发读）--------------------------------------------
    output reg         mem_req,
    output reg         mem_line,      // 1 = 整行突发读
    output reg  [31:0] mem_addr,
    input  wire        mem_addr_ok,
    input  wire        mem_data_ok,   // 每个数据拍给一次
    input  wire [31:0] mem_rdata,

    // ---- CACOP 维护（来自 CPU） -----------------------------------------
    input  wire        cacop_valid,
    input  wire [1:0]  cacop_op,      // 0=store tag, 1=index inv, 2=hit inv
    input  wire [31:0] cacop_vaddr,
    input  wire [31:0] cacop_paddr,
    output reg         cacop_done
);

localparam WAYS    = 2;
localparam WAYW    = 1;
localparam LINE_W  = 512;             // 64 B = 16 word
localparam WPB     = 16;              // words per line
localparam WW      = 4;               // log2(WPB)
localparam SETS    = 64;
localparam ENTRIES = SETS * WAYS;
localparam [9:0] INIT_LAST = ENTRIES - 1;

localparam [2:0] S_IDLE      = 3'd0;
localparam [2:0] S_HIT       = 3'd1;
localparam [2:0] S_FILL_REQ  = 3'd2;
localparam [2:0] S_FILL_WAIT = 3'd3;
localparam [2:0] S_INSTALL   = 3'd4;

// ---------------------------------------------------------------------------
// 存储
// ---------------------------------------------------------------------------
reg [20:0]       tagv_mem [0:ENTRIES-1];   // {tag, V}
reg [LINE_W-1:0] line_mem [0:ENTRIES-1];

integer init_i;
initial begin
    for (init_i = 0; init_i < ENTRIES; init_i = init_i + 1) begin
        tagv_mem[init_i] = 21'b0;
        line_mem[init_i] = {LINE_W{1'b0}};
    end
end

// ---------------------------------------------------------------------------
// 状态
// ---------------------------------------------------------------------------
reg [2:0]  st;
reg [31:0] req_vaddr;
reg [31:0] line_base;
reg [31:0] req_paddr;
reg [1:0]  way_sel;
reg [WW-1:0] word_sel;
reg [WW-1:0] beat;
reg [LINE_W-1:0] fill_buf;

reg [9:0]  init_ptr;
reg        init_done;

reg  [15:0] lfsr;
wire        lfsr_fb = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];

wire [5:0]  req_index = req_vaddr[11:6];
wire [19:0] req_tag   = req_paddr[31:12];
wire [WW-1:0] req_word = req_vaddr[5:2];
wire [6:0]  set_base  = {req_index, {WAYW{1'b0}}};

// ---------------------------------------------------------------------------
// 查找 / 替换
// ---------------------------------------------------------------------------
function hit_ok(input [6:0] base, input [19:0] t);
    integer k;
    begin
        hit_ok = 1'b0;
        for (k = 0; k < WAYS; k = k + 1)
            if (tagv_mem[base + k][0] && (tagv_mem[base + k][20:1] == t))
                hit_ok = 1'b1;
    end
endfunction

function [1:0] hit_way_of(input [6:0] base, input [19:0] t);
    integer k;
    begin
        hit_way_of = 2'd0;
        for (k = 0; k < WAYS; k = k + 1)
            if (tagv_mem[base + k][0] && (tagv_mem[base + k][20:1] == t))
                hit_way_of = k[1:0];
    end
endfunction

function [1:0] victim_sel(input [6:0] base);
    integer k;
    begin
        victim_sel = lfsr[0] ? 2'd1 : 2'd0;
        for (k = 0; k < WAYS; k = k + 1)
            if (!tagv_mem[base + k][0])
                victim_sel = k[1:0];
    end
endfunction

// ---------------------------------------------------------------------------
// 输出
// ---------------------------------------------------------------------------
assign cpu_addr_ok = init_done && (st == S_IDLE) && cpu_req;
assign cpu_data_ok = (st == S_HIT) || (st == S_INSTALL);
assign cpu_rdata   = (st == S_INSTALL) ? fill_buf[word_sel*32 +: 32]
                                       : ((st == S_HIT) ? line_mem[set_base + way_sel][word_sel*32 +: 32]
                                                        : 32'b0);

// ---------------------------------------------------------------------------
// 主状态机
// ---------------------------------------------------------------------------
always @(posedge clk) begin
    if (!resetn) begin
        st         <= S_IDLE;
        req_vaddr  <= 32'b0;
        req_paddr  <= 32'b0;
        line_base  <= 32'b0;
        way_sel    <= 2'd0;
        word_sel   <= {WW{1'b0}};
        beat       <= {WW{1'b0}};
        fill_buf   <= {LINE_W{1'b0}};
        init_ptr   <= 10'b0;
        init_done  <= 1'b0;
        lfsr       <= 16'hACE1;
        mem_req    <= 1'b0;
        mem_line   <= 1'b0;
        mem_addr   <= 32'b0;
        cacop_done <= 1'b0;
    end
    else begin
        lfsr <= {lfsr[14:0], lfsr_fb};
        cacop_done <= 1'b0;

        if (!init_done) begin
            tagv_mem[init_ptr] <= 21'b0;
            init_ptr           <= init_ptr + 10'd1;
            if (init_ptr == INIT_LAST)
                init_done <= 1'b1;
        end
        else begin
            case (st)
                // 接收请求：直接对 CPU 地址判命中，下一拍即可返回数据
                S_IDLE: begin
                    mem_req  <= 1'b0;
                    mem_line <= 1'b0;
                    if (cpu_req) begin
                        req_vaddr <= cpu_vaddr;
                        req_paddr <= cpu_paddr;
                        word_sel <= cpu_vaddr[5:2];
                        if (hit_ok({cpu_vaddr[11:6], {WAYW{1'b0}}}, cpu_paddr[31:12])) begin
                            way_sel <= hit_way_of({cpu_vaddr[11:6], {WAYW{1'b0}}}, cpu_paddr[31:12]);
                            st      <= S_HIT;
                        end
                        else begin
                            way_sel   <= victim_sel({cpu_vaddr[11:6], {WAYW{1'b0}}});
                            line_base <= {cpu_paddr[31:6], 6'b0};
                            beat      <= {WW{1'b0}};
                            st        <= S_FILL_REQ;
                        end
                    end
                end

                S_HIT: begin
                    st <= S_IDLE;
                end

                // 发一次整行突发读（AR，len=15）
                S_FILL_REQ: begin
                    mem_req  <= 1'b1;
                    mem_line <= 1'b1;
                    mem_addr <= line_base;
                    if (mem_addr_ok) begin
                        mem_req  <= 1'b0;
                        mem_line <= 1'b0;
                        beat     <= {WW{1'b0}};
                        st       <= S_FILL_WAIT;
                    end
                end

                // 收 16 拍数据
                S_FILL_WAIT: begin
                    if (mem_data_ok) begin
                        fill_buf[beat*32 +: 32] <= mem_rdata;
                        if (beat == WPB - 1)
                            st <= S_INSTALL;
                        else
                            beat <= beat + 1'b1;
                    end
                end

                S_INSTALL: begin
                    line_mem[set_base + way_sel] <= fill_buf;
                    tagv_mem[set_base + way_sel] <= {req_tag, 1'b1};
                    st <= S_IDLE;
                end

                default: st <= S_IDLE;
            endcase

            // CACOP 维护：
            //   op0/op1 按 index 作废（本实现按 index [11:6] 同时作废两路）；
            //   op2 按物理 tag 命中作废
            if (cacop_valid && (st == S_IDLE)) begin
                if (cacop_op == 2'b10) begin
                    if (tagv_mem[{cacop_vaddr[11:6], 1'b0}][0] &&
                        (tagv_mem[{cacop_vaddr[11:6], 1'b0}][20:1] == cacop_paddr[31:12]))
                        tagv_mem[{cacop_vaddr[11:6], 1'b0}] <= 21'b0;
                    if (tagv_mem[{cacop_vaddr[11:6], 1'b1}][0] &&
                        (tagv_mem[{cacop_vaddr[11:6], 1'b1}][20:1] == cacop_paddr[31:12]))
                        tagv_mem[{cacop_vaddr[11:6], 1'b1}] <= 21'b0;
                end
                else begin
                    tagv_mem[{cacop_vaddr[11:6], 1'b0}] <= 21'b0;
                    tagv_mem[{cacop_vaddr[11:6], 1'b1}] <= 21'b0;
                end
                cacop_done <= 1'b1;
            end
        end
    end
end

endmodule