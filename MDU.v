`include "constants.vh"
`include "decode.vh"

module MDU (
    input           start,
    input           clk,
    input           reset,
    input [31:0]    E_IR,
    input [31:0]    A,
    input [31:0]    B,
	input 			reqs,

    output reg [31:0]   LO,
    output reg [31:0]   HI,
    output              buzy
);

reg wLO, wHI;
reg [31:0] remLO, remHI;

reg [31:0] state;
wire [31:0] next_state;

`DECODE_INSTRUCTIONS(E_IR)

wire [63:0] sign_product;
wire [31:0] sign_quotient, sign_remainder;
assign sign_product     = $signed(A) * $signed(B);
assign sign_quotient    = $signed(A) / $signed(B);
assign sign_remainder   = $signed(A) % $signed(B);

// next state logic:
assign next_state = (
    |state  ? 
		state - 32'd1 : 
	reqs	?
		32'd0 :
    ~start  ? 32'd0 : (
        |{ins_mult, ins_multu}  ? 32'd5 :
        |{ins_div, ins_divu}    ? 32'd10:
        32'd0
    )
);

// leave and enter logic
always @(posedge clk) begin
    if (reset) begin
        state <= 32'd0;
        {wHI, wLO} <= 2'b00;
        {remHI, remLO} <= 64'd0;
        HI <= 32'd0;
        LO <= 32'd0;
    end
    else begin
        state <= next_state;
        if (state != next_state) begin
            if (state == 32'd0) begin
                {wHI, wLO}      <= (
                    cla_mudv    ? 2'b11:
                    2'b00
                );
                {remHI, remLO}  <= (
                    ins_mult    ? sign_product  :
                    ins_multu   ? A * B         :
                    ins_div     ? {sign_remainder, sign_quotient} :
                    ins_divu    ? {A % B, A / B}    :
                    64'hffff_ffff_ffff_ffff
                );
            end
            if (next_state == 32'd0) begin
                if (wHI) HI <= remHI;
                if (wLO) LO <= remLO;
            end
        end
        else begin
            if (state == 32'd0 && ~reqs) begin
                if (ins_mtlo) LO <= A;
                if (ins_mthi) HI <= A;
            end
        end
    end
end

assign buzy = |state;

endmodule