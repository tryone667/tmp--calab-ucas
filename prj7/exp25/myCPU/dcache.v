// ============================================================================
//  dcache.v -- exp25 数据 Cache（写回/写分配，VIPT，16 B 行）
// ----------------------------------------------------------------------------
//  * 2 way × 256 组 × 16 B = 8 KB，tag 20 / index 8 / offset 4
//  * VIPT：index/word 用虚拟地址（CPU 给的 vaddr），tag 和读内存用物理地址
//  * 写回（write-back）+ 写分配（write-allocate），每路一个 dirty 位
//  * 替换：优先空路，否则 LRU（每 set 1 位，记录上次使用后的另一路）
//  * 缺失：先把脏的 victim 写回（4 个单字写），再按 4 个单字读回新行；
//          收齐后整行装入，再把请求的 word 返回
//  * non-cacheable（DA 模式 / MAT != 01）：先写回并作废同地址脏行，再访问内存
//  * 复位后 256 拍清 tag/V/D，清完才接受请求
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


// Each way has one synchronous read and one byte-enabled write port.
// Data need not be cleared: a line is observable only with a valid tag.
localparam [2:0] IDLE=0, LOOKUP=1, WB=2, REFILL=3, INSTALL=4, BYPASS=5, RESP=6;
reg [2:0] state;
reg [8:0] init_count;
wire ready = init_count[8];
reg [20:0] tags0 [0:255], tags1 [0:255]; // {tag, valid}
reg dirty0 [0:255], dirty1 [0:255], lru [0:255];
reg [127:0] data0 [0:255], data1 [0:255];
reg [127:0] line0, line1;

reg [31:0] pa, wd;
reg [7:0] idx;
reg [1:0] size, op, beat;
reg [3:0] strb;
reg wr, bypass, maintenance, index_way, way, hit_resp;
reg [127:0] fill;
reg [31:0] response;
reg waiting;
wire accept = ready && state==IDLE && (cacop_valid || cpu_req);
wire [7:0] in_idx = cacop_valid ? cacop_vaddr[11:4] : cpu_vaddr[11:4];
wire [7:0] lookup_idx = state==IDLE ? in_idx : idx;
wire [20:0] tag0 = tags0[lookup_idx], tag1 = tags1[lookup_idx];
wire [19:0] lookup_tag = state==IDLE ? cpu_paddr[31:12] : pa[31:12];
wire hit0 = tag0[0] && tag0[20:1]==lookup_tag;
wire hit1 = tag1[0] && tag1[20:1]==lookup_tag;
wire hit = hit0 || hit1;
wire victim = !tag1[0] || (tag0[0] && lru[idx]);
wire selected = (maintenance && op!=2) ? index_way :
                (maintenance || bypass) ? hit1 : victim;
wire [20:0] old_tag = selected ? tag1 : tag0;
wire old_dirty = old_tag[0] && (selected ? dirty1[idx] : dirty0[idx]);
wire [127:0] old_line = way ? line1 : line0;
wire [1:0] word_idx = pa[3:2]; // page offset is unchanged by translation
wire [31:0] hit_word = old_line[word_idx*32 +: 32];

assign cpu_addr_ok = accept && !cacop_valid;
assign cpu_data_ok = state==RESP;
assign cpu_rdata = hit_resp ? hit_word : response;

wire install = state==INSTALL;
wire store_hit = state==RESP && hit_resp && wr;
wire [15:0] byte_mask = {12'd0,strb} << {word_idx,2'b00};
wire [15:0] enables = install ? 16'hffff : (store_hit ? byte_mask : 16'd0);
integer b;
always @(posedge clk) begin
    if (accept) begin
        line0 <= data0[in_idx];
        line1 <= data1[in_idx];
    end
    for (b=0; b<16; b=b+1) begin
        if (enables[b] && !way)
            data0[idx][8*b +: 8] <= (wr && byte_mask[b]) ? wd[8*(b%4) +: 8] : fill[8*b +: 8];
        if (enables[b] && way)
            data1[idx][8*b +: 8] <= (wr && byte_mask[b]) ? wd[8*(b%4) +: 8] : fill[8*b +: 8];
    end
end

// A bypass or maintenance operation invalidates the line on lookup.
// Data and the old physical tag are retained until all four B responses.
wire invalidate = state==LOOKUP && ((maintenance && (op!=2 || hit)) ||
                                   (bypass && hit));
