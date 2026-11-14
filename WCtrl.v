`include "constants.vh"
`include "decode.vh"

module WCtrl (
    input [31:0]    IR,
    
    output          RF_WE,
    output [1:0]    MRFWD
);

`DECODE_INSTRUCTIONS(IR)

assign RF_WE = |{ins_add, ins_sub, ins_ori, ins_lw, ins_lui, ins_sll, ins_jal};
assign MRFWD = (
    |{ins_jal}  ? 2:
    |{ins_lw}   ? 1:
    0
);
endmodule