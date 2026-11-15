`include "constants.vh"
`include "decode.vh"

module STALL (
    input [31:0] IR,
    input [`PRMS_LEN - 1:0] E_promise,
    input [`PRMS_LEN - 1:0] M_promise,
    input [`PRMS_LEN - 1:0] W_promise,

    output stall
);

function check(input [4:0] r, input [4:0] t, input [3*`PRMS_LEN - 1:0] promises);
reg d1, d2, d3;
reg [4:0] lag1, lag2, lag3;
reg [31:0] tar1, tar2, tar3;
reg [`PRMS_LEN - 1:0] ep, mp, wp;
begin
    {ep, mp, wp} = promises;
    {lag1, tar1} = ep[32+:37];
    {lag2, tar2} = mp[32+:37];
    {lag3, tar3} = wp[32+:37];

    d1 = r != 0 && tar1[r];
    d2 = r != 0 && tar2[r] && &{~tar1[r]};
    d3 = r != 0 && tar3[r] && &{~tar1[r], ~tar2[r]};
    
    check = |{
        d1 && lag1 > t,
        d2 && lag2 > t,
        d3 && lag3 > t
    };
end
endfunction

`DECODE_INSTRUCTIONS(IR)

wire [4:0] rs, rt, rd;
assign {rs, rt, rd} = IR[11+:15];

wire [3*`PRMS_LEN - 1: 0] promises;
assign promises = {E_promise, M_promise, W_promise};

assign stall = (
    ins_add     ? check(rs, 1, promises) | check(rt, 1, promises) :
    ins_sub     ? check(rs, 1, promises) | check(rt, 1, promises) :
    ins_ori     ? check(rs, 1, promises) :
    ins_lw      ? check(rs, 1, promises) :
    ins_sw      ? check(rs, 1, promises) | check(rt, 2, promises) :
    ins_beq     ? check(rs, 0, promises) | check(rt, 0, promises) :
    ins_jr      ? check(rs, 0, promises) :
    ins_sll     ? check(rt, 1, promises) :
    ins_or      ? check(rs, 1, promises) | check(rt, 1, promises) :
    ins_addi    ? check(rs, 1, promises) :
    ins_bne     ? check(rs, 0, promises) | check(rt, 0, promises) :
    ins_jalr    ? check(rs, 0, promises) :
    ins_sllv    ? check(rs, 1, promises) | check(rt, 1, promises) :
    0
);

endmodule