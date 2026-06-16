# Pipelined RISC-V (RV32) Processor

![tests](https://github.com/heller007/pipelined-riscv/actions/workflows/ci.yml/badge.svg)

A classic 5-stage pipelined RISC-V processor written in Verilog, targeting an
Intel/Altera Cyclone V FPGA (Quartus Prime) with simulation via ModelSim/Questa.

> A teaching/lab project: a readable RV32I (+ a little RV32M) core with
> per-module testbenches, a full-pipeline integration test, and documented
> internals in [`docs/notes.md`](docs/notes.md).

## Pipeline

| Stage | Responsibility | Modules |
|-------|----------------|---------|
| IF  | PC, +4, instruction fetch | `PC`, `Adder`, `InstructionMemory` |
| ID  | Decode, register read, immediate, early branch/jump resolution | `Control`, `Register`, `ImmGen`, `BranchUnit`, `Mux3to1` |
| EX  | ALU, forwarding, ALU control | `ALUCtrl`, `ALU`, `ForwardingUnit`, `Mux2to1` |
| MEM | Load/store | `DataMemory` |
| WB  | Result/return-address select | `Mux2to1` |

Pipeline registers are built from the generic `d_ff*` flip-flops in `rtl/lib/`.
Hazards are handled by `ForwardingUnit` (data forwarding), `HazardDetectionUnit`
(load-use stall), and an ID-stage flush for taken branches/jumps.

## Project layout

```
rtl/
  core/   synthesizable CPU datapath + control
  mem/    instruction & data memories
  lib/    generic primitives (parameterizable flip-flops)
sim/      testbench (tb_riscv_sc.v)
sw/       programs the CPU runs (.asm source + .DAT/.dat machine code)
PiplineRiscV.qpf / .qsf   Quartus project files
```

## Instruction set support

Implemented (RV32I subset + a little RV32M):

| Category | Instructions |
|----------|--------------|
| R-type ALU | `add, sub, and, or, xor, sll, srl, sra, slt, sltu` |
| I-type ALU | `addi, andi, ori, xori, slti, sltiu, slli, srli, srai` |
| Upper immediate | `lui`, `auipc` |
| Load / Store | `lw`, `sw` (word only) |
| Branches | `beq, bne, blt, bge, bltu, bgeu` |
| Jumps | `jal`, `jalr` |
| M-extension | `mul`, `div` (signed) |

Immediate formats supported: I, S, B, J, U.

## Limitations / not implemented

This is a teaching-oriented core. The following parts of the RISC-V spec are
**not** implemented:

- **Sub-word memory access** — only 32-bit `lw`/`sw` work. `lb, lh, lbu, lhu,
  sb, sh` are not decoded (the `funct3` width field is ignored and `DataMemory`
  is word-only).
- **Rest of the M-extension** — only `mul` and signed `div` exist (`div` is
  spec-compliant for divide-by-zero → -1 and signed overflow → INT_MIN);
  `mulh, mulhsu, mulhu, divu, rem, remu` are missing.
- **System / CSR / FENCE** — `ecall, ebreak, csrrw/csrrs/csrrc(i), fence,
  fence.i` are not implemented; there are no CSRs, traps, interrupts, or
  privilege modes.
- **Misaligned & out-of-range accesses** — instruction and data memories are
  small fixed arrays (128 bytes each) with no bounds checking or exceptions.
- The design assumes a **single-hart, in-order, non-speculative** model with no
  memory system beyond the on-chip arrays.

### Hazard handling

- **Data hazards** are forwarded (EX/MEM and MEM/WB → ALU). The forwarding unit
  compares the **EX-stage** source registers (`rs1_EX`/`rs2_EX`) against the
  in-flight `rd`s, and the `rs2` forward is applied *before* the `ALUSrc`
  immediate mux, so an immediate operand is never clobbered by a spurious forward.
- **Load-use** hazards insert a one-cycle stall.
- **Branch/`jalr`** are resolved in ID without operand forwarding, so the hazard
  unit stalls them until any in-flight producer of a source register has written
  back (correct, but costs extra bubbles for dependent branches).

### Known design notes

- `BranchUnit` intentionally computes only the branch *condition*; the
  PC-relative target and next-PC selection live in the top-level datapath.
- `ShiftLeftOne` is currently unused (the branch path adds the already-shifted
  immediate directly) and is kept only for reference.

## Testing

Self-checking testbenches use [Icarus Verilog](https://steveicarus.github.io/iverilog/)
(`iverilog` + `vvp`). Run the whole suite with [PowerShell](https://learn.microsoft.com/powershell/):

```powershell
./run_tests.ps1
```

This runs:

- **Unit tests** (`sim/unit/`) — one per module (`ALU`, `ALUCtrl`, `ImmGen`,
  `Control`, `BranchUnit`, `ForwardingUnit`, `HazardDetectionUnit`, `Register`).
- **Integration test** (`sim/integration/tb_pipe_fwd.v`) — runs the full CPU on
  a small program that depends on back-to-back results, verifying data forwarding
  end-to-end.

Each test prints `pass`/`FAIL` per check, ends with a `RESULT ... PASS/FAIL`
summary, and writes a waveform to `build/`. See [`docs/notes.md`](docs/notes.md)
for detailed internals and per-testbench signal documentation.

## Program image

`InstructionMemory` loads its program with `$readmemb`. The path is chosen as:

1. **Runtime plusarg** (no recompile) — `vvp <image>.vvp +IMEM=sw/test_fwd.DAT`
2. **Compile-time macro** — `iverilog ... +define+IMEM_INIT_FILE="path/to/program.DAT"`
3. **Built-in default** — `sw/HazardHandling.DAT`

## Simulating

The Quartus project is configured for NativeLink with QuestaSim and the
`tb_riscv_sc` testbench. Run the simulation from Quartus
(*Tools > Run Simulation Tool > RTL Simulation*), or compile `rtl/**/*.v` plus
`sim/tb_riscv_sc.v` directly in your simulator with `tb_riscv_sc` as the top.

The testbench drives a 10 ns clock, releases `start` at 20 ns, and `$monitor`s
the PC, instructions, forwarding/stall/flush signals, and registers `x1`–`x13`.

## License

Released under the [MIT License](LICENSE).

## Acknowledgements

A lab/coursework project. The base single-cycle datapath skeleton and the
`InstructionMemory`/`DataMemory` interfaces follow a standard teaching design;
the pipelining, hazard handling, RV32M additions, bug fixes, and the test suite
were built on top of that for this lab.
