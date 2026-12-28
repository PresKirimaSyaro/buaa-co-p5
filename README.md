# P6 五级流水线 MIPS CPU 设计文档

本设计实现 32 位、顺序发射的五级流水线 CPU，流水级为 F（取指）、D（译码）、E（执行）、M（访存）、W（写回）。通用寄存器的数据相关沿用 P5 的 data promise 框架，乘除单元内部维护 HI、LO，并通过 `start` 和 `buzy` 协调相关指令的进入时机。

基础指令集共 28 条：

```text
add, sub, and, or, slt, sltu, lui
addi, andi, ori
lb, lh, lw, sb, sh, sw
mult, multu, div, divu, mfhi, mflo, mthi, mtlo
beq, bne, jal, jr
```

当前代码还实现 `sll`、`sllv`、`j`、`jalr`、`lbu`、`lhu`，共 34 条。译码、指令分类和控制表包含这些扩展。

无异常和中断。`add/sub/addi` 的结果保留低 32 位，溢出时直接回绕。分支和跳转有一个延迟槽，链接地址为本条指令的 `PC + 8`。访存按小端序处理，正常程序保证半字、整字访问对齐；处理器不实现非对齐、越界、除零或有符号除法溢出异常。

相对于 P5，主要变化为：

| 部分 | P5 | P6 |
| --- | --- | --- |
| 存储器 | CPU 内部实例化 IM、DM | CPU 输出地址和写控制，从外部接收指令及整字读数据 |
| 数据访问宽度 | 整机使用整字访存 | MCtrl 完成字节、半字选取与扩展，输出 4 位字节写使能 |
| 执行单元 | ALU | ALU 与含 HI/LO 的 MDU 并列位于 E 级 |
| 运算时序 | ALU 组合计算 | 乘法模拟 5 周期，除法模拟 10 周期 |
| 阻塞 | 通用寄存器数据相关 | 在原有判断上增加 Start/Busy 对 8 类乘除相关指令的阻塞 |
| 下一 PC | 独立 NPC 候选目标接口 | 目标计算并入 DCtrl，顶层只在 `pc4`、`D_npc` 间选择 |

## 一、数据流相关元件

### mips 顶层模块

顶层串联 PC、RF、EXT、ALU、MDU、各级控制器和四组流水寄存器。CPU 内部没有 IM、DM 数组，也不读取 `code.txt`。完整 IR 随流水传递，各级根据本级 IR 组合译码。

| 端口 | 方向 | 位宽 | 简要含义 |
| --- | --- | :---: | --- |
| `clk` | 输入 | 1 | 外部时钟 |
| `reset` | 输入 | 1 | 高电平有效同步复位 |
| `i_inst_addr` | 输出 | 32 | F 级取指字节地址，等于 `pc` |
| `i_inst_rdata` | 输入 | 32 | 外部 IM 的组合读结果，连接 `ins` |
| `m_data_addr` | 输出 | 32 | M 级有效字节地址，等于 `M_AO` |
| `m_data_rdata` | 输入 | 32 | 外部 DM 返回的所在对齐字的完整 32 位数据 |
| `m_data_wdata` | 输出 | 32 | 已按访问宽度准备好的写入数据 |
| `m_data_byteen` | 输出 | 4 | 四个字节通道的写使能；全 0 表示不写 |
| `m_inst_addr` | 输出 | 32 | 当前 M 级指令地址，`M_pc8 - 8` |
| `w_grf_we` | 输出 | 1 | W 级通用寄存器写回请求 |
| `w_grf_addr` | 输出 | 5 | W 级通用寄存器写回编号 |
| `w_grf_wdata` | 输出 | 32 | W 级通用寄存器写回数据 |
| `w_inst_addr` | 输出 | 32 | 当前 W 级指令地址，`W_pc8 - 8` |

`m_inst_addr`、`w_inst_addr` 用于把写入事件关联到原始指令。只有发生对应写入时才解释它们；流水线气泡的 PC 字段不表示有效指令。

顶层从各级 IR 提取以下字段：

| 字段 | 位宽 | 来源 |
| --- | :---: | --- |
| `opcode`、`funct` | 各 6 | `IR[31:26]`、`IR[5:0]` |
| `rs`、`rt`、`rd` | 各 5 | `IR[25:21]`、`IR[20:16]`、`IR[15:11]` |
| `shamt` | 5 | `IR[10:6]` |
| `imm16`、`imm26` | 16、26 | `IR[15:0]`、`IR[25:0]` |

F 级计算 `pc4 = pc + 4`、`pc8 = pc + 8`，并保存对应指令的 PC 信息，避免使用后续指令的取指地址生成链接值或日志地址。

### PC 和下一地址

PC 在时钟上升沿更新，复位值为 `0x00003000`。复位优先于使能。

| 端口 | 方向 | 位宽 | 简要含义 |
| --- | --- | :---: | --- |
| `PC/npc` | 输入 | 32 | 顶层选择后的 `mpc_res` |
| `PC/en` | 输入 | 1 | `PC_en = !stall`；为 0 时保持 |
| `PC/clk`、`PC/reset` | 输入 | 各 1 | 时钟和同步复位 |
| `PC/pc` | 输出 | 32 | 当前 F 级取指地址 |

