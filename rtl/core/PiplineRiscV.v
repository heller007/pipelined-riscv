module PiplineRiscV (
    input clk,
    input start
);

// Wire declarations
wire [31:0] pc_i, pc_o, NextoPC, instruction, imm_value, writeData, readData1, readData2, B, ALUOut, readData, F_instruction, pc_o_f1, F_imm_value, F_readData1, F_readData2_1, pc_o_f2, F_ALUOut1, F_readData2_2, F_ALUOut2, F_readData, pc_o_f3, pc_o_f4, pc_i_ID, branch_target, jalr_target, ALU_A, ALU_B, Data_mux_out;
wire [31:0] upper_val_id, upper_val_ex, result_ex;
wire [1:0] ALUOp, F_ALUOp, forwardA, forwardB;
wire [3:0] ALUCtl;
wire branch, memRead, memtoReg, memWrite, ALUSrc, regWrite, jalr, jal, F_ALUSrc, F_memRead1, F_memWrite1, F_memtoReg1, F_regWrite1, F_jal1, F_jalr1, F_memRead2, F_memWrite2, F_memtoReg2, F_regWrite2, F_jal3, F_jalr3, F_memtoReg3, F_regWrite3, stall, flush, branch_taken;
wire lui, auipc, is_upper_id, is_upper_ex;
wire [4:0] wr_i_f1, wr_i_f2, wr_i_f3;
wire [1:0] fun7_i_f;
wire [2:0] fun3_i_f;
wire [4:0] rs1_EX, rs2_EX, rs2_MEM;
wire [31:0] mem_write_data;
wire [6:0] ID_opcode;

