//-----------------------------------------------------------------
//                    Xilinx Simulation Models
//                              V0.1
//                     github.com/ultraembedded
//                          Copyright 2020
//
//                       License: MIT
//-----------------------------------------------------------------

// Simple behavioral model for ODDR primitive
module ODDR #(
    parameter DDR_CLK_EDGE = "SAME_EDGE",
    parameter INIT = 1'b0,
    parameter SRTYPE = "ASYNC"
) (
    input  C,   // Clock
    input  CE,  // Clock enable
    input  D1,  // Data input 1
    input  D2,  // Data input 2
    output Q,   // Data output
    input  R,   // Reset
    input  S    // Set
);

reg q_reg;

always @(posedge C or posedge R or posedge S)
begin
    if (R)
        q_reg <= 1'b0;
    else if (S)
        q_reg <= 1'b1;
    else if (CE)
        q_reg <= D1;
end

always @(negedge C or posedge R or posedge S)
begin
    if (R)
        q_reg <= 1'b0;
    else if (S)
        q_reg <= 1'b1;
    else if (CE)
        q_reg <= D2;
end

assign Q = q_reg;

endmodule