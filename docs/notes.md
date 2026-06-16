# Pipelined RISC-V — Working Notes

Living documentation for the 5-stage pipelined RV32 processor in this repo.
Each section explains **what a block is**, **what it does**, and (for the test
benches) **what is being verified**, alongside the VCD waveform captured from
each test.

> Regenerating a waveform image: run `./run_tests.ps1`, open the relevant
> `build/unit/<tb>.vcd` in Surfer/GTKWave, take a screenshot, and overwrite
> `docs/images/<tb>.png`.

---

## 1. System overview

A classic 5-stage in-order RISC-V pipeline: **IF → ID → EX → MEM → WB**.
The top module `PiplineRiscV` (`rtl/core/PiplineRiscV.v`) wires the datapath
together; pipeline registers are built from the discrete flip-flops in
`rtl/lib/`. Signals prefixed `F_` are the pipelined ("flopped") copies that move
from one stage to the next.

> **Architecture note — this is pipelined, not single-cycle.**
> Several instructions are in flight at the same time (one per stage). The
> giveaways are the **pipeline registers** (`d_ff*` instances between stages),
> the **`ForwardingUnit`** and **`HazardDetectionUnit` (`stall`)**, and the
> branch **`flush`** logic — none of which exist in a single-cycle CPU, where
> one instruction completes entirely within a single clock with no inter-stage
> registers and no hazards.

| Stage | Job | Key modules |
|-------|-----|-------------|
| IF  | Hold PC, compute PC+4, fetch instruction | `PC`, `Adder`, `InstructionMemory` |
| ID  | Decode, read registers, build immediate, resolve branches/jumps early | `Control`, `Register`, `ImmGen`, `BranchUnit`, `Mux3to1` |
| EX  | Arithmetic/logic, operand forwarding | `ALUCtrl`, `ALU`, `ForwardingUnit`, `Mux2to1` |
| MEM | Data memory load/store | `DataMemory` |
| WB  | Choose value written back to the register file | `Mux2to1` |

![Pipeline datapath](images/pipeline_overview.png)

---

## 2. Module internals

### 2.1 ALU (`rtl/core/ALU.v`)

The arithmetic-logic unit. Combinational: it reacts to `ALUCtl` and the two
32-bit operands `A`, `B`, and drives `ALUOut`. (The `zero` output exists but is
left unconnected in the datapath — branch decisions are made by `BranchUnit`.)

**Operation encoding (`ALUCtl[3:0]`):**

| `ALUCtl` | Operation | Notes |
|:--------:|-----------|-------|
| `0010` | `A + B` | add, addi, lw/sw address, jalr |
| `0110` | `A - B` | sub, beq |
| `1111` | `A - B` | used on the bne path |
| `0000` | `A & B` | and, andi |
| `0001` | `A \| B` | or, ori |
| `0100` | `A ^ B` | xor, xori |
| `0011` | `A << B[4:0]` | sll, slli |
| `0101` | `A >> B[4:0]` | srl, srli (logical) |
| `1101` | `A >>> B[4:0]` | sra, srai (arithmetic, sign-preserving) |
| `0111` | `(signed)A < (signed)B` | slt, slti, blt |
| `1001` | `(unsigned)A < B` | sltu, sltiu |
| `1010` | `(signed)A >= B` | bge |
| `1000` | `A * B` | mul |
| `1011` | `(signed)A / (signed)B` | div (÷0 → -1, INT_MIN÷-1 → INT_MIN, per spec) |

**What's working:** all of the above are exercised and pass (see §3.1),
including signed vs. unsigned comparisons (`slt`/`sltu`), arithmetic vs. logical
shifts (`sra`/`srl`), and the M-extension `mul`/`div`.

### 2.2 ALU Controller (`rtl/core/ALUCtrl.v`)

Translates the 2-bit `ALUOp` (from `Control`) plus the instruction's `funct3`
and `funct7` bits into the 4-bit `ALUCtl` above.

`funct7` is carried through the pipeline as **2 bits**:
`funct7[1] = inst[30]` (selects sub/sra) and `funct7[0] = inst[25]`
(the M-extension bit that selects mul/div). This is what allows `mul`/`div` to
be distinguished from `add`/`xor`.

