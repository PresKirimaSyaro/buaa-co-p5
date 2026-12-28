`include "constants.vh"
`include "decode.vh"

module MCtrl (
    input [31:0]    IR,
    input [31:0]    M_RD2,
    input [31:0]    M_AO,
    input [31:0]    M_V29,
    input [31:0]    M_pc8,
    input [31:0]    m_data_rdata,

    output [31:0]   DM_DR,
    output [31:0]   m_data_addr,
    output [31:0]   m_data_wdata,
    output [3:0]    m_data_byteen
);

`DECODE_INSTRUCTIONS(IR)

function [31:0] ext8(input [7:0] in, input sign);
begin
    ext8 = {
        {24{in[7] & sign}},
        in
    };
end
endfunction
function [31:0] ext16(input [15:0] in, input sign);
begin
    ext16 = {
        {16{in[15] & sign}},
        in
    };
end
endfunction

wire [1:0] ba;  // byte address
assign ba = M_AO[1:0];
wire [4:0] half_st, byte_st;
assign half_st = {ba[1], 4'b0};
assign byte_st = {ba, 3'b0};

assign DM_DR = (
    ins_lw  ? m_data_rdata :
    ins_lh  ? ext16(m_data_rdata[half_st+: 16], 1) :
    ins_lb  ? ext8(m_data_rdata[byte_st+: 8], 1) :
    ins_lhu ? ext16(m_data_rdata[half_st+: 16], 0) :
    ins_lbu ? ext8(m_data_rdata[byte_st+: 8], 0) :
    32'b0
);
assign m_data_addr  = (
    ins_jap ? 
        M_V29 :
        M_AO
);
assign m_data_wdata = (
    ins_sw  ? 
        M_RD2 :
    ins_sh  ?
        {2{M_RD2[0+: 16]}} :
    ins_sb  ?
        {4{M_RD2[0+: 8]}} :
    ins_jap ?
        M_pc8 :
    // default:
        M_RD2
);
assign m_data_byteen = (
    ins_sw  ?
        4'b1111 :
    ins_sh  ?
        4'b0011 << {ba[1], 1'b0}:
    ins_sb  ?
        4'b0001 << ba   :
    ins_jap ?
        4'b1111 :
    // default:
        4'b0000
);


endmodule