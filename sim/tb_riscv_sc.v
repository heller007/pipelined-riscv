module tb_riscv_sc;
// Testbench for pipelined RISC-V processor

reg clk;
reg start;

PiplineRiscV riscv_DUT (
    .clk(clk),
    .start(start)
);

// Clock generation: 10ns period (toggle every 5ns)
initial begin
    forever #5 clk = ~clk;
end

// Simulation control
initial begin
    clk = 0;
    start = 0;
    #20 start = 1; // Start CPU after 20ns
    #3000 $finish; // End simulation after 3000ns
end

// Waveform dump (VCD) for GTKWave / Surfer / VaporView
initial begin
    $dumpfile("build/waves.vcd");
    $dumpvars(0, tb_riscv_sc);
end

// Signal assignments for monitoring
wire [31:0] x1, x2, x3, x4, x5, x6, x7, x8, x9, x10, x11, x12, x13, mem123, Instruction, pc_o, imm, F_instruction, ALUOut, F_ALUOut2, writeData, pc_o_f4;
wire [1:0] ALUOp, forwardA, forwardB;
wire F_regWrite1, F_regWrite2, F_regWrite3, regWrite;
wire ALUSrc, F_ALUSrc;
wire [4:0] wr_i_f3;
wire stall, flush;

assign wr_i_f3 = riscv_DUT.wr_i_f3;
assign F_instruction = riscv_DUT.F_instruction;
assign F_ALUOut2 = riscv_DUT.F_ALUOut2;
assign writeData = riscv_DUT.writeData;
assign ALUOp = riscv_DUT.ALUOp;
assign ALUOut = riscv_DUT.ALUOut;
assign regWrite = riscv_DUT.regWrite;
assign F_regWrite1 = riscv_DUT.F_regWrite1;
assign F_regWrite2 = riscv_DUT.F_regWrite2;
assign F_regWrite3 = riscv_DUT.F_regWrite3;
assign ALUSrc = riscv_DUT.ALUSrc;
assign F_ALUSrc = riscv_DUT.F_ALUSrc;
assign stall = riscv_DUT.stall;
assign flush = riscv_DUT.flush;
assign forwardA = riscv_DUT.forwardA;
assign forwardB = riscv_DUT.forwardB;
assign pc_o_f4 = riscv_DUT.pc_o_f4;

// Register values
assign x1 = riscv_DUT.m_Register.regs[1];
assign x2 = riscv_DUT.m_Register.regs[2];
assign x3 = riscv_DUT.m_Register.regs[3];
assign x4 = riscv_DUT.m_Register.regs[4];
assign x5 = riscv_DUT.m_Register.regs[5];
assign x6 = riscv_DUT.m_Register.regs[6];
assign x7 = riscv_DUT.m_Register.regs[7];
assign x8 = riscv_DUT.m_Register.regs[8];
assign x9 = riscv_DUT.m_Register.regs[9];
assign x10 = riscv_DUT.m_Register.regs[10];
assign x11 = riscv_DUT.m_Register.regs[11];
assign x12 = riscv_DUT.m_Register.regs[12];
assign x13 = riscv_DUT.m_Register.regs[13];

// Memory value
assign mem123 = riscv_DUT.m_DataMemory.data_memory[0];

// Pipeline signals
assign Instruction = riscv_DUT.instruction;
assign pc_o = riscv_DUT.pc_o;
assign imm = riscv_DUT.imm_value;

// Optional: Add display statements for debugging
initial begin
    $monitor("Time=%0t clk=%b start=%b pc_o=%h Instruction=%h F_instruction=%h ALUOut=%h F_ALUOut2=%h writeData=%h stall=%b flush=%b forwardA=%b forwardB=%b x1=%h x2=%h mem123=%h",
             $time, clk, start, pc_o, Instruction, F_instruction, ALUOut, F_ALUOut2, writeData, stall, flush, forwardA, forwardB, x1, x2, mem123);
end

endmodule