P6 没有独立的 NPC 模块。DCtrl 在 D 级计算分支、立即跳转和寄存器跳转目标，顶层只执行：

```verilog
assign mpc_res = (MPC == 1) ? D_npc : pc4;
```

`MPC` 仍为 2 位，但当前仅使用 0、1 两种取值。阻塞时 `PC_en=0`，即使 D 级已经算出目标也不更新 PC。

### 外置 IM 和 DM

IM 接口直接输出 PC 并接收指令：

```verilog
assign i_inst_addr = pc;
assign ins = i_inst_rdata;
```

接口假定外部 IM 组合读，指令在当前周期由 `i_inst_addr` 决定，并在 F/D 边界锁存。CPU 没有请求、应答或等待信号，不支持可变延迟读存储器。

DM 接口同样假定组合读，外部返回完整对齐字，MCtrl 在 CPU 内部选取字节或半字。写操作由外部存储器在上升沿按 `m_data_byteen` 修改对应字节，未使能的字节保持原值。

项目的 `mips_tb.v` 是外置存储器的一种仿真实现：

| 项目 | 当前测试台行为 |
| --- | --- |
| IM | `inst[0:4095]`，4096×32 位；从 `code.txt` 初始化 |
| IM 索引 | `(i_inst_addr - 0x3000) >> 2`，数组覆盖对齐字地址 `0x3000～0x6FFC` |
| DM | `data[0:4095]`，4096×32 位，字节地址范围 `0x0000～0x3FFF` |
| DM 读取 | `data[m_data_addr >> 2]`，低两位由 CPU 用于字内选取 |
| DM 写入 | 按 byteen 合并原字和 `m_data_wdata`，在上升沿写回 |
| 初始化和复位 | DM 初始化、复位时清零；IM 不随 reset 清空 |

这些容量属于测试台，不是 CPU 内部固定参数。强力测试台使用自己的指令、数据数组，容量也由该测试台决定。

### RF

RF 实现 32×32 位双读单写寄存器堆。D 级组合读取，W 级在上升沿写回。同步复位清零全部寄存器，`WE && A3 != 0` 时才真正写入，因此 `$0` 保持为零。

| 端口 | 方向 | 位宽 | 顶层连接 |
| --- | --- | :---: | --- |
| `A1`、`A2` | 输入 | 各 5 | `D_rs`、`D_rt` |
| `A3` | 输入 | 5 | `w_grf_addr`，由 W_promise 目标位图编码得到 |
| `WD`、`WE` | 输入 | 32、1 | `w_grf_wdata`、`w_grf_we` |
| `clk`、`reset` | 输入 | 各 1 | 时钟和同步复位 |
| `this_PC` | 输入 | 32 | `w_inst_addr`；当前 RF 模块没有打印逻辑 |
| `RD1`、`RD2` | 输出 | 各 32 | 原始读数，随后接受 D 级转发 |

RF 内部没有同周期写回旁路。W 和 D 访问同一寄存器时，顶层 W→D 转发提供新值。写回日志在测试台中产生。

### EXT 和 ALU

EXT 在 D 级扩展 `imm16`，结果经过 DEreg 保存为 `E_E32`。

| EXT 端口 | 方向 | 位宽 | 含义 |
| --- | --- | :---: | --- |
| `imm16` | 输入 | 16 | `D_imm16` |
| `sign` | 输入 | 1 | `EXT_sign`，为 1 时符号扩展，否则零扩展 |
| `E32` | 输出 | 32 | `EXT_E32` |

`load/save/addi` 使用符号扩展；`ori/andi` 使用零扩展。`lui` 由 ALU 直接使用 B 的低 16 位。

ALU 在 E 级组合计算，输入 A、B 各 32 位，Mod 为 5 位，输出 C 为 32 位，连接顶层 AO。分支比较仍在 D 级完成。

| Mod | 宏 | ALU 输出 |
| :---: | --- | --- |
| 0 | `alu_add` | `A + B`，低 32 位 |
| 1 | `alu_sub` | `A - B`，低 32 位 |
| 2 | `alu_or` | `A \| B` |
| 3 | `alu_lui` | `{B[15:0], 16'b0}` |
| 4 | `alu_sll` | `B << A[4:0]`，低 32 位 |
| 5 | `alu_and` | `A & B` |
| 6 | `alu_slt` | `$signed(A) < $signed(B)`，结果为 0 或 1 |
| 7 | `alu_sltu` | 无符号 `A < B`，结果为 0 或 1 |
| 其余 | — | 0 |

`slt/sltu` 均为严格小于，相等时返回 0。`sll` 的 A 来自零扩展 shamt，`sllv` 的 A 来自转发后的 rs；后者只使用低 5 位。

### MDU 乘除法单元

MDU 与 ALU 并列位于 E 级。输入 A、B 直接连接 `fwE_RD1`、`fwE_RD2`，使用通用寄存器转发后的值，不经过立即数、shamt 的 ALU 输入选择器。

