// cache.v - 4-way set-associative write-back / write-allocate cache for exp20.
// 256 sets (index[7:0]), 4 ways, 16-byte line (offset[3:0]), tag[19:0].
// - CPU side: 1-cycle "valid" request (op=0 read / op=1 write of one 32-bit
//   word), accepted with addr_ok, completed in order with a single data_ok
//   pulse (rdata valid for reads).
// - Memory side: line refill = 4-beat read burst (rd_req/rd_rdy/ret_valid/
//   ret_last/ret_data); dirty-line write-back = single 128-bit wr_req
//   (wr_addr/wr_data/wr_rdy).  Requests are processed strictly serially.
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
// storage: SETS x WAYS, 16B line, entry = way * SETS + set
localparam SETS = 256;
localparam WAYS = 4;

reg [19:0]  tag_mem  [0:SETS*WAYS-1];
reg [127:0] data_mem [0:SETS*WAYS-1];
reg         valid_mem[0:SETS*WAYS-1];
reg         dirty_mem[0:SETS*WAYS-1];
reg [1:0]   repl_mem [0:SETS-1];   // round-robin victim pointer per set

integer init_i;
initial begin
    for (init_i = 0; init_i < SETS*WAYS; init_i = init_i + 1) begin
        tag_mem[init_i]   = 20'b0;
        data_mem[init_i]  = 128'b0;
        valid_mem[init_i] = 1'b0;
        dirty_mem[init_i] = 1'b0;
    end
    for (init_i = 0; init_i < SETS; init_i = init_i + 1)
        repl_mem[init_i] = 2'b0;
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
reg [127:0] line_buf;

wire [9:0] entry_base = {req_index, 2'b00};   // set base entry

// combinational tag search on latched request
reg [1:0]  hit_way;
reg        hit_found;
integer w;
always @(*) begin
    hit_way   = 2'd0;
    hit_found = 1'b0;
    for (w = 0; w < WAYS; w = w + 1) begin
        if (valid_mem[entry_base + w] && (tag_mem[entry_base + w] == req_tag)) begin
            hit_way   = w[1:0];
            hit_found = 1'b1;
        end
    end
end

// victim: first invalid way, else round-robin pointer
reg [1:0] victim_way;
always @(*) begin
    victim_way = repl_mem[req_index];
    for (w = 0; w < WAYS; w = w + 1) begin
        if (!valid_mem[entry_base + w])
            victim_way = w[1:0];
    end
end

function [31:0] line_word(input [127:0] line, input [1:0] wsel);
begin
    line_word = line[wsel*32 +: 32];
end
endfunction

function [127:0] merge_word(input [127:0] line, input [1:0] wsel,
                            input [3:0] wstrb_in, input [31:0] wdata_in);
begin
    merge_word = line;
    if (wstrb_in[0]) merge_word[wsel*32 +: 8]   = wdata_in[7:0];
    if (wstrb_in[1]) merge_word[wsel*32 + 8 +: 8]  = wdata_in[15:8];
    if (wstrb_in[2]) merge_word[wsel*32 + 16 +: 8] = wdata_in[23:16];
    if (wstrb_in[3]) merge_word[wsel*32 + 24 +: 8] = wdata_in[31:24];
end
endfunction

wire [1:0] word_sel = req_offset[3:2];

assign addr_ok = (st == S_IDLE) && valid;
wire do_ok = (st == S_HIT) || (st == S_DONE);
assign data_ok = do_ok;

wire [31:0] hit_rdata = line_word(data_mem[entry_base + hit_way], word_sel);
assign rdata = (st == S_DONE) ? line_word(line_buf, word_sel) : hit_rdata;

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
        rd_req     <= 1'b0;
        rd_type    <= 3'b0;
        rd_addr    <= 32'b0;
        wr_req     <= 1'b0;
        wr_type    <= 3'b0;
        wr_addr    <= 32'b0;
        wr_wstrb   <= 4'b0;
        wr_data    <= 128'b0;
    end
    else begin
        rd_req <= 1'b0;
        wr_req <= 1'b0;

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
                if (hit_found) begin
                    way_q <= hit_way;
                    st    <= S_HIT;
                end
                else begin
                    way_q <= victim_way;
                    if (valid_mem[entry_base + victim_way] &&
                        dirty_mem[entry_base + victim_way])
                        st <= S_EVICT_REQ;
                    else
                        st <= S_REFILL_REQ;
                end
            end

            // ---- hit: apply write / deliver read ----
            S_HIT: begin
                if (req_op) begin
                    data_mem[entry_base + way_q] <=
                        merge_word(data_mem[entry_base + way_q], word_sel,
                                   req_wstrb, req_wdata);
                    dirty_mem[entry_base + way_q] <= 1'b1;
                end
                st <= S_IDLE;
            end

            // ---- evict dirty victim (single 128-bit write-back) ----
            S_EVICT_REQ: begin
                if (wr_rdy) begin
                    wr_req   <= 1'b1;
                    wr_type  <= 3'b0;
                    wr_addr  <= {tag_mem[entry_base + way_q], req_index, 4'b0};
                    wr_wstrb <= 4'b1111;
                    wr_data  <= data_mem[entry_base + way_q];
                    st       <= S_EVICT_WAIT;
                end
            end
            S_EVICT_WAIT: begin
                if (wr_rdy) st <= S_REFILL_REQ;
            end

            // ---- refill: 4-beat read ----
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
                    if (beat_q == 2'd3) begin
                        line_buf[beat_q*32 +: 32] <= ret_data;
                        st <= S_DONE;
                    end
                    else begin
                        line_buf[beat_q*32 +: 32] <= ret_data;
                        beat_q <= beat_q + 2'b01;
                    end
                end
            end

            // ---- miss completed: install line, merge write, respond ----
            S_DONE: begin
                if (req_op) begin
                    data_mem[entry_base + way_q] <=
                        merge_word(line_buf, word_sel, req_wstrb, req_wdata);
                    dirty_mem[entry_base + way_q] <= 1'b1;
                end
                else begin
                    data_mem[entry_base + way_q] <= line_buf;
                    dirty_mem[entry_base + way_q] <= 1'b0;
                end
                tag_mem[entry_base + way_q]   <= req_tag;
                valid_mem[entry_base + way_q] <= 1'b1;
                repl_mem[req_index] <= way_q + 2'b01;
                st <= S_IDLE;
            end

            default: st <= S_IDLE;
        endcase
    end
end

endmodule