| `ALUOp` | Meaning |
|:-------:|---------|
| `00` | loads/stores → force add (address calc) |
| `01` | branches → decode by `funct3` |
| `10` | R-type → decode by `funct3` + `funct7` |
| `11` | I-type → decode by `funct3` (addi forces add) |

### 2.3 Control (`rtl/core/Control.v`)

Pure opcode decoder. Produces the datapath control lines:
`ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp[1:0], jal, jalr,
lui, auipc`. Recognises R-type, I-type, load, store, branch, `jal`, `jalr`,
`lui`, and `auipc`; any unknown opcode produces all-zero (a safe NOP).

### 2.4 Immediate Generator (`rtl/core/ImmGen.v`)

Extracts and sign-extends the immediate based on instruction format
(I / S / B / J / U). B- and J-type immediates are returned already shifted (the
implicit `<<1`), so the byte offset is correct. U-type (`lui`/`auipc`) returns
`{inst[31:12], 12'b0}`.

`lui`/`auipc` are realised by computing the value in ID (`lui` → imm,
`auipc` → PC + imm, reusing the branch adder) and substituting it for the ALU
result in EX, so the normal MEM/WB pipeline and forwarding handle the writeback.

### 2.5 Branching and the program counter

Branching is split into two cooperating parts. By design the **`BranchUnit`
decides only the condition** — it deliberately does *not* touch the PC; the PC
update is handled by the datapath at the top level.

**a) Condition — `BranchUnit` (`rtl/core/BranchUnit.v`)**
Evaluates the branch condition in the **ID** stage from `funct3` and the two
register values: `beq, bne, blt, bge, bltu, bgeu` → `branch_taken`. Resolving
here (rather than in EX) keeps the branch penalty to a single flushed instruction.

**b) Target — PC-relative address (`PiplineRiscV.v`)**
The target is computed from the **program counter of the branch instruction**
(`pc_o_f1`, the PC carried into ID) plus the immediate:

```
branch_target = pc_o_f1 + imm          (B-type branches and jal)
jalr_target   = rs1     + imm , LSB cleared   (jalr)
```

`ImmGen` already returns B/J immediates pre-shifted (the byte offset), so the
adder uses the immediate directly — there is no separate shift on this path.

**c) PC selection + flush (`m_PCMux`)**
A 3:1 mux drives the next PC:

| Condition | Next PC |
|-----------|---------|
| `branch & branch_taken` or `jal` | `branch_target` |
| `jalr` | `jalr_target & ~1` |
| otherwise | `PC + 4` |

Whenever a branch/jump is taken, `flush` squashes the instruction that was
fetched behind it (one-cycle penalty).

> **Note:** the current test program contains no branches/jumps, so this path
> isn't exercised by the full-pipeline sim — but the logic above is in place and
> the earlier double-shift bug (immediate shifted twice) has been fixed.

### 2.6 Forwarding Unit (`rtl/core/ForwardingUnit.v`)

Removes most data hazards by routing a not-yet-written-back result straight to
the ALU inputs. Output `forwardA`/`forwardB`: `00` = register file,
`10` = EX/MEM result (higher priority), `01` = MEM/WB result. `x0` is never
forwarded. The `rs2` forward happens **before** the `ALUSrc` immediate mux, so a
spurious forward (the `rs2` field of an I-type is really immediate bits) can
never overwrite the immediate operand.

> **Pipeline-alignment fix.** The unit must compare the **EX-stage** instruction's
> source registers against the `rd`s in MEM/WB. The top level therefore feeds it
> the *flopped* `rs1_EX`/`rs2_EX` (the source fields carried into EX), **not** the
> raw `F_instruction[19:15]/[24:20]` (which belong to the instruction one stage
> *behind*, in ID). An earlier version compared the ID-stage fields, which made
> back-to-back dependencies read stale values (e.g. `addi x2,x1,..` after
> `addi x1,..` saw the old `x1`). This is verified end-to-end by `tb_pipe_fwd`
> (§4.1).

### 2.7 Hazard Detection Unit (`rtl/core/HazardDetectionUnit.v`)

Handles the hazards forwarding *cannot* fix:

