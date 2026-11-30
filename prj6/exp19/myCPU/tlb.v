// Dual-port fully associative LoongArch TLB: paired 4KB / 4MB pages.
module tlb #(parameter TLBNUM=16)(
    input wire clk,
    input wire [18:0] s0_vppn,
    input wire s0_va_bit12,
    input wire [9:0] s0_asid,
    output wire s0_found,
    output wire [$clog2(TLBNUM)-1:0] s0_index,
    output wire [19:0] s0_ppn,
    output wire [5:0] s0_ps,
    output wire [1:0] s0_plv,
    output wire [1:0] s0_mat,
    output wire s0_d,
    output wire s0_v,
    input wire [18:0] s1_vppn,
    input wire s1_va_bit12,
    input wire [9:0] s1_asid,
    output wire s1_found,
    output wire [$clog2(TLBNUM)-1:0] s1_index,
    output wire [19:0] s1_ppn,
    output wire [5:0] s1_ps,
    output wire [1:0] s1_plv,
    output wire [1:0] s1_mat,
    output wire s1_d,
    output wire s1_v,
    input wire invtlb_valid,
    input wire [4:0] invtlb_op,
    input wire we,
    input wire [$clog2(TLBNUM)-1:0] w_index,
    input wire w_e,
    input wire [18:0] w_vppn,
    input wire [5:0] w_ps,
    input wire [9:0] w_asid,
    input wire w_g,
    input wire [19:0] w_ppn0,
    input wire [1:0] w_plv0,
    input wire [1:0] w_mat0,
    input wire w_d0,
    input wire w_v0,
    input wire [19:0] w_ppn1,
    input wire [1:0] w_plv1,
    input wire [1:0] w_mat1,
    input wire w_d1,
    input wire w_v1,
    input wire [$clog2(TLBNUM)-1:0] r_index,
    output wire r_e,
    output wire [18:0] r_vppn,
    output wire [5:0] r_ps,
    output wire [9:0] r_asid,
    output wire r_g,
    output wire [19:0] r_ppn0,
    output wire [1:0] r_plv0,
    output wire [1:0] r_mat0,
    output wire r_d0,
    output wire r_v0,
    output wire [19:0] r_ppn1,
    output wire [1:0] r_plv1,
    output wire [1:0] r_mat1,
    output wire r_d1,
    output wire r_v1
);
reg tlb_e [0:TLBNUM-1];
reg [18:0] tlb_vppn [0:TLBNUM-1];
reg [5:0] tlb_ps [0:TLBNUM-1];
reg [9:0] tlb_asid [0:TLBNUM-1];
reg tlb_g [0:TLBNUM-1];
reg [19:0] tlb_ppn0 [0:TLBNUM-1];
reg [1:0] tlb_plv0 [0:TLBNUM-1];
reg [1:0] tlb_mat0 [0:TLBNUM-1];
reg tlb_d0 [0:TLBNUM-1];
reg tlb_v0 [0:TLBNUM-1];
reg [19:0] tlb_ppn1 [0:TLBNUM-1];
reg [1:0] tlb_plv1 [0:TLBNUM-1];
reg [1:0] tlb_mat1 [0:TLBNUM-1];
reg tlb_d1 [0:TLBNUM-1];
reg tlb_v1 [0:TLBNUM-1];
wire [TLBNUM-1:0] match0, match1;
genvar g;
generate for(g=0;g<TLBNUM;g=g+1) begin: entries
assign match0[g] = tlb_e[g] && (tlb_g[g] || s0_asid==tlb_asid[g]) && s0_vppn[18:10]==tlb_vppn[g][18:10] && (tlb_ps[g]==6'd22 || s0_vppn[9:0]==tlb_vppn[g][9:0]);
assign match1[g] = tlb_e[g] && (tlb_g[g] || s1_asid==tlb_asid[g]) && s1_vppn[18:10]==tlb_vppn[g][18:10] && (tlb_ps[g]==6'd22 || s1_vppn[9:0]==tlb_vppn[g][9:0]);
wire va_match = s1_vppn[18:10]==tlb_vppn[g][18:10] && (tlb_ps[g]==6'd22 || s1_vppn[9:0]==tlb_vppn[g][9:0]);
wire asid_match = s1_asid==tlb_asid[g];
wire inv_match = (invtlb_op==0 || invtlb_op==1) || (invtlb_op==2 && tlb_g[g]) || (invtlb_op==3 && !tlb_g[g]) || (invtlb_op==4 && !tlb_g[g] && asid_match) || (invtlb_op==5 && !tlb_g[g] && asid_match && va_match) || (invtlb_op==6 && (tlb_g[g] || asid_match) && va_match);
always @(posedge clk) begin
 if(we && w_index==g) begin
  tlb_e[g] <= w_e;
  tlb_vppn[g] <= w_vppn;
  tlb_ps[g] <= w_ps==6'd22 ? 6'd22 : 6'd12;
  tlb_asid[g] <= w_asid;
  tlb_g[g] <= w_g;
  tlb_ppn0[g] <= w_ppn0;
  tlb_plv0[g] <= w_plv0;
  tlb_mat0[g] <= w_mat0;
  tlb_d0[g] <= w_d0;
  tlb_v0[g] <= w_v0;
  tlb_ppn1[g] <= w_ppn1;
  tlb_plv1[g] <= w_plv1;
  tlb_mat1[g] <= w_mat1;
  tlb_d1[g] <= w_d1;
  tlb_v1[g] <= w_v1;
 end else if(invtlb_valid && inv_match) tlb_e[g]<=1'b0;
end
end endgenerate
reg [$clog2(TLBNUM)-1:0] index0;
integer i0;
always @* begin
 index0=0;
 for(i0=TLBNUM-1;i0>=0;i0=i0-1) if(match0[i0]) index0=i0;
end
assign s0_found=|match0;
assign s0_index=index0;
wire odd0=tlb_ps[index0]==6'd22 ? s0_vppn[9] : s0_va_bit12;
assign s0_ps=tlb_ps[index0];
assign s0_ppn=odd0 ? tlb_ppn1[index0] : tlb_ppn0[index0];
assign s0_plv=odd0 ? tlb_plv1[index0] : tlb_plv0[index0];
assign s0_mat=odd0 ? tlb_mat1[index0] : tlb_mat0[index0];
assign s0_d=odd0 ? tlb_d1[index0] : tlb_d0[index0];
assign s0_v=odd0 ? tlb_v1[index0] : tlb_v0[index0];
reg [$clog2(TLBNUM)-1:0] index1;
integer i1;
always @* begin
 index1=0;
 for(i1=TLBNUM-1;i1>=0;i1=i1-1) if(match1[i1]) index1=i1;
end
assign s1_found=|match1;
assign s1_index=index1;
wire odd1=tlb_ps[index1]==6'd22 ? s1_vppn[9] : s1_va_bit12;
assign s1_ps=tlb_ps[index1];
assign s1_ppn=odd1 ? tlb_ppn1[index1] : tlb_ppn0[index1];
assign s1_plv=odd1 ? tlb_plv1[index1] : tlb_plv0[index1];
assign s1_mat=odd1 ? tlb_mat1[index1] : tlb_mat0[index1];
assign s1_d=odd1 ? tlb_d1[index1] : tlb_d0[index1];
assign s1_v=odd1 ? tlb_v1[index1] : tlb_v0[index1];
assign r_e=tlb_e[r_index];
assign r_vppn=tlb_vppn[r_index];
assign r_ps=tlb_ps[r_index];
assign r_asid=tlb_asid[r_index];
assign r_g=tlb_g[r_index];
assign r_ppn0=tlb_ppn0[r_index];
assign r_plv0=tlb_plv0[r_index];
assign r_mat0=tlb_mat0[r_index];
assign r_d0=tlb_d0[r_index];
assign r_v0=tlb_v0[r_index];
assign r_ppn1=tlb_ppn1[r_index];
assign r_plv1=tlb_plv1[r_index];
assign r_mat1=tlb_mat1[r_index];
assign r_d1=tlb_d1[r_index];
assign r_v1=tlb_v1[r_index];
endmodule