| 端口 | 方向 | 位宽 | 含义 |
| --- | --- | :---: | --- |
| `start` | 输入 | 1 | ECtrl 给出的乘除或写 HI/LO 请求 |
| `clk`、`reset` | 输入 | 各 1 | 时钟和高电平同步复位 |
| `E_IR` | 输入 | 32 | 当前 E 级指令，内部直接译码 |
| `A`、`B` | 输入 | 各 32 | `fwE_RD1`、`fwE_RD2` |
| `HI`、`LO` | 输出 | 各 32 | 内部 HI/LO 寄存器当前值 |
| `buzy` | 输出 | 1 | `state != 0`；沿用代码中的拼写 |

| 指令 | HI、LO 的更新 | 延迟 |
| --- | --- | --- |
| `mult` | 64 位有符号积的高 32 位写 HI，低 32 位写 LO | 5 周期 |
| `multu` | 64 位无符号积的高 32 位写 HI，低 32 位写 LO | 5 周期 |
| `div` | 有符号余数写 HI，向零截断的商写 LO | 10 周期 |
| `divu` | 无符号余数写 HI，无符号商写 LO | 10 周期 |
| `mthi` | A 写 HI，LO 保持 | 所在 E 级的结束沿完成 |
| `mtlo` | A 写 LO，HI 保持 | 所在 E 级的结束沿完成 |
| `mfhi/mflo` | 不修改 MDU；由 EMreg 读取 HI/LO，兑现写通用寄存器的 promise | E→M 边界取值 |

MDU 内部维护：

| 状态量 | 位宽 | 含义 |
| --- | :---: | --- |
| `state` | 32 | 剩余等待周期，0 表示空闲 |
| `next_state` | 32 | 组合计算的次态 |
| `remHI/remLO` | 各 32 | 启动沿计算并锁存的待提交结果 |
| `wHI/wLO` | 各 1 | 该次运算完成时是否写对应寄存器 |
| `HI/LO` | 各 32 | 对外可见的当前结果 |

乘除使用 Verilog 内置乘、除、余数运算符。启动沿把计算结果保存到 remHI/remLO，等待期间保持对外 HI/LO 不变，完成沿才发布结果。因此后续 E 级操作数变化不会改变已启动运算的结果。延迟由计数状态模拟，不是逐位乘除算法。

次态规则与当前代码一致：

```verilog
assign next_state = (
    |state ? state - 32'd1 :
    ~start ? 32'd0 : (
        |{ins_mult, ins_multu} ? 32'd5 :
        |{ins_div, ins_divu}   ? 32'd10 :
        32'd0
    )
);
```

空闲且 start 有效时，乘法进入 state=5，除法进入 state=10；忙时每个上升沿减 1，忽略新的启动和写 HI/LO 指令。在从非零状态进入 0 的边沿提交 remHI/remLO，同时 buzy 撤销。

以接受 start 的边沿为第 0 个边沿，乘法时序为：

| 上升沿 | 沿后 state | 沿后 buzy | HI/LO |
| :---: | :---: | :---: | --- |
| 0 | 5 | 1 | 保持旧值，结果保存到 remHI/remLO |
| 1、2、3、4 | 4、3、2、1 | 1 | 保持旧值 |
| 5 | 0 | 0 | 提交本次乘法结果 |

除法对应第 0 个边沿进入 10，第 10 个边沿提交，完整等待 10 个周期。不能将“启动沿也计入若干个边沿”与“经过的周期数”混淆。

`mthi/mtlo` 是 state=0 到 state=0 的转移，直接在空闲上升沿按 E_IR 更新一个寄存器，不进入 Busy 状态。当前 MDU 的这两个写分支没有单独判断 start；整机由 ECtrl 对这两条指令同时产生 start，并由 STALL 保证忙时它们留在 D 级。

reset 清零 state、写标志、待提交结果和 HI/LO。运算中复位会取消本次结果，不在随后恢复或延迟提交。

## 二、控制流元件

### 指令译码和分类

`constants.vh` 定义指令编码、ALU 模式及 `PRMS_LEN=69`。`decode.vh` 的 `DECODE_INSTRUCTIONS(IR)` 宏生成本级指令识别信号和五个类别信号。R 型先检查 opcode=0，再检查 funct；其余指令按 opcode 区分。顶层 `issue_promise` 在函数内部执行自己的等价译码。

| 类别 | 当前包含指令 | 共同的数据行为 |
| --- | --- | --- |
| `cla_rcal` | `add/sub/and/or/slt/sltu/sllv` | E 级读取 rs、rt，向 rd 写 ALU 结果 |
| `cla_ical` | `addi/andi/ori` | E 级读取 rs 和扩展立即数，向 rt 写 ALU 结果 |
| `cla_load` | `lb/lbu/lh/lhu/lw` | E 级使用基址，M 级读存储器，向 rt 写处理后的读数 |
| `cla_save` | `sb/sh/sw` | E 级使用基址，M 级使用 rt 存储数据，不写通用寄存器 |
| `cla_mudv` | `mult/multu/div/divu` | E 级使用 rs、rt，延迟写 HI/LO，不写通用寄存器 |

类别按使用数据和产生数据的方式划分，不等同于 R/I/J 型编码。`lui/sll/j/jr/jal/jalr/beq/bne/mfhi/mflo/mthi/mtlo` 分别处理；其中 sll 的 shamt 不是 rs 的值，因此不并入 rcal。

