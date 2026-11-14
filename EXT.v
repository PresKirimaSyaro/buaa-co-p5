`include "constants.vh"
`include "decode.vh"

module EXT (
    input [15:0]    imm16,
    input           sign,
    output [31:0]   E32
);
assign E32 = {
    {16{sign & imm16[15]}},
    imm16
};
endmodule