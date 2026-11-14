`include "constants.vh"
`include "decode.vh"

module MCtrl (
    input [31:0]    IR,
    
    output          DM_WE,
    output [1:0]    DM_Mod,
    output          DM_sign
);

`DECODE_INSTRUCTIONS(IR)

assign DM_WE = |{ins_sw};
assign DM_Mod = `dm_by_word;
assign DM_sign = 1'b0;
endmodule