| 指令 | opcode | funct | 主要效果 |
| --- | :---: | :---: | --- |
| `add` | 0x00 | 0x20 | rd ← rs + rt |
| `sub` | 0x00 | 0x22 | rd ← rs − rt |
| `and` | 0x00 | 0x24 | rd ← rs 按位与 rt |
| `or` | 0x00 | 0x25 | rd ← rs 按位或 rt |
| `slt` | 0x00 | 0x2A | rd ← 有符号 rs < rt |
| `sltu` | 0x00 | 0x2B | rd ← 无符号 rs < rt |
| `sll` | 0x00 | 0x00 | rd ← rt 左移 shamt |
| `sllv` | 0x00 | 0x04 | rd ← rt 左移 rs[4:0] |
| `mfhi` | 0x00 | 0x10 | rd ← HI |
| `mthi` | 0x00 | 0x11 | HI ← rs |
| `mflo` | 0x00 | 0x12 | rd ← LO |
| `mtlo` | 0x00 | 0x13 | LO ← rs |
| `mult` | 0x00 | 0x18 | HI:LO ← 有符号 rs × rt |
| `multu` | 0x00 | 0x19 | HI:LO ← 无符号 rs × rt |
| `div` | 0x00 | 0x1A | HI ← 有符号余数，LO ← 有符号商 |
| `divu` | 0x00 | 0x1B | HI ← 无符号余数，LO ← 无符号商 |
| `jr` | 0x00 | 0x08 | 延迟槽后跳转到 rs |
| `jalr` | 0x00 | 0x09 | rd ← P+8，延迟槽后跳转到旧 rs |
| `addi` | 0x08 | — | rt ← rs + 符号扩展立即数 |
| `andi` | 0x0C | — | rt ← rs 按位与零扩展立即数 |
| `ori` | 0x0D | — | rt ← rs 按位或零扩展立即数 |
| `lui` | 0x0F | — | rt ← 立即数左移 16 位 |
| `lb` | 0x20 | — | rt ← 访存字节符号扩展 |
| `lbu` | 0x24 | — | rt ← 访存字节零扩展 |
| `lh` | 0x21 | — | rt ← 访存半字符号扩展 |
| `lhu` | 0x25 | — | rt ← 访存半字零扩展 |
| `lw` | 0x23 | — | rt ← 访存整字 |
| `sb` | 0x28 | — | 内存字节 ← rt[7:0] |
| `sh` | 0x29 | — | 内存半字 ← rt[15:0] |
| `sw` | 0x2B | — | 内存整字 ← rt |
| `beq` | 0x04 | — | rs 等于 rt 时分支 |
| `bne` | 0x05 | — | rs 不等于 rt 时分支 |
| `j` | 0x02 | — | 延迟槽后立即跳转 |
| `jal` | 0x03 | — | $31 ← P+8，延迟槽后立即跳转 |

表中 rs、rt 表示对应寄存器的值，P 表示本条指令的地址。所有 load/save 的有效地址均为 rs 加符号扩展的 imm16。全零指令识别为 `sll $0,$0,0`，不产生实际寄存器写入。

### DCtrl D 级控制器

DCtrl 接收转发后的 RD1、RD2，在 D 级完成分支比较及目标地址计算。

| 端口 | 方向 | 位宽 | 连接或用途 |
| --- | --- | :---: | --- |
| `IR` | 输入 | 32 | `D_IR` |
| `RD1`、`RD2` | 输入 | 各 32 | `fwD_RD1`、`fwD_RD2` |
| `D_pc4` | 输入 | 32 | D 级指令自身的 PC+4 |
| `EXT_sign` | 输出 | 1 | `cla_load/cla_save/addi` 为 1，其余为 0 |
| `D_npc` | 输出 | 32 | 分支或跳转候选目标 |
| `MPC` | 输出 | 2 | 1 选择 D_npc，0 选择 F 级 pc4 |
| `zero` | 输出 | 1 | 当前 beq/bne 的条件是否成立 |
| `slot_clr` | 输出 | 1 | 当前固定为 0，保留普通延迟槽 |

| 指令 | D_npc 的计算 |
| --- | --- |
| `j/jal` | `{D_pc4[31:28], imm26, 2'b00}` |
| `jr/jalr` | `fwD_RD1` |
| `beq/bne` | `D_pc4 + {{14{imm16[15]}}, imm16, 2'b00}` |

zero 对 beq 为 `RD1 == RD2`，对 bne 为 `RD1 != RD2`；它表示“分支条件成立”，并非始终表示相等。无条件跳转或条件成立的分支令 MPC=1，其余为 0。

分支在 D 时，F 已经取到延迟槽。D 可以前进时，延迟槽正常进入 D，PC 同时选择目标；分支不成立时选择 F 的 pc4，即分支自身的 P+8。若 D 阻塞，则 PC 和 FD 一起保持，比较及跳转不会提前改变取指位置。

### ECtrl E 级控制器

