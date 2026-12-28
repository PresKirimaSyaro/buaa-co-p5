`include "constants.vh"
`include "decode.vh"

module STALL (
    input [31:0] IR,
    input [`PRMS_LEN - 1:0] E_reg_promise,
    input [`PRMS_LEN - 1:0] M_reg_promise,
    input [`PRMS_LEN - 1:0] W_reg_promise,
    input [`PRMS_LEN - 1:0] E_cp0_promise,
    input [`PRMS_LEN - 1:0] M_cp0_promise,
    input start,
    input buzy,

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

wire [3*`PRMS_LEN - 1:0] reg_promises = {E_reg_promise, M_reg_promise, W_reg_promise};
wire [3*`PRMS_LEN - 1:0] cp0_promises = {E_cp0_promise, M_cp0_promise, `PRMS_LEN'd0};

assign stall = (
    cla_rcal    ? check(rs, 1, reg_promises) | check(rt, 1, reg_promises) :
    cla_ical    ? check(rs, 1, reg_promises) :
    cla_load    ? check(rs, 1, reg_promises) :
    cla_save    ? check(rs, 1, reg_promises) | check(rt, 2, reg_promises) :
    cla_mudv    ? check(rs, 1, reg_promises) | check(rt, 1, reg_promises) | start | buzy :
    
    ins_beq     ? check(rs, 0, reg_promises) | check(rt, 0, reg_promises) :
    ins_bne     ? check(rs, 0, reg_promises) | check(rt, 0, reg_promises) :
    ins_jr      ? check(rs, 0, reg_promises) :
    ins_sll     ? check(rt, 1, reg_promises) :
    ins_jalr    ? check(rs, 0, reg_promises) :
    ins_mtc0    ? check(rt, 0, reg_promises) :
    ins_eret    ? check(5'd14, 0, cp0_promises) :
	ins_teq		? check(rs, 1, reg_promises) | check(rt, 1, reg_promises) :

    |{ins_mflo, ins_mfhi}   ? start | buzy  :
    |{ins_mtlo, ins_mthi}   ? check(rs, 1, reg_promises) | start | buzy :
    0
);

endmodule