- **Load-use** — when the EX-stage instruction is a load whose destination feeds
  the instruction in ID, it asserts `stall` to insert a one-cycle bubble.
- **Branch/`jalr` operands** — these are evaluated in **ID with no operand
  forwarding**, so the unit stalls the branch/`jalr` while any in-flight producer
  (EX, MEM or WB) of a needed source register is still draining, until that value
  has been written back. (Simple and always correct, at the cost of extra bubbles
  for dependent branches.)

### 2.8 Memories & support blocks

- **`InstructionMemory.v`** — byte-addressable ROM, loads the program image via
  `$readmemb` (path overridable with `+define+IMEM_INIT_FILE="..."`).
- **`DataMemory.v`** — byte-addressable RAM, synchronous write / combinational read.
- **`Register.v`** — 32×32 register file; `x0` hardwired to 0, `x2` initialised to 128 on reset.
- **`PC.v`, `Adder.v`, `Mux2to1.v`, `Mux3to1.v`, `ShiftLeftOne.v`** — small datapath primitives.
- **`d_ff*.v`** — 1/2/3/5/32-bit pipeline registers (`rtl/lib/`).

---

## 3. Unit test benches

Self-checking testbenches live in `sim/unit/`. Each drives known inputs,
compares against expected outputs, prints `pass`/`FAIL` per check, and ends with
a `RESULT <tb> PASS/FAIL` summary. Run everything with:

```powershell
./run_tests.ps1
```

**Common signals in every testbench waveform** (testbench bookkeeping, *not part
of the design*):

- `checks` — an `integer` counter: how many comparisons have run so far. It
  steps up `1, 2, 3, …` as the test progresses (e.g. `tb_ALU` ends at 18).
- `errors` — an `integer` counter: how many comparisons **failed** (got ≠
  expected). It stays `0` for a fully passing test; any non-zero value flags a bug.

Because `$dumpvars(0, <tb>)` dumps the whole testbench, these two counters appear
as stair-step traces in the VCD. They're handy as a progress marker (line up
"check #7" with the 7th stimulus) but carry **no hardware meaning** — the real
signals to read are the module's own inputs/outputs listed per test below. To
hide them, dump only the DUT with `$dumpvars(0, <tb>.dut)`.

Each subsection below lists the **DUT signals** you'll see in that test's VCD plus
a **typical input → output** example. Notation: `[n:0]` = bus width, `in` =
stimulus driven by the testbench, `out` = output produced by the module.

| Test bench | Module under test | Checks | Status |
|------------|-------------------|:------:|:------:|
| `tb_ALU` | `ALU` | 18 | PASS |
| `tb_ALUCtrl` | `ALUCtrl` | 18 | PASS |
| `tb_ImmGen` | `ImmGen` | 7 | PASS |
| `tb_Control` | `Control` | 10 | PASS |
| `tb_BranchUnit` | `BranchUnit` | 10 | PASS |
| `tb_ForwardingUnit` | `ForwardingUnit` | 6 | PASS |
| `tb_HazardDetectionUnit` | `HazardDetectionUnit` | 12 | PASS |
| `tb_Register` | `Register` | 4 | PASS |

A full-pipeline **integration test** (`tb_pipe_fwd`, §4.1) runs on top of these.

### 3.1 `tb_ALU`

**Verifies:** every `ALUCtl` operation from the table in §2.1 — add, sub,
and/or/xor, sll/srl/sra, slt/sltu, bge, mul, div. Includes edge cases like
`sra` on `0x80000000` (sign extension), signed `div(-10/5) = -2`, and the
RISC-V division specials: divide-by-zero → `-1` and `INT_MIN / -1` → `INT_MIN`.

**Signals:**

- `ALUCtl[3:0]` *(in)* — operation selector (see §2.1 table).
- `A[31:0]`, `B[31:0]` *(in)* — the two operands.
- `ALUOut[31:0]` *(out)* — result of the selected operation.
- `zero` *(out)* — equality/zero flag (unused by the datapath; ignore).

**Typical inputs → outputs (with `ALUCtl` code per operation):**