| 端口 | 方向 | 位宽 | 连接或用途 |
| --- | --- | :---: | --- |
| `IR` | 输入 | 32 | `E_IR` |
| `RD1/RD2` | 输入 | 各 32 | 顶层传入 fwE_RD1/fwE_RD2；当前控制表达式只使用 IR |
| `ALU_Mod` | 输出 | 5 | ALU 运算模式 |
| `MALUA/MALUB` | 输出 | 各 2 | ALU 两个输入的选择 |
| `start` | 输出 | 1 | `cla_mudv \| ins_mtlo \| ins_mthi` |

| 指令或类别 | ALU_Mod | MALUA | MALUB |
| --- | :---: | :---: | :---: |
| `add` | 0 | 0 | 0 |
| `addi/load/save` | 0 | 0 | 1 |
| `sub` | 1 | 0 | 0 |
| `or`、`ori` | 2 | 0 | or 为 0，ori 为 1 |
| `lui` | 3 | 0 | 1 |
| `sll` | 4 | 1 | 0 |
| `sllv` | 4 | 0 | 0 |
| `and`、`andi` | 5 | 0 | and 为 0，andi 为 1 |
| `slt` | 6 | 0 | 0 |
| `sltu` | 7 | 0 | 0 |
| 其余 | 0 | 0 | 0 |

MALUA=0 选择 fwE_RD1，=1 选择零扩展 shamt；MALUB=0 选择 fwE_RD2，=1 选择 E_E32。分支、跳转、MDU 指令即使经过 ALU，也不把无关的 AO 写成其通用寄存器结果。

### MCtrl M 级访存处理

MCtrl 从“只给内部 DM 控制信号”改为直接适配外部 DM 数据总线。

| 端口 | 方向 | 位宽 | 连接或用途 |
| --- | --- | :---: | --- |
| `IR` | 输入 | 32 | `M_IR` |
| `M_RD2` | 输入 | 32 | 顶层实际连接 fwM_RD2，含 W→M 转发 |
| `M_AO` | 输入 | 32 | E 级计算并保存的有效地址 |
| `m_data_rdata` | 输入 | 32 | 外部 DM 的完整对齐字 |
| `DM_DR` | 输出 | 32 | 字内选取、扩展后的 load 结果，送 MWreg |
| `m_data_addr` | 输出 | 32 | 原样输出 M_AO，不清除低两位 |
| `m_data_wdata` | 输出 | 32 | 复制低字节/半字或输出整字 |
| `m_data_byteen` | 输出 | 4 | 外部 DM 的字节写使能 |

令 `ba=M_AO[1:0]`，代码中的起始位为：

```text
byte_st = {ba, 3'b0}       = 8 × ba
half_st = {ba[1], 4'b0}    = 16 × ba[1]
```

| load 指令 | DM_DR |
| --- | --- |
| `lw` | m_data_rdata |
| `lb` | SignExt(m_data_rdata[byte_st +: 8]) |
| `lbu` | ZeroExt(m_data_rdata[byte_st +: 8]) |
| `lh` | SignExt(m_data_rdata[half_st +: 16]) |
| `lhu` | ZeroExt(m_data_rdata[half_st +: 16]) |
| 非 load | 0 |

小端序下 ba=0 对应 `rdata[7:0]`，ba=3 对应 `rdata[31:24]`；对齐半字地址的 ba=0、2 分别选择低、高 16 位。半字不根据 ba[0] 跨字拼接。

| store 指令 | m_data_wdata | m_data_byteen |
| --- | --- | --- |
| `sw` | M_RD2 | `4'b1111` |
| `sh` | `{2{M_RD2[15:0]}}` | `4'b0011 << {ba[1], 1'b0}` |
| `sb` | `{4{M_RD2[7:0]}}` | `4'b0001 << ba` |
| 非 store | M_RD2；此时无写使能 | `4'b0000` |

sb、sh 始终取源寄存器的低 8、16 位。地址低位决定目的字节通道，不决定源寄存器的取位位置。复制数据后，不论启用哪个通道，该通道内都已摆好正确的数据；外部 DM 只采纳使能字节。

例如 M_RD2=`0xA1B2C3D4` 时，向字内偏移 1 执行 sb，应输出 wdata=`0xD4D4D4D4`、byteen=`0010`；向偏移 2 执行 sh，应输出 wdata=`0xC3D4C3D4`、byteen=`1100`。不能分别取源寄存器的第二个字节或高半字，也不能把 sh 的写使能移成 `0110`。

W 级没有独立写回控制器和结果来源 MUX，写回直接由 W_promise 决定。

## 三、流水寄存器以及 data promise 发射、传递与转发

### 流水寄存器

FDreg、DEreg、EMreg、MWreg 分别连接相邻流水级，保留完整 IR 和相关数据。公共端口为 clk、reset、clr、en，均为 1 位；上升沿更新，reset/clr 清零的优先级高于 en。

