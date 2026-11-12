module EMreg (
    input clk,
    input reset,
    input en,
    input clr,

    input [31:0]    E_IR,
    input [31:0]    E_RD2,
    input [31:0]    E_AO,
    input [31:0]    E_A3,
    input [31:0]    E_pc8,
    input [41:0]    E_tag,

    output reg [31:0]    M_IR,
    output reg [31:0]    M_RD2,
    output reg [31:0]    M_AO,
    output reg [31:0]    M_A3,
    output reg [31:0]    M_pc8,
    output reg [41:0]    M_tag
);

always @(posedge clk) begin
    if (reset | clr) begin
        M_IR <= 32'h0000_0000;
        M_RD2 <= 32'h0000_0000;
        M_AO <= 32'h0000_0000;
        M_A3 <= 32'h0000_0000;
        M_pc8 <= 32'h0000_0000;
        M_tag <= 42'd0;
    end
    else begin
        if (en) begin
            M_IR <= E_IR;
            M_RD2 <= E_RD2;
            M_AO <= E_AO;
            M_A3 <= E_A3;
            M_pc8 <= E_pc8;
            M_tag <= E_tag;
        end
    end
end

endmodule