// Fetch
Adder m_Adder_1 (
    .a(pc_o),
    .b(32'd4),
    .sum(NextoPC)
);

PC m_PC (
    .clk(clk),
    .rst(start),
    .pc_i(stall ? pc_o : pc_i_ID),
    .pc_o(pc_o)
);

InstructionMemory m_InstMem (
    .readAddr(pc_o),
    .inst(instruction)
);

// Flip-flops
d_ff32 ff1_pc_o (
    .clk(clk),
    .reset(start),
    .d(pc_o),
    .q(pc_o_f1)
);

d_ff32 ff_IM (
    .clk(clk),
    .reset(start),
    .d(stall ? F_instruction : (flush ? 32'b0 : instruction)),
    .q(F_instruction)
);

// Decode
Control m_Control (
    .opcode(F_instruction[6:0]),
    .ALUOp(ALUOp),
    .ALUSrc(ALUSrc),
    .branch(branch),
    .memRead(memRead),
    .memWrite(memWrite),
    .memtoReg(memtoReg),
    .regWrite(regWrite),
    .jal(jal),
    .jalr(jalr),
    .lui(lui),
    .auipc(auipc)
);

Register m_Register (
    .clk(clk),
    .rst(start),
    .regWrite(F_regWrite3),
    .readReg1(F_instruction[19:15]),
    .readReg2(F_instruction[24:20]),
    .writeReg(wr_i_f3),
    .writeData(writeData),
    .readData1(readData1),
    .readData2(readData2)
);

ImmGen #(.Width(32)) m_ImmGen (
    .inst(F_instruction),
    .imm(imm_value)
);

// Branch Unit
BranchUnit m_BranchUnit (
    .funct3(F_instruction[14:12]),
    .rs1_data(readData1),
    .rs2_data(readData2),
    .branch_taken(branch_taken)
);

// Branch / JAL target calculation.
// ImmGen already returns B-type/J-type immediates pre-shifted (byte offset),
// so the PC-relative target is just PC + imm (no extra ShiftLeftOne).
Adder m_BranchAdder (
    .a(pc_o_f1),
    .b(imm_value),
    .sum(branch_target)
);

// JALR target calculation
Adder m_JalrAdder (
    .a(readData1),
    .b(imm_value),
    .sum(jalr_target)
);

// LUI / AUIPC writeback value (computed in ID):
//   LUI   -> imm (upper immediate)
//   AUIPC -> PC + imm  (reuses the branch target adder = pc_o_f1 + imm)
assign upper_val_id = auipc ? branch_target : imm_value;
assign is_upper_id  = lui | auipc;

// PC selection
wire PC_sel_ID;
assign PC_sel_ID = jalr | jal | (branch & branch_taken);

assign flush = PC_sel_ID;

Mux3to1 #(.size(32)) m_PCMux (
    .sel({jalr, jal | (branch & branch_taken)}),
    .s0(NextoPC),
    .s1(branch_target),
    .s2(jalr_target & 32'hFFFFFFFE),
    .out(pc_i_ID)
);

// Hazard Detection Unit
assign ID_opcode = F_instruction[6:0];

HazardDetectionUnit m_HazardDetection (
    .ID_rs1(F_instruction[19:15]),
    .ID_rs2(F_instruction[24:20]),
    .EX_rd(wr_i_f1),
    .MEM_rd(wr_i_f2),
    .WB_rd(wr_i_f3),
    .EX_regWrite(F_regWrite1),
    .MEM_regWrite(F_regWrite2),
    .WB_regWrite(F_regWrite3),
    .EX_memRead(F_memRead1),
    .ID_opcode(ID_opcode),
    .stall(stall)
);

// Flip-flops
d_ff5 ff1_wr (
    .clk(clk),
    .reset(start),
    .d(F_instruction[11:7]),
    .q(wr_i_f1)
);

d_ff2 ff_aluCtrl_fun7 (
    .clk(clk),
    .reset(start),
    .d({F_instruction[30], F_instruction[25]}),
    .q(fun7_i_f)
);

d_ff3 ff_aluCtrl_fun14_12 (
    .clk(clk),
    .reset(start),
    .d(F_instruction[14:12]),
    .q(fun3_i_f)
);

d_ff32 ff_immGen (
    .clk(clk),
    .reset(start),
    .d(imm_value),
    .q(F_imm_value)
);

d_ff32 ff_rd1 (
    .clk(clk),
    .reset(start),
    .d(readData1),
    .q(F_readData1)
);

d_ff32 ff1_rd2 (
    .clk(clk),
    .reset(start),
    .d(readData2),
    .q(F_readData2_1)
);

d_ff32 ff2_pc_o (
    .clk(clk),
    .reset(start),
    .d(pc_o_f1),
    .q(pc_o_f2)
);

d_ff2 ff_AluOp (
    .clk(clk),
    .reset(start),
    .d(stall ? 2'b00 : ALUOp),
    .q(F_ALUOp)
);

d_ff ff_ALUSrc (
    .clk(clk),
    .reset(start),
    .d(stall ? 1'b0 : ALUSrc),
    .q(F_ALUSrc)
);

d_ff ff1_memRead (
    .clk(clk),
    .reset(start),
    .d(stall ? 1'b0 : memRead),
    .q(F_memRead1)
);

d_ff ff1_memWrite (
    .clk(clk),
    .reset(start),
    .d(stall ? 1'b0 : memWrite),
    .q(F_memWrite1)
);

d_ff ff1_memtoReg (
    .clk(clk),
    .reset(start),
    .d(stall ? 1'b0 : memtoReg),
    .q(F_memtoReg1)
);

d_ff ff1_regWrite (
    .clk(clk),
    .reset(start),
    .d(stall ? 1'b0 : regWrite),
    .q(F_regWrite1)
);

d_ff ff1_jal (
    .clk(clk),
    .reset(start),
    .d(stall ? 1'b0 : jal),
    .q(F_jal1)
);

d_ff ff1_jalr (
    .clk(clk),
    .reset(start),
    .d(stall ? 1'b0 : jalr),
    .q(F_jalr1)
);

d_ff5 ff_rs1_EX (
    .clk(clk),
    .reset(start),
    .d(F_instruction[19:15]),
    .q(rs1_EX)
);

d_ff5 ff_rs2_EX (
    .clk(clk),
    .reset(start),
    .d(F_instruction[24:20]),
    .q(rs2_EX)
);

// Execute
ALUCtrl m_ALUCtrl (
    .ALUOp(F_ALUOp),
    .funct7(fun7_i_f),
    .funct3(fun3_i_f),
    .ALUCtl(ALUCtl)
);

// Forwarding Unit
ForwardingUnit m_ForwardingUnit (
    .EX_rs1(rs1_EX),
    .EX_rs2(rs2_EX),
    .MEM_rd(wr_i_f2),
    .WB_rd(wr_i_f3),
    .MEM_regWrite(F_regWrite2),
    .WB_regWrite(F_regWrite3),
    .forwardA(forwardA),
    .forwardB(forwardB)
);

// Forwarding Muxes.
// rs1: forward then feed the ALU directly.
Mux3to1 #(.size(32)) m_ForwardA (
    .sel(forwardA),
    .s0(F_readData1),
    .s1(writeData),
    .s2(F_ALUOut1),
    .out(ALU_A)
);

// rs2: forward FIRST (B), then ALUSrc selects immediate vs. forwarded register,
// so the immediate is never clobbered by a (spurious) rs2 forward on I-type.
Mux3to1 #(.size(32)) m_ForwardB (
    .sel(forwardB),
    .s0(F_readData2_1),
    .s1(writeData),
    .s2(F_ALUOut1),
    .out(B)
);

Mux2to1 #(.size(32)) m_Mux_ALU (
    .sel(F_ALUSrc),
    .s0(B),
    .s1(F_imm_value),
    .out(ALU_B)
);

ALU m_ALU (
    .ALUCtl(ALUCtl),
    .A(ALU_A),
    .B(ALU_B),
    .ALUOut(ALUOut),
    .zero()
);

// LUI/AUIPC: carry the precomputed upper value into EX and substitute it for
// the ALU result, so the normal MEM/WB pipeline and forwarding handle it.
d_ff32 ff_upper_val (
    .clk(clk),
    .reset(start),
    .d(upper_val_id),
    .q(upper_val_ex)
);

d_ff ff_is_upper (
    .clk(clk),
    .reset(start),
    .d(stall ? 1'b0 : is_upper_id),
    .q(is_upper_ex)
);

// EX-stage result that feeds the EX/MEM register (and therefore forwarding):
//   LUI/AUIPC -> precomputed upper value
//   jal/jalr  -> link address (PC + 4) so the link register forwards correctly
//   otherwise -> ALU output
assign result_ex = is_upper_ex      ? upper_val_ex
                 : (F_jal1 | F_jalr1) ? (pc_o_f2 + 32'd4)
                 : ALUOut;

// FlipFlops
d_ff5 ff2_wr (
    .clk(clk),
    .reset(start),
    .d(wr_i_f1),
    .q(wr_i_f2)
);

d_ff32 ff2_rd2 (
    .clk(clk),
    .reset(start),
    .d(F_readData2_1),
    .q(F_readData2_2)
);

d_ff32 ff1_ALUOut (
    .clk(clk),
    .reset(start),
    .d(result_ex),
    .q(F_ALUOut1)
);

d_ff ff2_memRead (
    .clk(clk),
    .reset(start),
    .d(F_memRead1),
    .q(F_memRead2)
);

d_ff ff2_memWrite (
    .clk(clk),
    .reset(start),
    .d(F_memWrite1),
    .q(F_memWrite2)
);

d_ff ff2_memtoReg (
    .clk(clk),
    .reset(start),
    .d(F_memtoReg1),
    .q(F_memtoReg2)
);

d_ff ff2_regWrite (
    .clk(clk),
    .reset(start),
    .d(F_regWrite1),
    .q(F_regWrite2)
);

d_ff5 ff_rs2_MEM (
    .clk(clk),
    .reset(start),
    .d(rs2_EX),
    .q(rs2_MEM)
);

d_ff32 ff3_pc_o (
    .clk(clk),
    .reset(start),
    .d(pc_o_f2),
    .q(pc_o_f3)
);

// Memory
assign mem_write_data = (F_memWrite2 && F_regWrite2 && (wr_i_f2 == rs2_MEM) && (wr_i_f2 != 0)) ? F_ALUOut1 :
                        (F_memWrite2 && F_regWrite3 && (wr_i_f3 == rs2_MEM) && (wr_i_f3 != 0)) ? writeData :
                        F_readData2_2;

DataMemory m_DataMemory (
    .rst(start),
    .clk(clk),
    .memWrite(F_memWrite2),
    .memRead(F_memRead2),
    .address(F_ALUOut1),
    .writeData(mem_write_data),
    .readData(readData)
);

// FlipFlops
d_ff5 ff3_wr (
    .clk(clk),
    .reset(start),
    .d(wr_i_f2),
    .q(wr_i_f3)
);

d_ff ff3_memtoReg (
    .clk(clk),
    .reset(start),
    .d(F_memtoReg2),
    .q(F_memtoReg3)
);

d_ff ff3_regWrite (
    .clk(clk),
    .reset(start),
    .d(F_regWrite2),
    .q(F_regWrite3)
);

d_ff32 ff2_ALUOut (
    .clk(clk),
    .reset(start),
    .d(F_ALUOut1),
    .q(F_ALUOut2)
);

d_ff32 ff_readData (
    .clk(clk),
    .reset(start),
    .d(readData),
    .q(F_readData)
);

d_ff ff3_jal (
    .clk(clk),
    .reset(start),
    .d(F_jal1),
    .q(F_jal3)
);

d_ff ff3_jalr (
    .clk(clk),
    .reset(start),
    .d(F_jalr1),
    .q(F_jalr3)
);

d_ff32 ff4_pc_o (
    .clk(clk),
    .reset(start),
    .d(pc_o_f3),
    .q(pc_o_f4)
);

// WriteBack
Mux2to1 #(.size(32)) m_Mux_WriteData (
    .sel(F_memtoReg3),
    .s0(F_ALUOut2),
    .s1(F_readData),
    .out(Data_mux_out)
);

Mux2to1 writeback_Mux (
    .sel(F_jal3 | F_jalr3),
    .s0(Data_mux_out),
    .s1(pc_o_f4 + 32'd4),
    .out(writeData)
);

endmodule