| 模块 | 输入→输出 | 位宽 |
| --- | --- | :---: |
| FDreg | `F_IR→D_IR`、`F_pc4→D_pc4`、`F_pc8→D_pc8` | 各 32 |
| FDreg | `F_promise→D_promise` | 69 |
| DEreg | `D_IR→E_IR`、`D_E32→E_E32`、`D_RD1→E_RD1`、`D_RD2→E_RD2`、`D_pc8→E_pc8` | 各 32 |
| DEreg | `D_promise→E_promise`，推进时更新 | 69 |
| EMreg | `E_IR→M_IR`、`E_RD2→M_RD2`、`E_AO→M_AO`、`E_pc8→M_pc8` | 各 32 |
| EMreg | `E_promise→M_promise`，推进时更新 | 69 |
| EMreg | 新增输入 `E_HI`、`E_LO`，用于兑现 mfhi/mflo 的 promise | 各 32 |
| MWreg | `M_IR→W_IR`、`M_AO→W_AO`、`M_DR→W_DR`、`M_pc8→W_pc8` | 各 32 |
| MWreg | `M_promise→W_promise`，推进时更新 | 69 |

DEreg 读入 fwD_RD1/fwD_RD2，EMreg 的 E_RD2 读入 fwE_RD2，保证已取得的新操作数继续随流水传递。HI/LO 不新增一条从 E 到 W 的专用写回数据链，而是由 EMreg 把所选值放入 promise.val。

复位或清空时 IR、数据和 promise 全部置零；不能只清 IR 而留下旧 target。W_AO、W_DR 仍保存在 MWreg 中，但当前 RF 写回不直接选择它们。

### data promise 的含义和编码

每条指令携带 69 位承诺，描述自己写哪个通用寄存器、还需要推进多久才能提供数据，以及已就绪的值：

```text
promise = {lag(5), target(32), val(32)}
```

| 字段 | 位段 | 含义 |
| --- | --- | --- |
| lag | `[68:64]` | 按当前旁路结构，结果进入可转发位置前还需经过的流水边界数 |
| target | `[63:32]` | 目标位图，第 r 位为 1 表示写入寄存器 r |
| val | `[31:0]` | lag=0 时可使用的结果；未就绪时初始为 0 |

`DECODE_PROMISE` 将其拆为 lag5、target32、val32。当前每条指令最多写一个通用寄存器，因此 target 在发射时为单一置位位图；不写时为 0。写 `$0` 时可以保留 bit0=1，但阻塞、转发都排除源 `$0`，RF 最终也丢弃对 `$0` 的写入。

target 是位图，不是寄存器编号。HI/LO 没有占用其中某两位，mult/div/mthi/mtlo 的 target 均为 0；它们的顺序由 MDU 结构阻塞保证。

### promise 发射

`issue_promise(ins)` 在 F 级组合译码。F→D 只锁存结果，初始 lag 从 D 级开始解释。

| 指令或类别 | 初始 lag | target | 初始 val |
| --- | :---: | --- | :---: |
| `rcal`、`sll` | 2 | `1 << rd` | 0 |
| `ical`、`lui` | 2 | `1 << rt` | 0 |
| `load` | 3 | `1 << rt` | 0 |
| `mfhi/mflo` | 2 | `1 << rd` | 0 |
| `jal` | 1 | `1 << 31` | 0 |
| `jalr` | 1 | `1 << rd` | 0 |
| `save/beq/bne/j/jr/mudv/mthi/mtlo` | 0 | 0 | 0 |

mfhi/mflo 的初始 lag 必须是 2：E 级读取 HI/LO，在 E→M 边界才把值装入 M_promise。若错误地设为 1，则 E_promise 会过早宣告就绪，把初始 val=0 转发给紧随的 D 级分支或 jr。

### promise 传递和兑现

默认每推进一级，lag 大于 0 时减 1，target、val 保持。到达实际结果产生边界时，直接设 lag=0，并把结果保存到 val：

| 边界 | 兑现指令 | 更新 |
| --- | --- | --- |
| D→E | `jal/jalr` | `{0, target, D_pc8}` |
| E→M | `rcal/ical/lui/sll` | `{0, target, E_AO}` |
| E→M | `mfhi` | `{0, target, E_HI}` |
| E→M | `mflo` | `{0, target, E_LO}` |
| M→W | `load` | `{0, target, M_DR}`，其中 M_DR 已完成字节/半字扩展 |

| 结果类别 | D 级 lag | E 级 lag | M 级 lag | W 级 lag |
| --- | :---: | :---: | :---: | :---: |
| 链接 | 1 | 0 | 0 | 0 |
| ALU、mfhi/mflo | 2 | 1 | 0 | 0 |
| load | 3 | 2 | 1 | 0 |

lag 随指令推进更新，不是每个时钟无条件倒计数；流水保持则 promise 保持，流水清空则 promise 清零。MDU 的 state 是独立倒计数器，不能用通用寄存器 promise 的 lag 替代。

load 在 M 级虽然已有组合读数据，但本设计到 M→W 才兑现，不把 m_data_rdata 或 DM_DR 直接作为 M→D/E 的旁路源。

### 转发更新函数

`update(origin, promise)` 的 origin 为 37 位 `{value(32), obj(5)}`，与 promise 编码不同。当下式成立时，返回 `{promise.val, obj}`，否则返回 origin：

```text
promise.lag == 0 && obj != 0 && promise.target[obj] == 1
```

顶层将返回值右移 5 位并赋给 32 位信号，取得更新后的 value。