| Operation | `ALUCtl` | `A` | `B` | `ALUOut` |
|-----------|:--------:|-----|-----|----------|
| add  | `0010` | 7 | 5 | 12 |
| sub  | `0110` | 7 | 5 | 2 |
| sub (bne path) | `1111` | 7 | 7 | 0 |
| and  | `0000` | 0xFF | 0x0F | 0x0F |
| or   | `0001` | 0xF0 | 0x0F | 0xFF |
| xor  | `0100` | 0xFF | 0x0F | 0xF0 |
| sll  | `0011` | 1 | 4 | 16 |
| srl  | `0101` | 0x80000000 | 1 | 0x40000000 |
| sra  | `1101` | 0x80000000 | 1 | 0xC0000000 |
| slt  | `0111` | -1 | 1 | 1 |
| sltu | `1001` | 0xFFFFFFFF | 1 | 0 |
| bge  | `1010` | 5 | 5 | 1 |
| mul  | `1000` | 3 | 4 | 12 |
| div  | `1011` | -10 | 5 | -2 |

![tb_ALU waveform](images/tb_ALU.png)

### 3.2 `tb_ALUCtrl`

**Verifies:** the full `ALUOp`/`funct3`/`funct7` → `ALUCtl` decode, including
the **mul (`1000`) and div (`1011`)** paths that were previously unreachable,
and sub vs. mul, xor vs. div, sra vs. srl disambiguation.

**Signals:**

- `ALUOp[1:0]` *(in)* — operation class from `Control` (00 ld/st, 01 branch, 10 R, 11 I).
- `funct3[2:0]` *(in)* — instruction `funct3` field.
- `funct7[1:0]` *(in)* — `{inst[30], inst[25]}`: bit1 picks sub/sra, bit0 picks mul/div.
- `ALUCtl[3:0]` *(out)* — decoded ALU operation passed to the ALU.

**Typical inputs → outputs:**

| `ALUOp` | `funct3` | `funct7` | → `ALUCtl` | meaning |
|:-------:|:--------:|:--------:|:----------:|---------|
| `10` | `000` | `00` | `0010` | add |
| `10` | `000` | `10` | `0110` | sub |
| `10` | `000` | `01` | `1000` | mul |
| `10` | `100` | `01` | `1011` | div |
| `10` | `101` | `10` | `1101` | sra |
| `11` | `000` | `00` | `0010` | addi |
| `00` | `xxx` | `xx` | `0010` | lw/sw (address add) |
| `01` | `000` | `00` | `0110` | beq |

![tb_ALUCtrl waveform](images/tb_ALUCtrl.png)

### 3.3 `tb_ImmGen`

**Verifies:** I/S/B/J/U immediate extraction and sign-extension, e.g. `addi …,10`
→ `+10`, a negative I-immediate → `-1`, the shifted B/J offsets, and the U-type
`lui`/`auipc` form `{inst[31:12], 12'b0}`.

**Signals:**

- `inst[31:0]` *(in)* — the full instruction word (opcode selects the format).
- `imm[31:0]` *(out, signed)* — extracted, sign-extended immediate (B/J already `<<1`).

**Typical inputs → outputs:**

| Instruction | `inst` | → `imm` |
|-------------|--------|:-------:|
| `addi x1,x0,10` (I) | `0x00A00093` | `+10` |
| I-type, max negative imm | `inst[31:20]=0xFFF` | `-1` |
| `sw` with offset 8 (S) | imm fields = 8 | `+8` |
| branch, offset 8 (B) | imm fields = 8 | `+8` |
| `jal`, offset 16 (J) | imm fields = 16 | `+16` |

![tb_ImmGen waveform](images/tb_ImmGen.png)

### 3.4 `tb_Control`

**Verifies:** the control-line bundle for every supported opcode
(R, I, lw, sw, branch, jal, jalr, lui, auipc) plus the all-zero default for
unknown opcodes.

**Signals:**

- `opcode[6:0]` *(in)* — the instruction opcode being decoded.
- `regWrite, memRead, memWrite, memtoReg, ALUSrc, branch, jal, jalr` *(out)* — control lines.
- `ALUOp[1:0]` *(out)* — ALU operation class for `ALUCtrl`.
- `bus[9:0]` *(tb)* — all the control lines packed together for one-shot comparison
  (`{ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr}`).

