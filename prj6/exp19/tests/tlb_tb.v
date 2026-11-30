`timescale 1ns/1ps
module tlb_tb;
localparam TLBNUM=16;
reg  clk;
reg [18:0] s0_vppn;
reg  s0_va_bit12;
reg [9:0] s0_asid;
wire  s0_found;
wire [$clog2(TLBNUM)-1:0] s0_index;
wire [19:0] s0_ppn;
wire [5:0] s0_ps;
wire [1:0] s0_plv;
wire [1:0] s0_mat;
wire  s0_d;
wire  s0_v;
reg [18:0] s1_vppn;
reg  s1_va_bit12;
reg [9:0] s1_asid;
wire  s1_found;
wire [$clog2(TLBNUM)-1:0] s1_index;
wire [19:0] s1_ppn;
wire [5:0] s1_ps;
wire [1:0] s1_plv;
wire [1:0] s1_mat;
wire  s1_d;
wire  s1_v;
reg  invtlb_valid;
reg [4:0] invtlb_op;
reg  we;
reg [$clog2(TLBNUM)-1:0] w_index;
reg  w_e;
reg [18:0] w_vppn;
reg [5:0] w_ps;
reg [9:0] w_asid;
reg  w_g;
reg [19:0] w_ppn0;
reg [1:0] w_plv0;
reg [1:0] w_mat0;
reg  w_d0;
reg  w_v0;
reg [19:0] w_ppn1;
reg [1:0] w_plv1;
reg [1:0] w_mat1;
reg  w_d1;
reg  w_v1;
reg [$clog2(TLBNUM)-1:0] r_index;
wire  r_e;
wire [18:0] r_vppn;
wire [5:0] r_ps;
wire [9:0] r_asid;
wire  r_g;
wire [19:0] r_ppn0;
wire [1:0] r_plv0;
wire [1:0] r_mat0;
wire  r_d0;
wire  r_v0;
wire [19:0] r_ppn1;
wire [1:0] r_plv1;
wire [1:0] r_mat1;
wire  r_d1;
wire  r_v1;
tlb dut(
.clk(clk),
.s0_vppn(s0_vppn),
.s0_va_bit12(s0_va_bit12),
.s0_asid(s0_asid),
.s0_found(s0_found),
.s0_index(s0_index),
.s0_ppn(s0_ppn),
.s0_ps(s0_ps),
.s0_plv(s0_plv),
.s0_mat(s0_mat),
.s0_d(s0_d),
.s0_v(s0_v),
.s1_vppn(s1_vppn),
.s1_va_bit12(s1_va_bit12),
.s1_asid(s1_asid),
.s1_found(s1_found),
.s1_index(s1_index),
.s1_ppn(s1_ppn),
.s1_ps(s1_ps),
.s1_plv(s1_plv),
.s1_mat(s1_mat),
.s1_d(s1_d),
.s1_v(s1_v),
.invtlb_valid(invtlb_valid),
.invtlb_op(invtlb_op),
.we(we),
.w_index(w_index),
.w_e(w_e),
.w_vppn(w_vppn),
.w_ps(w_ps),
.w_asid(w_asid),
.w_g(w_g),
.w_ppn0(w_ppn0),
.w_plv0(w_plv0),
.w_mat0(w_mat0),
.w_d0(w_d0),
.w_v0(w_v0),
.w_ppn1(w_ppn1),
.w_plv1(w_plv1),
.w_mat1(w_mat1),
.w_d1(w_d1),
.w_v1(w_v1),
.r_index(r_index),
.r_e(r_e),
.r_vppn(r_vppn),
.r_ps(r_ps),
.r_asid(r_asid),
.r_g(r_g),
.r_ppn0(r_ppn0),
.r_plv0(r_plv0),
.r_mat0(r_mat0),
.r_d0(r_d0),
.r_v0(r_v0),
.r_ppn1(r_ppn1),
.r_plv1(r_plv1),
.r_mat1(r_mat1),
.r_d1(r_d1),
.r_v1(r_v1)
);
always #5 clk=~clk;
integer checks=0;
integer i,op;
task check;
 input ok;
 input [511:0] msg;
 begin
  checks=checks+1;
  if(ok!==1'b1) $fatal(1,"TLB check %0d failed: %0s",checks,msg);
 end
endtask
task write_entry;
 input [3:0] idx;
 input [18:0] vpn;
 input [9:0] asid;
 input glob;
 input [5:0] ps;
 begin
  @(negedge clk); we=1; w_index=idx; w_vppn=vpn; w_asid=asid; w_g=glob; w_ps=ps;
  @(negedge clk); we=0;
 end
endtask
task invalidate;
 input [4:0] opcode;
 begin
  @(negedge clk); invtlb_valid=1; invtlb_op=opcode;
  @(negedge clk); invtlb_valid=0; #1;
 end
endtask
task query;
 input [18:0] vpn;
 input [9:0] asid;
 input bit12;
 begin
  s0_vppn=vpn;s0_asid=asid;s0_va_bit12=bit12; #1;
 end
endtask
initial begin
 clk=0;
 s0_vppn=0;
 s0_va_bit12=0;
 s0_asid=0;
 s1_vppn=0;
 s1_va_bit12=0;
 s1_asid=0;
 invtlb_valid=0;
 invtlb_op=0;
 we=0;
 w_index=0;
 w_e=0;
 w_vppn=0;
 w_ps=0;
 w_asid=0;
 w_g=0;
 w_ppn0=0;
 w_plv0=0;
 w_mat0=0;
 w_d0=0;
 w_v0=0;
 w_ppn1=0;
 w_plv1=0;
 w_mat1=0;
 w_d1=0;
 w_v1=0;
 r_index=0;
 w_e=1; w_ppn0=20'h12345; w_ppn1=20'habcde;
 w_plv0=0;w_plv1=3;w_mat0=1;w_mat1=2;w_d0=0;w_d1=1;w_v0=1;w_v1=0;
 invalidate(0);
 query(19'h01000,10'h012,0); check(!s0_found,"empty TLB misses");
 for(i=0;i<16;i=i+1) begin
  write_entry(i,19'h01000+i,10'h012,0,12);
  r_index=i; #1;
  check({r_e,r_vppn,r_ps,r_asid,r_g}=={1'b1,19'h01000+i[18:0],6'd12,10'h012,1'b0},"indexed read tag");
  check({r_ppn0,r_ppn1,r_plv0,r_plv1,r_mat0,r_mat1,r_d0,r_d1,r_v0,r_v1}==
        {20'h12345,20'habcde,2'd0,2'd3,2'd1,2'd2,1'b0,1'b1,1'b1,1'b0},"indexed read payload");
  query(19'h01000+i,10'h012,0);
  check(s0_found && s0_index==i && s0_ppn==20'h12345 && s0_v && !s0_d && s0_plv==0 && s0_mat==1 && s0_ps==12,"4KB even translation");
  s1_vppn=19'h01000+i;s1_asid=10'h012;s1_va_bit12=1; #1;
  check(s1_found && s1_index==i && s1_ppn==20'habcde && !s1_v && s1_d && s1_plv==3 && s1_mat==2,"parallel odd translation, V does not suppress found");
 end
 query(19'h01000,10'h013,0);check(!s0_found,"different ASID misses");
 // Every invalidation starts from the same five entries. Expected survivors
 // are explicit architectural cases, including a different ASID and a global.
 for(op=0;op<=7;op=op+1) begin
  invalidate(0);
  write_entry(0,19'h01000,10'h012,0,12);
  write_entry(1,19'h01000,10'h013,0,12);
  write_entry(2,19'h01000,10'h014,1,12);
  write_entry(3,19'h02000,10'h012,0,12);
  write_entry(4,19'h02000,10'h014,1,12);
  s1_vppn=19'h01000;s1_asid=10'h012;
  invalidate(op);
  r_index=0;#1;check(r_e==((op==2 || op==7)?1'b1:1'b0),"INVTLB local same ASID same VA");
  r_index=1;#1;check(r_e==((op>=4)?1'b1:op==2),"INVTLB local different ASID");
  r_index=2;#1;check(r_e==((op==3 || op==4 || op==5 || op==7)?1'b1:1'b0),"INVTLB global same VA");
  r_index=3;#1;check(r_e==((op==2 || op>=5)?1'b1:1'b0),"INVTLB local different VA");
  r_index=4;#1;check(r_e==((op>=3)?1'b1:1'b0),"INVTLB global different VA");
 end
 invalidate(0);
 write_entry(15,19'h15400,10'h012,1,22);
 query(19'h155ff,10'h3ff,0);
 check(s0_found && s0_index==15 && s0_ps==22 && s0_ppn==20'h12345,"4MB ignores lower VPN and global ignores ASID");
 query(19'h157ff,10'h3ff,0);
 check(s0_found && s0_ppn==20'habcde,"4MB odd selected by VA bit22");
 query(19'h15800,10'h012,0);check(!s0_found,"outside 4MB pair misses");
 s1_vppn=19'h155ff;s1_asid=10'h3ff;invalidate(6);
 query(19'h15400,10'h012,0);check(!s0_found,"INVTLB large page VA matching");
 write_entry(0,19'h01234,0,0,12);
 @(negedge clk);w_e=0;we=1;w_index=0;
 @(negedge clk);we=0;
 query(19'h01234,0,0);check(!s0_found,"disabled entry does not match");
 $display("TLB UNIT PASS: %0d checks",checks); $finish;
end
initial begin #100000; $fatal(1,"TLB unit timeout"); end
endmodule
