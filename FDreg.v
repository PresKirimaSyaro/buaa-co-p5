module FDreg (
    input clk,
    input reset,
    input en,
    input clr,

    input [31:0]    F_IR,
    input [31:0]    F_pc4,
    input [31:0]    F_pc8,
    input [41:0]    F_tag,

    output reg [31:0]   D_IR,
    output reg [31:0]   D_pc4,
    output reg [31:0]   D_pc8,
    output reg [41:0]   D_tag
);

always @(posedge clk) begin
    if (reset | clr) begin
        D_IR <= 32'h0000_0000;
        D_pc4 <= 32'h0000_0000;
        D_pc8 <= 32'h0000_0000;
        D_tag <= 42'h0;
    end
    else begin
        if (en) begin
            D_IR <= F_IR;
            D_pc4 <= F_pc4;
            D_pc8 <= F_pc8;
            D_tag <= F_tag;
        end
    end
end

endmodule