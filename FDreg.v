`include "constants.vh"
`include "decode.vh"

module FDreg (
    input clk,
    input reset,
    input en,
    input clr,

    input [31:0]    F_IR,
    input [31:0]    F_pc4,
    input [31:0]    F_pc8,
    input [`PRMS_LEN - 1:0]		F_reg_promise,
    input [`PRMS_LEN - 1:0]		F_cp0_promise,
	input [`EINF_LEN - 1:0]		F_excinfo,
	input [31:0]	slot_pc,

    output reg [31:0]   D_IR,
    output reg [31:0]   D_pc4,
    output reg [31:0]   D_pc8,
    output reg [`PRMS_LEN - 1:0]	D_reg_promise,
    output reg [`PRMS_LEN - 1:0]	D_cp0_promise,
	output reg [`EINF_LEN - 1:0]	D_excinfo
);

`DECODE_EXCINFO(D_excinfo)

always @(posedge clk) begin
    if (reset | clr) begin
        D_IR <= 32'h0000_0000;
        D_reg_promise <= `PRMS_LEN'd0;
        D_cp0_promise <= `PRMS_LEN'd0;
		if(reset) begin
			D_pc4 <= 32'd0;
			D_pc8 <= 32'd0;
			D_excinfo <= `EINF_LEN'd0;
		end
		else begin
			D_pc4 <= slot_pc + 32'd4;
			D_pc8 <= slot_pc + 32'd8;
			D_excinfo <= {1'b0, 32'b0, slot_pc};
		end
    end
    else begin
        if (en) begin
            D_IR <= F_IR;
            D_pc4 <= F_pc4;
            D_pc8 <= F_pc8;
            D_reg_promise <= F_reg_promise;
            D_cp0_promise <= F_cp0_promise;
			D_excinfo <= F_excinfo;
        end
    end
end

endmodule