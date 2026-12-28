// ============================================================================
//  dcache.v -- exp22 数据 Cache（只读/写回写分配，VIPT，16 B 行）
// ----------------------------------------------------------------------------
//  * 2 way × 256 组 × 16 B = 8 KB，tag 20 / index 8 / offset 4
//  * VIPT：index/word 用虚拟地址（CPU 给的 vaddr），tag 和读内存用物理地址
//  * 写回（write-back）+ 写分配（write-allocate），每路一个 dirty 位
//  * 替换：优先空路，否则 LRU（每 set 1 位，记录上次使用后的另一路）
//  * 缺失：先把脏的 victim 写回（4 个单字写），再按 4 个单字读回新行；
//          收齐后整行装入，再把请求的 word 返回
//  * non-cacheable（DA 模式 / MAT != 01）：直接访问内存，不经过 cache
//  * 复位后 512 拍清 tag/V/D，清完才接受请求
// ============================================================================
`timescale 1ns/1ps

module dcache(
    input  wire        clk,
    input  wire        resetn,

    // ---- CPU 侧（EX 的 data_sram 握手）-----------------------------------
    input  wire        cpu_req,
    input  wire        cpu_wr,
    input  wire [1:0]  cpu_size,
    input  wire [3:0]  cpu_wstrb,
    input  wire [31:0] cpu_vaddr,      // 虚拟地址：index/word（VI）
    input  wire [31:0] cpu_paddr,      // 物理地址：tag/内存读（PT）
    input  wire [31:0] cpu_wdata,
    input  wire        cpu_cacheable,  // 本次访问是否可缓存
    output wire        cpu_addr_ok,
    output wire        cpu_data_ok,
    output wire [31:0] cpu_rdata,

    // ---- 访存侧（单字读/写）-----------------------------------------------
    output reg         mem_req,
    output reg         mem_wr,
    output reg  [1:0]  mem_size,
    output reg  [3:0]  mem_wstrb,
    output reg  [31:0] mem_addr,
    output reg  [31:0] mem_wdata,
    input  wire        mem_addr_ok,
    input  wire        mem_data_ok,
    input  wire [31:0] mem_rdata,

    // ---- CACOP 维护（来自 CPU） -----------------------------------------
    input  wire        cacop_valid,
    input  wire [1:0]  cacop_op,      // 0=store tag, 1=index inv+wb, 2=hit inv+wb
    input  wire [31:0] cacop_vaddr,
    input  wire [31:0] cacop_paddr,
    output reg         cacop_done
);

localparam WAYS    = 2;
localparam WAYW    = 1;
localparam SETS    = 256;
localparam ENTRIES = SETS * WAYS;
localparam [9:0] INIT_LAST = ENTRIES - 1;

localparam [2:0] S_IDLE    = 3'd0;
localparam [2:0] S_LOOKUP  = 3'd1;
localparam [2:0] S_WB      = 3'd2;
localparam [2:0] S_REFILL  = 3'd3;
localparam [2:0] S_INSTALL = 3'd4;
localparam [2:0] S_BYP     = 3'd5;
localparam [2:0] S_RESP    = 3'd6;

// ---------------------------------------------------------------------------
// 存储
// ---------------------------------------------------------------------------
reg [20:0]  tagv_mem [0:ENTRIES-1];   // {tag, V}
reg [127:0] line_mem [0:ENTRIES-1];   // 4 words
reg         dirty_mem[0:ENTRIES-1];
reg         lru_mem  [0:SETS-1];      // 下次替换的 way（0/1）

integer init_i;
initial begin
    for (init_i = 0; init_i < ENTRIES; init_i = init_i + 1) begin
        tagv_mem[init_i]  = 21'b0;
        line_mem[init_i]  = 128'b0;
        dirty_mem[init_i] = 1'b0;
    end
    for (init_i = 0; init_i < SETS; init_i = init_i + 1)
        lru_mem[init_i] = 1'b0;
end

// ---------------------------------------------------------------------------
// 状态
// ---------------------------------------------------------------------------
reg [2:0]  st;
reg [31:0] req_vaddr;
reg [31:0] req_paddr;
reg        req_wr;
reg [1:0]  req_size;
reg [3:0]  req_wstrb;
reg [31:0] req_wdata;
reg        req_cacheable;
reg [31:0] resp_data;
reg [1:0]  way_sel;
reg [19:0] wb_tag;
reg [1:0]  beat;
reg        mem_phase;      // 0 = 请求阶段（等 addr_ok），1 = 等 data_ok
reg        wb_for_bypass; // 正在为不可缓存访问做一致性写回
reg        wb_for_cacop;  // 正在为 CACOP 写回脏行
reg [127:0] refill_buf;

reg [9:0]  init_ptr;
reg        init_done;

wire [7:0]  req_index = req_vaddr[11:4];
wire [19:0] req_tag   = req_paddr[31:12];
wire [1:0]  req_word  = req_vaddr[3:2];
wire [8:0]  set_base  = {req_index, {WAYW{1'b0}}};

// ---------------------------------------------------------------------------
// 查找 / 替换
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

function [1:0] victim_sel(input [8:0] base, input lru);
    begin
        victim_sel = lru ? 2'd1 : 2'd0;
        if (!tagv_mem[base][0])       victim_sel = 2'd0;
        else if (!tagv_mem[base + 1][0]) victim_sel = 2'd1;
    end
endfunction

function [31:0] merge_word(input [31:0] old, input [31:0] wd, input [3:0] strb);
    integer i;
    begin
        merge_word = old;
        for (i = 0; i < 4; i = i + 1)
            if (strb[i]) merge_word[i*8 +: 8] = wd[i*8 +: 8];
    end
endfunction

function [127:0] merge_line(input [127:0] ln, input [1:0] w, input [31:0] wd, input [3:0] strb);
    begin
        merge_line = ln;
        merge_line[w*32 +: 32] = merge_word(ln[w*32 +: 32], wd, strb);
    end
endfunction

// ---------------------------------------------------------------------------
// 输出
// ---------------------------------------------------------------------------
assign cpu_addr_ok = init_done && (st == S_IDLE) && cpu_req;
assign cpu_data_ok = (st == S_RESP);
assign cpu_rdata   = resp_data;

// ---------------------------------------------------------------------------
// 主状态机
// ---------------------------------------------------------------------------
always @(posedge clk) begin
    if (!resetn) begin
        st            <= S_IDLE;
        req_vaddr     <= 32'b0;
        req_paddr     <= 32'b0;
        req_wr        <= 1'b0;
        req_size      <= 2'b0;
        req_wstrb     <= 4'b0;
        req_wdata     <= 32'b0;
        req_cacheable <= 1'b0;
        resp_data     <= 32'b0;
        way_sel       <= 2'd0;
        wb_tag        <= 20'b0;
        beat          <= 2'd0;
        mem_phase     <= 1'b0;
        wb_for_bypass <= 1'b0;
        wb_for_cacop  <= 1'b0;
        cacop_done    <= 1'b0;
        refill_buf    <= 128'b0;
        init_ptr      <= 10'b0;
        init_done     <= 1'b0;
        mem_req       <= 1'b0;
        mem_wr        <= 1'b0;
        mem_size      <= 2'b0;
        mem_wstrb     <= 4'b0;
        mem_addr      <= 32'b0;
        mem_wdata     <= 32'b0;
    end
    else begin
        cacop_done <= 1'b0;
        if (!init_done) begin
            tagv_mem[init_ptr]  <= 21'b0;
            dirty_mem[init_ptr] <= 1'b0;
            init_ptr            <= init_ptr + 10'd1;
            if (init_ptr == INIT_LAST)
                init_done <= 1'b1;
        end
        else begin
            case (st)
                S_IDLE: begin
                    mem_req <= 1'b0;
                    if (cacop_valid) begin
                        req_vaddr <= cacop_vaddr;
                        req_paddr <= cacop_paddr;
                        if (cacop_op == 2'b10) begin
                            // hit invalidate / writeback: 按物理 tag 命中
                            if (hit_ok({cacop_vaddr[11:4], 1'b0}, cacop_paddr[31:12])) begin
                                way_sel <= hit_way_of({cacop_vaddr[11:4], 1'b0}, cacop_paddr[31:12]);
                                if (dirty_mem[{cacop_vaddr[11:4], 1'b0} + hit_way_of({cacop_vaddr[11:4], 1'b0}, cacop_paddr[31:12])]) begin
                                    wb_for_cacop <= 1'b1;
                                    wb_tag    <= tagv_mem[{cacop_vaddr[11:4], 1'b0} + hit_way_of({cacop_vaddr[11:4], 1'b0}, cacop_paddr[31:12])][20:1];
                                    mem_req   <= 1'b1;
                                    mem_wr    <= 1'b1;
                                    mem_size  <= 2'd2;
                                    mem_wstrb <= 4'b1111;
                                    mem_addr  <= {tagv_mem[{cacop_vaddr[11:4], 1'b0} + hit_way_of({cacop_vaddr[11:4], 1'b0}, cacop_paddr[31:12])][20:1],
                                                  cacop_vaddr[11:4], 2'd0, 2'b00};
                                    mem_wdata <= line_mem[{cacop_vaddr[11:4], 1'b0} + hit_way_of({cacop_vaddr[11:4], 1'b0}, cacop_paddr[31:12])][31:0];
                                    mem_phase <= 1'b0;
                                    beat      <= 2'd0;
                                    st        <= S_WB;
                                end
                                else begin
                                    tagv_mem[{cacop_vaddr[11:4], 1'b0} + hit_way_of({cacop_vaddr[11:4], 1'b0}, cacop_paddr[31:12])] <= 21'b0;
                                    dirty_mem[{cacop_vaddr[11:4], 1'b0} + hit_way_of({cacop_vaddr[11:4], 1'b0}, cacop_paddr[31:12])] <= 1'b0;
                                    cacop_done <= 1'b1;
                                end
                            end
                            else begin
                                cacop_done <= 1'b1;   // 未命中，无事可做
                            end
                        end
                        else begin
                            // op0/op1：按 index/way 直接选取（way = VA[0], index = VA[11:4]）
                            if (cacop_op == 2'b00) begin
                                tagv_mem[{cacop_vaddr[11:4], cacop_vaddr[0]}]  <= 21'b0;
                                dirty_mem[{cacop_vaddr[11:4], cacop_vaddr[0]}] <= 1'b0;
                                cacop_done <= 1'b1;
                            end
                            else begin
                                if (tagv_mem[{cacop_vaddr[11:4], cacop_vaddr[0]}][0] &&
                                    dirty_mem[{cacop_vaddr[11:4], cacop_vaddr[0]}]) begin
                                    way_sel   <= {1'b0, cacop_vaddr[0]};
                                    wb_for_cacop <= 1'b1;
                                    wb_tag    <= tagv_mem[{cacop_vaddr[11:4], cacop_vaddr[0]}][20:1];
                                    mem_req   <= 1'b1;
                                    mem_wr    <= 1'b1;
                                    mem_size  <= 2'd2;
                                    mem_wstrb <= 4'b1111;
                                    mem_addr  <= {tagv_mem[{cacop_vaddr[11:4], cacop_vaddr[0]}][20:1],
                                                  cacop_vaddr[11:4], 2'd0, 2'b00};
                                    mem_wdata <= line_mem[{cacop_vaddr[11:4], cacop_vaddr[0]}][31:0];
                                    mem_phase <= 1'b0;
                                    beat      <= 2'd0;
                                    st        <= S_WB;
                                end
                                else begin
                                    tagv_mem[{cacop_vaddr[11:4], cacop_vaddr[0]}]  <= 21'b0;
                                    dirty_mem[{cacop_vaddr[11:4], cacop_vaddr[0]}] <= 1'b0;
                                    cacop_done <= 1'b1;
                                end
                            end
                        end
                    end
                    else if (cpu_req) begin
                        req_vaddr     <= cpu_vaddr;
                        req_paddr     <= cpu_paddr;
                        req_wr        <= cpu_wr;
                        req_size      <= cpu_size;
                        req_wstrb     <= cpu_wstrb;
                        req_wdata     <= cpu_wdata;
                        req_cacheable <= cpu_cacheable;
                        // Resolve cacheable hits as the request is accepted.
                        // This removes the extra S_LOOKUP cycle from the hit path.
                        if (cpu_cacheable &&
                            hit_ok({cpu_vaddr[11:4], 1'b0}, cpu_paddr[31:12])) begin
                            way_sel <= hit_way_of({cpu_vaddr[11:4], 1'b0}, cpu_paddr[31:12]);
                            lru_mem[cpu_vaddr[11:4]] <=
                                ~hit_way_of({cpu_vaddr[11:4], 1'b0}, cpu_paddr[31:12]);
                            if (cpu_wr) begin
                                line_mem[{cpu_vaddr[11:4], 1'b0} +
                                         hit_way_of({cpu_vaddr[11:4], 1'b0}, cpu_paddr[31:12])]
                                    <= merge_line(
                                        line_mem[{cpu_vaddr[11:4], 1'b0} +
                                                 hit_way_of({cpu_vaddr[11:4], 1'b0}, cpu_paddr[31:12])],
                                        cpu_vaddr[3:2], cpu_wdata, cpu_wstrb);
                                dirty_mem[{cpu_vaddr[11:4], 1'b0} +
                                          hit_way_of({cpu_vaddr[11:4], 1'b0}, cpu_paddr[31:12])]
                                    <= 1'b1;
                                resp_data <= 32'b0;
                            end
                            else begin
                                resp_data <=
                                    line_mem[{cpu_vaddr[11:4], 1'b0} +
                                             hit_way_of({cpu_vaddr[11:4], 1'b0}, cpu_paddr[31:12])]
                                              [cpu_vaddr[3:2]*32 +: 32];
                            end
                            st <= S_RESP;
                        end
                        else begin
                            st <= S_LOOKUP;
                        end
                    end
                end

                S_LOOKUP: begin
                    if (!req_cacheable) begin
                        // 不可缓存：若命中 cache，先写回脏行并作废，保证内存是最新的
                        if (hit_ok(set_base, req_tag)) begin
                            way_sel <= hit_way_of(set_base, req_tag);
                            if (dirty_mem[set_base + hit_way_of(set_base, req_tag)]) begin
                                wb_for_bypass <= 1'b1;
                                wb_for_cacop  <= 1'b0;
                                wb_tag    <= tagv_mem[set_base + hit_way_of(set_base, req_tag)][20:1];
                                mem_req   <= 1'b1;
                                mem_wr    <= 1'b1;
                                mem_size  <= 2'd2;
                                mem_wstrb <= 4'b1111;
                                mem_addr  <= {tagv_mem[set_base + hit_way_of(set_base, req_tag)][20:1],
                                              req_index, 2'd0, 2'b00};
                                mem_wdata <= line_mem[set_base + hit_way_of(set_base, req_tag)][31:0];
                                mem_phase <= 1'b0;
                                beat      <= 2'd0;
                                st        <= S_WB;
                            end
                            else begin
                                tagv_mem[set_base + hit_way_of(set_base, req_tag)] <= 21'b0;
                                dirty_mem[set_base + hit_way_of(set_base, req_tag)] <= 1'b0;
                                mem_req   <= 1'b1;
                                mem_wr    <= req_wr;
                                mem_size  <= req_size;
                                mem_wstrb <= req_wr ? req_wstrb : 4'b0;
                                mem_addr  <= req_paddr;
                                mem_wdata <= req_wdata;
                                mem_phase <= 1'b0;
                                st        <= S_BYP;
                            end
                        end
                        else begin
                            mem_req   <= 1'b1;
                            mem_wr    <= req_wr;
                            mem_size  <= req_size;
                            mem_wstrb <= req_wr ? req_wstrb : 4'b0;
                            mem_addr  <= req_paddr;
                            mem_wdata <= req_wdata;
                            mem_phase <= 1'b0;
                            st        <= S_BYP;
                        end
                    end
                    else if (hit_ok(set_base, req_tag)) begin
                        way_sel         <= hit_way_of(set_base, req_tag);
                        lru_mem[req_index] <= ~hit_way_of(set_base, req_tag);
                        if (req_wr) begin
                            line_mem[set_base + hit_way_of(set_base, req_tag)]
                                <= merge_line(line_mem[set_base + hit_way_of(set_base, req_tag)],
                                              req_word, req_wdata, req_wstrb);
                            dirty_mem[set_base + hit_way_of(set_base, req_tag)] <= 1'b1;
                            resp_data <= 32'b0;
                        end
                        else begin
                            resp_data <= line_mem[set_base + hit_way_of(set_base, req_tag)][req_word*32 +: 32];
                        end
                        st <= S_RESP;
                    end
                    else begin
                        way_sel <= victim_sel(set_base, lru_mem[req_index]);
                        lru_mem[req_index] <= ~victim_sel(set_base, lru_mem[req_index]);
                        beat    <= 2'd0;
                        if (tagv_mem[set_base + victim_sel(set_base, lru_mem[req_index])][0] &&
                            dirty_mem[set_base + victim_sel(set_base, lru_mem[req_index])]) begin
                            // 先把脏的 victim 写回
                            wb_for_bypass <= 1'b0;
                            wb_for_cacop  <= 1'b0;
                            wb_tag    <= tagv_mem[set_base + victim_sel(set_base, lru_mem[req_index])][20:1];
                            mem_req   <= 1'b1;
                            mem_wr    <= 1'b1;
                            mem_size  <= 2'd2;
                            mem_wstrb <= 4'b1111;
                            mem_addr  <= {tagv_mem[set_base + victim_sel(set_base, lru_mem[req_index])][20:1],
                                          req_index, 2'd0, 2'b00};
                            mem_wdata <= line_mem[set_base + victim_sel(set_base, lru_mem[req_index])][31:0];
                            mem_phase <= 1'b0;
                            st        <= S_WB;
                        end
                        else begin
                            mem_req   <= 1'b1;
                            mem_wr    <= 1'b0;
                            mem_size  <= 2'd2;
                            mem_wstrb <= 4'b0;
                            mem_addr  <= {req_tag, req_index, 2'd0, 2'b00};
                            mem_wdata <= 32'b0;
                            mem_phase <= 1'b0;
                            st        <= S_REFILL;
                        end
                    end
                end

                // 写回 4 个 word（victim 或不可缓存访问命中的脏行）
                S_WB: begin
                    if (!mem_phase) begin
                        if (mem_addr_ok) begin
                            mem_req   <= 1'b0;
                            mem_phase <= 1'b1;
                        end
                    end
                    else if (mem_data_ok) begin
                        mem_phase <= 1'b0;
                        if (beat == 2'd3) begin
                            beat <= 2'd0;
                            if (wb_for_cacop) begin
                                tagv_mem[set_base + way_sel]  <= 21'b0;
                                dirty_mem[set_base + way_sel] <= 1'b0;
                                cacop_done <= 1'b1;
                                st <= S_IDLE;
                            end
                            else if (wb_for_bypass) begin
                                tagv_mem[set_base + way_sel]  <= 21'b0;
                                dirty_mem[set_base + way_sel] <= 1'b0;
                                mem_req   <= 1'b1;
                                mem_wr    <= req_wr;
                                mem_size  <= req_size;
                                mem_wstrb <= req_wr ? req_wstrb : 4'b0;
                                mem_addr  <= req_paddr;
                                mem_wdata <= req_wdata;
                                mem_phase <= 1'b0;
                                st        <= S_BYP;
                            end
                            else begin
                                mem_req   <= 1'b1;
                                mem_wr    <= 1'b0;
                                mem_size  <= 2'd2;
                                mem_wstrb <= 4'b0;
                                mem_addr  <= {req_tag, req_index, 2'd0, 2'b00};
                                st        <= S_REFILL;
                            end
                        end
                        else begin
                            beat      <= beat + 2'd1;
                            mem_req   <= 1'b1;
                            mem_addr  <= {wb_tag, req_index, beat + 2'd1, 2'b00};
                            mem_wdata <= line_mem[set_base + way_sel][(beat + 2'd1)*32 +: 32];
                        end
                    end
                end
                // 读回新行的 4 个 word
                S_REFILL: begin
                    if (!mem_phase) begin
                        if (mem_addr_ok) begin
                            mem_req   <= 1'b0;
                            mem_phase <= 1'b1;
                        end
                    end
                    else if (mem_data_ok) begin
                        refill_buf[beat*32 +: 32] <= mem_rdata;
                        mem_phase <= 1'b0;
                        if (beat == 2'd3) begin
                            st <= S_INSTALL;
                        end
                        else begin
                            beat      <= beat + 2'd1;
                            mem_req   <= 1'b1;
                            mem_addr  <= {req_tag, req_index, beat + 2'd1, 2'b00};
                        end
                    end
                end

                // 整行装入 + 返回数据
                S_INSTALL: begin
                    line_mem[set_base + way_sel]
                        <= req_wr ? merge_line(refill_buf, req_word, req_wdata, req_wstrb)
                                  : refill_buf;
                    tagv_mem[set_base + way_sel]  <= {req_tag, 1'b1};
                    dirty_mem[set_base + way_sel] <= req_wr;
                    resp_data <= req_wr ? 32'b0 : refill_buf[req_word*32 +: 32];
                    st        <= S_RESP;
                end

                // 不可缓存访问：一次单字读写
                S_BYP: begin
                    if (!mem_phase) begin
                        if (mem_addr_ok) begin
                            mem_req   <= 1'b0;
                            mem_phase <= 1'b1;
                        end
                    end
                    else if (mem_data_ok) begin
                        mem_phase <= 1'b0;
                        if (!req_wr) resp_data <= mem_rdata;
                        st <= S_RESP;
                    end
                end

                S_RESP: begin
                    st <= S_IDLE;
                end

                default: st <= S_IDLE;
            endcase
        end
    end
end

endmodule
