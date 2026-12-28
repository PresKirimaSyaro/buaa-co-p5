`include "constants.vh"
`include "decode.vh"

module MCtrl (
    input [31:0]    IR,
    input [31:0]    M_RD2,
    input [31:0]    M_AO,
    input [31:0]    M_pc8,
    input [31:0]    m_data_rdata,
	input			reset,

	input			req_int,

    output [31:0]   DM_DR,
    output [31:0]   m_data_addr,
    output [31:0]   m_data_wdata,
    output [3:0]    m_data_byteen,
	output [1:0]	m_data_readsize,
	output			mal_aligned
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
assign m_data_addr  = M_AO;
assign m_data_wdata = (
    ins_sw  ? 
        M_RD2 :
    ins_sh  ?
        {2{M_RD2[0+: 16]}} :
    ins_sb  ?
        {4{M_RD2[0+: 8]}} :
    // default:
        M_RD2
);
assign m_data_byteen = (
	reset		?
		4'b0000 :
	req_int		?
		4'b0000 :
	mal_aligned ?
		4'b0000 :
    ins_sw  ?
        4'b1111 :
    ins_sh  ?
        4'b0011 << {ba[1], 1'b0}:
    ins_sb  ?
        4'b0001 << ba   :
    // default:
        4'b0000
);
assign mal_aligned = (
	|{ins_lw, ins_sw} ?
		ba != 2'b00 :
	|{ins_lh, ins_lhu, ins_sh} ?
		ba[0] != 1'b0 :
	// default:
		1'b0
);

assign m_data_readsize = (
	ins_lw 				? 2'b11 :
	|{ins_lh, ins_lhu}	? 2'b10 :
	|{ins_lb, ins_lbu}	? 2'b01 :
	2'b00
);

endmodule