| 位置 | 原始值 | update 应用顺序 | 用途 |
| --- | --- | --- | --- |
| D 级 rs | `{RF_RD1,D_rs}` | W、M、E | fwD_RD1，分支、寄存器跳转、DEreg |
| D 级 rt | `{RF_RD2,D_rt}` | W、M、E | fwD_RD2，分支、DEreg |
| E 级 rs | `{E_RD1,E_rs}` | W、M | fwE_RD1，ALU 选择器和 MDU/A |
| E 级 rt | `{E_RD2,E_rt}` | W、M | fwE_RD2，ALU 选择器、MDU/B、EMreg |
| M 级 rt | `{M_RD2,M_rt}` | W | fwM_RD2，MCtrl 存储数据 |

按旧到新的顺序应用 update，使较近的已就绪生产者覆盖较远的值。update 本身跳过未就绪的承诺，STALL 则先选出最近生产者再判断能否等待到使用时刻，两者共同保证最终使用的值不会越过较新的写入。

例如 `lw $1,0($0)` 后接 `sb $1,1($0)`，后者到 M 级才需要存储数据；D、E 级可以暂存旧值，最终通过 W→M 旁路把 load 的新值送到 MCtrl。

### promise 写回

```verilog
assign w_grf_we    = |W_promise[32+:32];
assign w_grf_addr  = get_bit(W_promise[32+:32]);
assign w_grf_wdata = W_promise[0+:32];
assign w_inst_addr = W_pc8 - 32'd8;
```

get_bit 从 bit1 到 bit31 编码目标，没有非零目标则返回 0。W 级必须已经兑现，且 target 至多有一个实际目标；编码器不负责处理尚未确定的多候选写回。mfhi/mflo 与 ALU、load、链接指令在 W 级使用同一组写回接口。

## 四、阻塞

### 源数据使用时间

以当前 D 级消费者为起点，D、E、M、W 分别编号为 0、1、2、3。`t(rs)`、`t(rt)` 表示真正使用该操作数的级；“—”表示没有该通用寄存器依赖。

| 指令或类别 | t(rs) | t(rt) | 初始 lag | 通用寄存器目标 | 数据来源 |
| --- | :---: | :---: | :---: | --- | --- |
| rcal | 1 | 1 | 2 | rd | AO |
| ical | 1 | — | 2 | rt | AO |
| lui | — | — | 2 | rt | AO |
| sll | — | 1 | 2 | rd | AO |
| load | 1 | — | 3 | rt | 扩展后的 DM_DR |
| save | 1 | 2 | 0 | — | — |
| beq/bne | 0 | 0 | 0 | — | — |
| jr | 0 | — | 0 | — | — |
| jalr | 0 | — | 1 | rd | PC+8 |
| jal | — | — | 1 | $31 | PC+8 |
| mudv | 1 | 1 | 0 | — | 延迟写 HI/LO |
| mthi/mtlo | 1 | — | 0 | — | E 级写 HI/LO |
| mfhi/mflo | — | — | 2 | rd | HI/LO |

jr 不写 `$31`；写链接寄存器的是 jal、jalr。HI/LO 读依赖不通过上表的 rs/rt 表示，而由 start/buzy 判断。

### STALL 阻塞判断模块

| 端口 | 方向 | 位宽 | 含义 |
| --- | --- | :---: | --- |
| `IR` | 输入 | 32 | D_IR，当前消费者 |
| `E_promise/M_promise/W_promise` | 输入 | 各 69 | 按从近到远排列的在途生产者 |
| `start` | 输入 | 1 | ECtrl 的当前启动/写 HI/LO 请求 |
| `buzy` | 输入 | 1 | MDU 是否正在等待结果 |
| `stall` | 输出 | 1 | 当前 D 级消费者需要等待 |

通用寄存器的判断函数为 `check(r,t,promises)`，promises 显式传入 `{E_promise,M_promise,W_promise}`，共 207 位。对 r 排除零寄存器后，按 E、M、W 顺序找第一个 target[r]=1 的生产者，仅比较该生产者的 lag 与 t：`lag > t` 则阻塞。不能跳过未就绪的新生产者，读取已经就绪的旧生产者。

完整位图公式与时间表见[阻塞公式](阻塞公式.md)。

令 `B = start | buzy`，本级指令的条件为：

| 指令或类别 | stall 条件 |
| --- | --- |
| rcal | `check(rs,1) \| check(rt,1)` |
| ical、load | `check(rs,1)` |
| save | `check(rs,1) \| check(rt,2)` |
| beq/bne | `check(rs,0) \| check(rt,0)` |
| jr/jalr | `check(rs,0)` |
| sll | `check(rt,1)` |
| mudv | `check(rs,1) \| check(rt,1) \| B` |
| mthi/mtlo | `check(rs,1) \| B` |
| mfhi/mflo | B |
| lui/j/jal 等无源数据依赖指令 | 0 |

### 乘除相关指令的结构阻塞

当 start 或 buzy 为 1 时，`mult/multu/div/divu/mfhi/mflo/mthi/mtlo` 全部阻塞在 D 级

### 流水保持、气泡和清槽

| 控制信号 | 无阻塞 | 有阻塞 |
| --- | :---: | :---: |
| PC_en | 1 | 0 |
| FD_en | 1 | 0 |
| DE_en/EM_en/MW_en | 1 | 1 |
| FD_clr | slot_clr | 0 |
| DE_clr | 0 | 1 |
| EM_clr/MW_clr | 0 | 0 |

