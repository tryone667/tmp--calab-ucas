`timescale 1ns/1ps
module cache_tb;
reg clk=0, resetn=0;
always #10 clk=~clk;
reg req=0,wr=0,cacheable=1,maint=0;
reg [31:0] addr=0,wd=0;
reg [3:0] mask=0;
reg [1:0] op=0;
wire accepted,done,maint_done,bus_req,bus_write;
wire [31:0] rd,bus_addr,bus_wd;
wire [1:0] bus_size;
wire [3:0] bus_mask;
reg [31:0] ram[0:4095];
reg [31:0] bus_rd=0;
integer delay=0,cycle=0,reads=0,writes=0,i;
wire ack=bus_req && delay==0 && cycle%3!=0;
dcache dut(
  .clk(clk),.resetn(resetn),.cpu_req(req),.cpu_wr(wr),.cpu_size(2'd2),
  .cpu_wstrb(mask),.cpu_vaddr(addr),.cpu_paddr(addr),.cpu_wdata(wd),
  .cpu_cacheable(cacheable),.cpu_addr_ok(accepted),.cpu_data_ok(done),
  .cpu_rdata(rd),.mem_req(bus_req),.mem_wr(bus_write),.mem_size(bus_size),
  .mem_addr(bus_addr),.mem_wstrb(bus_mask),.mem_wdata(bus_wd),
  .mem_addr_ok(ack),.mem_data_ok(delay==1),.mem_rdata(bus_rd),
  .cacop_valid(maint),.cacop_op(op),.cacop_vaddr(addr),.cacop_paddr(addr),
  .cacop_done(maint_done));
always @(posedge clk) begin
    cycle<=cycle+1;
    if (cycle>50000) $fatal(1,"timeout");
    if (delay!=0) delay<=delay-1;
    if (ack) begin
        delay<=2+cycle%5;
        if (bus_addr[31:14]!==0 || bus_size!==2) $fatal(1,"bus address/size");
        if (bus_write) begin
            writes<=writes+1;
            for(i=0;i<4;i=i+1)
                if(bus_mask[i]) ram[bus_addr[13:2]][i*8+:8]<=bus_wd[i*8+:8];
        end else begin
            bus_rd<=ram[bus_addr[13:2]];
            reads<=reads+1;
        end
    end
end
task access_word(input [31:0] a,input cached,input [3:0] be,input [31:0] val);
begin
    @(negedge clk);
    req=1;addr=a;cacheable=cached;wr=|be;mask=be;wd=val;
    @(posedge clk); while(!accepted) @(posedge clk);
    @(negedge clk);req=0;
    @(posedge clk); while(!done) @(posedge clk);
    if(!wr && rd!==val) $fatal(1,"addr=%h got=%h expected=%h",a,rd,val);
end
endtask
task flush(input [1:0] code,input [31:0] a);
begin
    @(negedge clk);maint=1;op=code;addr=a;
    @(negedge clk);maint=0;
    @(posedge clk);while(!maint_done) @(posedge clk);
end
endtask
integer j;
initial begin
    for(j=0;j<4096;j=j+1) ram[j]=32'h12340000+j;
    repeat(4) @(negedge clk);
    resetn=1;
    access_word(4,1,0,32'h12340001);
    access_word(4,1,4'b0010,32'haaaaaaaa);
    access_word(4,1,0,32'h1234aa01);
    if(reads!=4 || writes!=0) $fatal(1,"unexpected traffic on hit");
    access_word('h100c,1,4'b1100,32'hbeefbeef);
    access_word('h100c,1,0,32'hbeef0403);
    flush(2,'h2004);
    if(writes!=0) $fatal(1,"CACOP miss");
    access_word('h2000,1,0,32'h12340800);
    if(writes!=4 || ram[1]!==32'h1234aa01) $fatal(1,"dirty eviction");
    access_word('h100c,0,0,32'hbeef0403);
    if(writes!=8) $fatal(1,"bypass writeback");
    access_word('h100c,0,15,32'h55aa1234);
    access_word('h100c,1,0,32'h55aa1234);
    access_word('h100c,1,15,32'hcafebabe);
    flush(2,'h100c);
    if(writes!=13 || ram[1027]!==32'hcafebabe) $fatal(1,"hit writeback");
    access_word('h2000,1,15,32'h11223344);
    flush(1,'h2001);
    if(writes!=17 || ram[2048]!==32'h11223344) $fatal(1,"index writeback");
    access_word(0,1,15,32'h99887766);
    flush(0,1);
    access_word(0,1,0,32'h12340000);
    if(writes!=17) $fatal(1,"op0 must discard");
    $display("DCACHE PASS reads=%0d writes=%0d",reads,writes);
    $finish;
end
endmodule
