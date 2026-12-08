// cache.v - exp20 Cache module (prj7), organised the way the prj7 lecture
// (prj7_CACHE设计实验.pdf, slides 4~8 / 14 / 15) describes it:
//   * 2-way set associative, 256 sets, 16 B line (tag 20b / index 8b / offset 4b)
//   * per way: one {tag, V} RAM (21 b), two 64 b data RAMs (words 0/1 and 2/3),
//     one 1 b Dirty RAM  -> lookup reads all ways' tag/V in parallel
//   * write-back + write-allocate, pseudo-random replacement (lecture: "初次设计
//     采用伪随机替换算法是最容易实现的替换策略"), evicted line parked in a
//     line-wide register, refill data collected in a line-wide MissFillBuffer
//   * hardware cache initialisation (lecture slide 15): after reset an init
//     sequence walks all {set, way} entries through the same tag/V + Dirty write
//     port used by refill and clears V/D, so a reset button behaves like a
//     fresh configuration (LA32R allows CACOP init; the lecture recommends HW)
//   * CPU side: 1-cycle valid/addr_ok handshake, data_ok pulse for both read
//     and write completion; memory side: 4-beat read refill, single 128 b
//     write-back
`timescale 1ns/1ps

module cache(
    input  wire        clk,
    input  wire        resetn,
    // cpu-side request
    input  wire        valid,
    input  wire        op,          // 1=write, 0=read
    input  wire [ 7:0] index,
    input  wire [19:0] tag,
    input  wire [ 3:0] offset,      // byte offset inside line
    input  wire [ 3:0] wstrb,
    input  wire [31:0] wdata,
    // cpu-side response
    output wire        addr_ok,
    output wire        data_ok,
    output wire [31:0] rdata,
    // memory read (refill)
    output reg         rd_req,
    output reg  [ 2:0] rd_type,
    output reg  [31:0] rd_addr,
    input  wire        rd_rdy,
    input  wire        ret_valid,
    input  wire        ret_last,
    input  wire [31:0] ret_data,
    // memory write (write-back)
    output reg         wr_req,
    output reg  [ 2:0] wr_type,
    output reg  [31:0] wr_addr,
    output reg  [ 3:0] wr_wstrb,
    output reg  [127:0] wr_data,
    input  wire        wr_rdy
);

// ------------------------------------------------------------------
// storage: entry = {set, way}
localparam SETS = 256;
localparam WAYS = 2;
localparam ENTRIES = SETS * WAYS;

reg [20:0] tagv_mem  [0:ENTRIES-1];   // {tag[19:0], V}
reg [63:0] data_lo   [0:ENTRIES-1];   // words 0,1 of the line
reg [63:0] data_hi   [0:ENTRIES-1];   // words 2,3 of the line
reg        dirty_mem [0:ENTRIES-1];

integer init_i;
initial begin
    for (init_i = 0; init_i < ENTRIES; init_i = init_i + 1) begin
        tagv_mem[init_i]  = 21'b0;
        data_lo[init_i]   = 64'b0;
        data_hi[init_i]   = 64'b0;
        dirty_mem[init_i] = 1'b0;
    end
end

// ------------------------------------------------------------------
// request latch & FSM
localparam S_IDLE       = 4'd0;
localparam S_LOOKUP     = 4'd1;
localparam S_HIT        = 4'd2;
localparam S_EVICT_REQ  = 4'd3;
localparam S_EVICT_WAIT = 4'd4;
localparam S_REFILL_REQ = 4'd5;
localparam S_REFILL     = 4'd6;
localparam S_DONE       = 4'd7;

reg [3:0]  st;
reg        req_op;
reg [7:0]  req_index;
reg [19:0] req_tag;
reg [3:0]  req_offset;
reg [3:0]  req_wstrb;
reg [31:0] req_wdata;
reg [1:0]  way_q;
reg [1:0]  beat_q;
reg [127:0] line_buf;      // MissFillBuffer
reg [127:0] evict_buf;     // whole replaced line, read out in one shot

// hardware init (slide 15): clear V/D of every entry through the refill write port
reg [9:0]  init_cnt;
reg        init_done;
wire [9:0] init_last = ENTRIES[9:0] - 10'd1;

wire [8:0] entry_base = {req_index, 1'b0};      // set base entry (WAYS=2)

// pseudo-random replacement (slide 14): 16-bit LFSR, one bit picks the victim
reg  [15:0] lfsr;
wire        lfsr_fb = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];

// lookup / replacement helpers: functions are evaluated where they are called,
// so they always see the current tag/V RAM contents
function [1:0] hit_way_of(input [8:0] base, input [19:0] t);
    integer k;
    begin
        hit_way_of = 2'd0;
        for (k = 0; k < WAYS; k = k + 1)
            if (tagv_mem[base + k][0] && (tagv_mem[base + k][20:1] == t))
                hit_way_of = k[1:0];
    end
endfunction

function hit_ok(input [8:0] base, input [19:0] t);
    integer k;
    begin
        hit_ok = 1'b0;
        for (k = 0; k < WAYS; k = k + 1)
            if (tagv_mem[base + k][0] && (tagv_mem[base + k][20:1] == t))
                hit_ok = 1'b1;
    end
endfunction

// victim: invalid way first, otherwise pseudo-random (lfsr[0])
function [1:0] victim_sel(input [8:0] base);
    integer k;
    begin
        victim_sel = lfsr[0] ? 2'd1 : 2'd0;
        for (k = 0; k < WAYS; k = k + 1)
            if (!tagv_mem[base + k][0])
                victim_sel = k[1:0];
    end
endfunction

// word select inside the line: offset[3:2] = word, offset[3] = which 64 b RAM
wire [1:0] word_sel = req_offset[3:2];
wire       half_sel = req_offset[3];
wire [63:0] hit_pair = half_sel ? data_hi[entry_base + way_q] : data_lo[entry_base + way_q];
wire [31:0] hit_word = req_offset[2] ? hit_pair[63:32] : hit_pair[31:0];

function [31:0] merge_word(input [31:0] word, input [3:0] strb, input [31:0] data_in);
begin
    merge_word = word;
    if (strb[0]) merge_word[7:0]   = data_in[7:0];
    if (strb[1]) merge_word[15:8]  = data_in[15:8];
    if (strb[2]) merge_word[23:16] = data_in[23:16];
    if (strb[3]) merge_word[31:24] = data_in[31:24];
end
endfunction

function [127:0] merge_line(input [127:0] line, input [1:0] wsel,
                            input [3:0] strb, input [31:0] data_in);
begin
    merge_line = line;
    merge_line[wsel*32 +: 32] = merge_word(line[wsel*32 +: 32], strb, data_in);
end
endfunction

function [63:0] merge_pair(input [63:0] pair, input sel32,
                           input [3:0] strb, input [31:0] data_in);
begin
    merge_pair = sel32 ? {merge_word(pair[63:32], strb, data_in), pair[31:0]}
                       : {pair[63:32], merge_word(pair[31:0], strb, data_in)};
end
endfunction

assign addr_ok = init_done && (st == S_IDLE) && valid;
wire [127:0] new_line = req_op ? merge_line(line_buf, word_sel, req_wstrb, req_wdata)
                               : line_buf;
wire do_ok = (st == S_HIT) || (st == S_DONE);
assign data_ok = do_ok;
assign rdata = (st == S_DONE) ? line_buf[word_sel*32 +: 32]
                              : (st == S_HIT ? hit_word : 32'b0);

always @(posedge clk) begin
    if (!resetn) begin
        st         <= S_IDLE;
        req_op     <= 1'b0;
        req_index  <= 8'b0;
        req_tag    <= 20'b0;
        req_offset <= 4'b0;
        req_wstrb  <= 4'b0;
        req_wdata  <= 32'b0;
        way_q      <= 2'b0;
        beat_q     <= 2'b0;
        line_buf   <= 128'b0;
        evict_buf  <= 128'b0;
        rd_req     <= 1'b0;
        rd_type    <= 3'b0;
        rd_addr    <= 32'b0;
        wr_req     <= 1'b0;
        wr_type    <= 3'b0;
        wr_addr    <= 32'b0;
        wr_wstrb   <= 4'b0;
        wr_data    <= 128'b0;
        init_cnt   <= 10'b0;
        init_done  <= 1'b0;
        lfsr       <= 16'hACE1;
    end
    else begin
        rd_req <= 1'b0;
        wr_req <= 1'b0;
        lfsr   <= {lfsr[14:0], lfsr_fb};

        if (!init_done) begin
            // hardware init: walk every entry through the refill tag/V+D write port
            tagv_mem[init_cnt]  <= 21'b0;
            dirty_mem[init_cnt] <= 1'b0;
            if (init_cnt == init_last)
                init_done <= 1'b1;
            init_cnt <= init_cnt + 10'd1;
        end
        else begin
            case (st)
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

                S_LOOKUP: begin
                    if (hit_ok(entry_base, req_tag)) begin
                        way_q <= hit_way_of(entry_base, req_tag);
                        st    <= S_HIT;
                    end
                    else begin
                        way_q <= victim_sel(entry_base);
                        if (tagv_mem[entry_base + victim_sel(entry_base)][0] &&
                            dirty_mem[entry_base + victim_sel(entry_base)]) begin
                            // read the whole replaced line in one shot (slide 14)
                            evict_buf <= {data_hi[entry_base + victim_sel(entry_base)],
                                          data_lo[entry_base + victim_sel(entry_base)]};
                            st        <= S_EVICT_REQ;
                        end
                        else
                            st <= S_REFILL_REQ;
                    end
                end

                // ---- hit: write the hit way's word / deliver the read word ----
                S_HIT: begin
                    if (req_op) begin
                        if (half_sel)
                            data_hi[entry_base + way_q] <= merge_pair(hit_pair, req_offset[2], req_wstrb, req_wdata);
                        else
                            data_lo[entry_base + way_q] <= merge_pair(hit_pair, req_offset[2], req_wstrb, req_wdata);
                        dirty_mem[entry_base + way_q] <= 1'b1;
                    end
                    st <= S_IDLE;
                end

                // ---- evict the dirty victim (whole line write-back) ----
                S_EVICT_REQ: begin
                    if (wr_rdy) begin
                        wr_req   <= 1'b1;
                        wr_type  <= 3'b0;
                        wr_addr  <= {tagv_mem[entry_base + way_q][20:1], req_index, 4'b0};
                        wr_wstrb <= 4'b1111;
                        wr_data  <= evict_buf;
                        st       <= S_EVICT_WAIT;
                    end
                end
                S_EVICT_WAIT: begin
                    if (wr_rdy) st <= S_REFILL_REQ;
                end

                // ---- refill: 4-beat burst into the MissFillBuffer ----
                S_REFILL_REQ: begin
                    if (rd_rdy) begin
                        rd_req  <= 1'b1;
                        rd_type <= 3'b0;
                        rd_addr <= {req_tag, req_index, 4'b0};
                        beat_q  <= 2'b0;
                        st      <= S_REFILL;
                    end
                end
                S_REFILL: begin
                    if (ret_valid) begin
                        line_buf[beat_q*32 +: 32] <= ret_data;
                        if (beat_q == 2'd3)
                            st <= S_DONE;
                        else
                            beat_q <= beat_q + 2'b01;
                    end
                end

                // ---- install the line: merge store data, set V/D ----
                S_DONE: begin
                    line_buf <= new_line;
                    data_lo[entry_base + way_q] <= new_line[63:0];
                    data_hi[entry_base + way_q] <= new_line[127:64];
                    dirty_mem[entry_base + way_q] <= req_op;
                    tagv_mem[entry_base + way_q] <= {req_tag, 1'b1};
                    st <= S_IDLE;
                end

                default: st <= S_IDLE;
            endcase
        end
    end
end

endmodule