**Typical inputs → outputs** (`bus` = the packed control lines above):

| Instruction | `opcode` | → `bus[9:0]` | key lines set |
|-------------|----------|:------------:|---------------|
| R-type | `0110011` | `0010001000` | regWrite, ALUOp=10 |
| I-type | `0010011` | `1010001100` | ALUSrc, regWrite, ALUOp=11 |
| lw     | `0000011` | `1111000000` | ALUSrc, memtoReg, regWrite, memRead |
| sw     | `0100011` | `1000100000` | ALUSrc, memWrite |
| branch | `1100011` | `0000010100` | branch, ALUOp=01 |
| jal    | `1101111` | `0010001110` | regWrite, jal |
| jalr   | `1100111` | `1010001101` | ALUSrc, regWrite, jalr |

![tb_Control waveform](images/tb_Control.png)

### 3.5 `tb_BranchUnit`

**Verifies:** all six branch conditions (`beq, bne, blt, bge, bltu, bgeu`),
including signed vs. unsigned comparison behaviour (`-1 < 1` signed, but
`big > 1` unsigned).

**Signals:**

- `funct3[2:0]` *(in)* — selects the branch type (beq/bne/blt/bge/bltu/bgeu).
- `rs1[31:0]`, `rs2[31:0]` *(in)* — the two register values being compared.
- `taken` *(out)* — `1` when the branch condition holds.

**Typical inputs → outputs:**

| Branch | `funct3` | `rs1` | `rs2` | → `taken` |
|--------|:--------:|-------|-------|:---------:|
| beq  | `000` | 5 | 5 | 1 |
| bne  | `001` | 5 | 6 | 1 |
| blt  | `100` | -1 | 1 | 1 (signed) |
| bge  | `101` | 5 | 5 | 1 |
| bltu | `110` | 1 | 0xFFFFFFFF | 1 (unsigned) |
| bgeu | `111` | 0xFFFFFFFF | 1 | 1 (unsigned) |

![tb_BranchUnit waveform](images/tb_BranchUnit.png)

### 3.6 `tb_ForwardingUnit`

**Verifies:** no-forward, EX/MEM → A, EX/MEM → B, MEM/WB → A, MEM-over-WB
priority when both stages target the same register, and the `x0` guard.

**Signals:**

- `EX_rs1[4:0]`, `EX_rs2[4:0]` *(in)* — source registers of the EX-stage instruction.
- `MEM_rd[4:0]`, `WB_rd[4:0]` *(in)* — destination registers in MEM and WB stages.
- `MEM_regWrite`, `WB_regWrite` *(in)* — whether those stages will write a register.
- `forwardA[1:0]`, `forwardB[1:0]` *(out)* — mux selects: `00` regfile, `10` EX/MEM, `01` MEM/WB.

**Typical inputs → outputs:**

| Scenario | `EX_rs1` | `MEM_rd` | `WB_rd` | → `forwardA` |
|----------|:--------:|:--------:|:-------:|:------------:|
| no hazard | 1 | 3 | 4 | `00` (regfile) |
| EX/MEM result needed | 3 | 3 | 4 | `10` (EX/MEM) |
| MEM/WB result needed | 4 | 3 | 4 | `01` (MEM/WB) |
| both match → MEM wins | 5 | 5 | 5 | `10` (priority) |
| source is `x0` | 0 | 0 | 0 | `00` (never forward) |

![tb_ForwardingUnit waveform](images/tb_ForwardingUnit.png)

### 3.7 `tb_HazardDetectionUnit`

**Verifies:** load-use stalls for R-type/store/branch consumers; the branch/
`jalr` operand stalls for producers still in EX, MEM or WB (since these are
resolved in ID with no forwarding); that `jalr` ignores `rs2` dependencies; plus
the no-stall cases (EX not a load, no register dependency, `EX_rd == x0`).

**Signals:**

