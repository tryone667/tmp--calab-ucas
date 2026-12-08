// sim-only passthrough model of the Xilinx clk_pll (no MMCM in simulation)
`timescale 1ns/1ps
module clk_pll(
    input  wire clk_in1,
    output wire clk_out1
);
assign clk_out1 = clk_in1;
endmodule