阻塞时 PC 和 FD 保持，当前 D 级指令留在原地，DE 清零插入气泡；原 E 级指令仍进入 M，较老指令和 MDU 倒计数继续推进。不能把 E 级乘除指令一直保持，否则会重复启动或重复触发副作用。

清槽条件沿用 P5：`FD_clr = !stall && slot_clr`。只有当前 D 指令真正前进时才允许清空 F 中的槽指令及 promise；阻塞期间不清空等待中的 D 指令。当前 slot_clr 恒为 0，普通分支和跳转均执行延迟槽。

### 相邻数据相关的等待周期

下表仅描述通用寄存器相关，不额外叠加 MDU 忙等待。load 包含字节、半字和整字读。

| 生产者→消费者实际使用级 | 暂停周期 |
| --- | :---: |
| ALU 或 mfhi/mflo → E | 0 |
| load → E | 1 |
| ALU 或 mfhi/mflo → D | 1 |
| load → D | 2 |
| ALU、mfhi/mflo 或 load → M 级存储数据 | 0 |
| jal/jalr 链接值 → D/E/M | 0 |

存储的基址和数据必须分开判断：`lw→sw` 仅依赖 rt 时可以不暂停，若依赖 rs 基址则仍暂停 1 周期。

## 五、测试方案与自动化测试

### 测试内容

| 类别 | 检查内容 |
| --- | --- |
| ALU 和立即数 | 正负边界、全 0/全 1、有符号/无符号比较、相等时返回 0、andi 零扩展 |
| 非整字访存 | 所有字节通道、两种半字位置、符号扩展、源低位取数、未使能字节保持 |
| 转发和阻塞 | ALU/load/mfhi/mflo 生产者与不同使用级消费者，间隔 0～3 条，覆盖双源及同目的覆盖 |
| 乘除结果和时序 | 有符号积、无符号积、商和余数、启动后输入变化、5/10 周期、完成时写 HI/LO |
| HI/LO 顺序 | 4 类乘除与 8 类相关指令间隔 0～12 条，连续写读、Busy 时阻塞、无关指令前进 |
| 控制转移 | 分支成立/不成立、向后循环、jal/jr 返回、PC+8 链接、延迟槽内存储和乘除 |
| 复位与流水状态 | HI/LO 初值、运算中复位取消结果、PC/FD 保持、DE 气泡、控制信号无未知值 |

独立 Python 顺序模型按机器码语义计算期望结果，不读取 DUT 的 promise 或内部结果。仿真分别对比带 PC 的寄存器写回事件和内存写入事件，允许两类事件在 M/W 级正常错开；结束时再核对全部 RF、DM、HI/LO。周期与功能分开验收，不能仅比较最终寄存器或总耗时。

### 自动化运行

脚本为 [strong_test.py](../tests/strong_test.py)，整机测试台为 [strong_tb.v](../tests/strong_tb.v)，独立乘除测试台为 [mdu_strong_tb.v](../tests/mdu_strong_tb.v)。需要 Python 3 和 PATH 中的 iverilog、vvp，不需要第三方 Python 包。

在 p6 根目录运行：

```powershell
# 完整回归及测试检错能力验证
python tests/strong_test.py --seeds 128 --blocks 1000 --mutations

# 快速回归，仍包含定向矩阵和独立 MDU 测试
python tests/strong_test.py --seeds 4 --blocks 100

# 指定种子区间，或复现某个随机程序
python tests/strong_test.py --start-seed 128 --seeds 128 --blocks 1000
python tests/strong_test.py --start-seed 37 --seeds 1 --blocks 1000
```

生成程序、指令列表、实际事件、最终状态、日志和结果摘要保存在 `.co/strong/`。失败时另存参考事件和执行路径，先找首个不一致事件，再按 PC 定位指令和依赖。脚本返回非零表示失败，不修改项目 RTL；mutations 只在临时副本中注入典型错误。

2026-11-19 的完整回归记录为：128 组随机程序通过；加上两个定向矩阵，共 912,603 条动态指令、572,099 次寄存器写回、119,372 次内存写入；独立 MDU 共 8,869 组运算、96 次写 HI/LO 检查和 34 个复位位置通过，8 种故障注入均被检出。完整记录见[测试报告](../tests/TEST_REPORT.md)。这些数字是该次回归的结果，`.co/strong/summary.json` 则随每次运行更新。

当前自动化参考模型覆盖上述 28 条基础指令，不以这份结果证明另外 6 条扩展已经经过同等规模回归。测试避开异常及未定义输入，包括加减溢出异常、除零、INT_MIN/−1、非对齐访问和延迟槽内的控制转移；不包含综合或硬件时序验证。

### 编译和提交检查

多行译码宏中，续行反斜杠必须位于行末，后面不能带空格或注释。本地 Icarus 的容忍行为不能代替评测编译器验证；源码中每条宏展开语句也需要完整分号。

提交包只保留设计用 `.v` 和 `.vh` 文件，保持文件名和 include 大小写一致。`mips_tb.v`、tests、仿真可执行文件、波形及 Git 元数据不属于 CPU 设计源码，评测使用其提供的外部 IM/DM 和测试台。