- `ID_rs1[4:0]`, `ID_rs2[4:0]` *(in)* — source registers of the instruction in ID.
- `EX_rd[4:0]`, `MEM_rd[4:0]`, `WB_rd[4:0]` *(in)* — destination registers in EX/MEM/WB.
- `EX_regWrite`, `MEM_regWrite`, `WB_regWrite` *(in)* — whether each stage writes a register.
- `EX_memRead` *(in)* — `1` when the EX-stage instruction is a load.
- `ID_opcode[6:0]` *(in)* — opcode of the ID-stage consumer (used to spot branch/`jalr`).
- `stall` *(out)* — `1` inserts a one-cycle bubble (load-use *or* branch/`jalr` operand hazard).

**Typical inputs → outputs:**

| Scenario | `EX_memRead` | producer stage | `ID` consumer | → `stall` |
|----------|:------------:|:--------------:|:-------------:|:---------:|
| load then dependent op | 1 | EX `rd=5` | R-type uses 5 | 1 |
| no dependency | 1 | EX `rd=5` | uses 1, 2 | 0 |
| EX is not a load | 0 | EX `rd=5` | R-type uses 5 | 0 (forwarding handles it) |
| `EX_rd == x0` | 1 | EX `rd=0` | uses 0 | 0 |
| branch needs in-flight reg | 0 | MEM `rd=5` | `beq` uses 5 | 1 (no fwd into ID) |
| `jalr` ignores `rs2` dep | 0 | EX `rd=5` | `jalr` `rs2=5` | 0 (`jalr` has no `rs2`) |

![tb_HazardDetectionUnit waveform](images/tb_HazardDetectionUnit.png)

### 3.8 `tb_Register`

**Verifies:** reset value (`x2 = 128`), a write-then-read round trip
(`x5 = 42`), and that writes to `x0` leave it at 0.

**Signals:**

- `clk` *(in)* — clock; writes happen on the rising edge.
- `rst` *(in)* — **active-low** init (when low, the file resets, `x2`→128).
- `regWrite` *(in)* — write enable.
- `readReg1[4:0]`, `readReg2[4:0]` *(in)* — register addresses to read.
- `writeReg[4:0]`, `writeData[31:0]` *(in)* — destination register and value to write.
- `readData1[31:0]`, `readData2[31:0]` *(out)* — read-port outputs (`x0` always reads 0).

**Typical inputs → outputs:**

| Action | inputs | → output |
|--------|--------|----------|
| read after reset | `readReg1 = 2` | `readData1 = 128` |
| read `x0` | `readReg1 = 0` | `readData1 = 0` |
| write then read | `regWrite=1, writeReg=5, writeData=42` then `readReg1=5` | `readData1 = 42` |
| write to `x0` | `regWrite=1, writeReg=0, writeData=0xDEAD` | `x0` stays `0` |

![tb_Register waveform](images/tb_Register.png)

---

## 4. Full-pipeline simulation

`sim/tb_riscv_sc.v` runs the whole CPU on the program image in
`sw/HazardHandling.DAT`, dumping `build/waves.vcd` and `$monitor`-ing the PC,
forwarding/stall/flush signals, and registers `x1`–`x13`.

![Full pipeline waveform](images/full_pipeline.png)

### 4.1 Forwarding integration test (`tb_pipe_fwd`)

`sim/integration/tb_pipe_fwd.v` instantiates the **whole** `PiplineRiscV` and
runs a tiny program (`sw/test_fwd.DAT`) that depends on back-to-back results, so
it can only pass if data forwarding is wired to the correct pipeline stage:

```
addi x1, x0, 5      ; x1 = 5
addi x2, x1, 3      ; x2 = 8    (needs x1 forwarded from the previous instruction)
addi x3, x2, 4      ; x3 = 12   (needs x2 forwarded)
addi x5, x0, 99     ; x5 = 99   (independent sanity value)
```

The testbench checks `x1=5, x2=8, x3=12, x5=99` via hierarchical reference and
prints `RESULT tb_pipe_fwd PASS/FAIL`. The program is supplied at **run time**
with a plusarg, so the same compiled image can run any program:

```powershell
iverilog -g2012 -o build/pipe_fwd.vvp -s tb_pipe_fwd `
    sim/integration/tb_pipe_fwd.v rtl/core/*.v rtl/mem/*.v rtl/lib/*.v
vvp build/pipe_fwd.vvp +IMEM=sw/test_fwd.DAT
```

This test is what surfaced (and now guards against) the forwarding
stage-alignment bug described in §2.6.
