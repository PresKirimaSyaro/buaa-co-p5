# P5 五级流水线 MIPS CPU 设计文档

本设计实现 32 位、顺序发射的五级流水线 CPU，支持 `add`、`sub`、`ori`、`lw`、`sw`、`beq`、`lui`、`jr`、`jal`、`sll`、`or`、`addi`、`bne`、`j`、`jalr`、`sllv`。
无异常和中断。`add`、`sub`、`addi` 的运算结果保留低 32 位，溢出时直接回绕。分支、跳转有一个延迟槽，链接地址为本条指令的 `PC + 8`。

流水级分为 F（取指）、D（译码）、E（执行）、M（访存）、W（写回）

关于设计思路可以看我的博客：https://preskirimasyaro.github.io/posts/co-pipeline-cpu-1/