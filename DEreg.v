module DEreg (
    input clk,
    input reset,
    input en,
    input clr,

    input [31:0]    D_IR,
    input [31:0]    D_E32,
    input [31:0]    D_RD1,
    input [31:0]    D_RD2,
    input [31:0]    D_A3,
    input [31:0]    D_pc8,
    input [41:0]    D_tag,

    output reg [31:0]    E_IR,
    output reg [31:0]    E_E32,
    output reg [31:0]    E_RD1,
    output reg [31:0]    E_RD2,
    output reg [31:0]    E_A3,
    output reg [31:0]    E_pc8,
    output reg [41:0]    E_tag
);

always @(posedge clk) begin
    if (reset | clr) begin
        E_IR <= 32'h0000_0000;
        E_E32 <= 32'h0000_0000;
        E_RD1 <= 32'h0000_0000;
        E_RD2 <= 32'h0000_0000;
        E_A3 <= 32'h0000_0000;
        E_pc8 <= 32'h0000_0000;
        E_tag <= 42'd0;
    end
    else begin
        if (en) begin
            E_IR <= D_IR;
            E_E32 <= D_E32;
            E_RD1 <= D_RD1;
            E_RD2 <= D_RD2;
            E_A3 <= D_A3;
            E_pc8 <= D_pc8;
            E_tag <= D_tag;
        end
    end
end

endmodule