wire [7:0] write_idx = ready ? idx : init_count[7:0];
wire [20:0] new_tag = (ready && install) ? {pa[31:12],1'b1} : 21'd0;
always @(posedge clk) begin
    if (!ready || (invalidate && !selected) || (install && !way))
        tags0[write_idx] <= new_tag;
    if (!ready || (invalidate && selected) || (install && way))
        tags1[write_idx] <= new_tag;
    if (!ready || (invalidate && !selected) || ((install || store_hit) && !way))
        dirty0[write_idx] <= ready && wr && (install || store_hit);
    if (!ready || (invalidate && selected) || ((install || store_hit) && way))
        dirty1[write_idx] <= ready && wr && (install || store_hit);
    if (!ready || install || (state==RESP && hit_resp))
        lru[write_idx] <= ready && !way;
end

task start_bypass;
    begin
        mem_req <= 1;
        mem_wr <= wr;
        mem_addr <= pa;
        mem_size <= size;
        mem_wdata <= wd;
        mem_wstrb <= wr ? strb : 0;
        state <= BYPASS;
    end
endtask
task start_fill;
    begin
        mem_req <= 1;
        mem_wr <= 0;
        mem_size <= 2;
        mem_addr <= {pa[31:4],4'b0};
        mem_wstrb <= 0;
        beat <= 0;
        state <= REFILL;
    end
endtask
wire [1:0] next_beat = beat + 2'd1;
always @(posedge clk) begin
    if (!resetn) begin
        state <= IDLE;
        init_count <= 0;
        waiting <= 0;
        mem_req <= 0;
        mem_wr <= 0;
        mem_size <= 0;
        mem_wstrb <= 0;
        mem_addr <= 0;
        mem_wdata <= 0;
        cacop_done <= 0;
        hit_resp <= 0;
        response <= 0;
    end else if (!ready) begin
        init_count <= init_count + 1'b1;
    end else begin
        cacop_done <= 0;
        if (mem_req && mem_addr_ok) begin
            mem_req <= 0;
            waiting <= 1;
        end
        if (waiting && mem_data_ok) waiting <= 0;
        case (state)
            IDLE: if (accept) begin
                idx <= in_idx;
                pa <= cacop_valid ? cacop_paddr : cpu_paddr;
                maintenance <= cacop_valid;
                index_way <= cacop_vaddr[0];
                op <= cacop_op;
                bypass <= !cacop_valid && !cpu_cacheable;
                wr <= cpu_wr;
                wd <= cpu_wdata;
                size <= cpu_size;
                strb <= cpu_wstrb;
                hit_resp <= 0;
                if (!cacop_valid && cpu_cacheable && hit) begin
                    hit_resp <= 1;
                    way <= hit1;
                    state <= RESP;
                end else state <= LOOKUP;
            end
            LOOKUP: begin
                way <= selected;
                if (maintenance && (op==0 || (op==2 && !hit))) begin
                    cacop_done <= 1;
                    state <= IDLE;
                end else if (old_dirty && (!bypass || hit)) begin
                    beat <= 0;
                    mem_req <= 1;
                    mem_wr <= 1;
                    mem_size <= 2;
                    mem_wstrb <= 4'hf;
                    mem_addr <= {old_tag[20:1],idx,4'b0};
                    mem_wdata <= selected ? line1[31:0] : line0[31:0];
                    state <= WB;
                end else if (maintenance) begin
                    cacop_done <= 1;
                    state <= IDLE;
                end else if (bypass) start_bypass;
                else start_fill;
            end
            WB: if (waiting && mem_data_ok) begin
                if (beat!=3) begin
                    beat <= next_beat;
                    mem_addr[3:2] <= next_beat;
                    mem_wdata <= old_line[next_beat*32 +: 32];
                    mem_req <= 1;
                end else if (maintenance) begin
                    cacop_done <= 1;
                    state <= IDLE;
                end else if (bypass) start_bypass;
                else start_fill;
            end
            REFILL: if (waiting && mem_data_ok) begin
                fill[beat*32 +: 32] <= mem_rdata;
                if (beat==3) state <= INSTALL;
                else begin
                    beat <= next_beat;
                    mem_addr[3:2] <= next_beat;
                    mem_req <= 1;
                end
            end
            INSTALL: begin
                response <= fill[word_idx*32 +: 32];
                state <= RESP;
            end
            BYPASS: if (waiting && mem_data_ok) begin
                response <= mem_rdata;
                state <= RESP;
            end
            RESP: state <= IDLE;
            default: state <= IDLE;
        endcase
    end
end
endmodule
