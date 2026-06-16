module ForwardingUnit (
    input [4:0] EX_rs1, EX_rs2,        // Source registers in EX stage
    input [4:0] MEM_rd, WB_rd,        // Destination registers in MEM and WB stages
    input MEM_regWrite, WB_regWrite,  // Register write enables
    output reg [1:0] forwardA,         // Mux select for ALU input A
    output reg [1:0] forwardB          // Mux select for ALU input B
);
    always @(*) begin
        forwardA = 2'b00;
        forwardB = 2'b00;
        // MEM forwarding (higher priority)
        if (MEM_regWrite && MEM_rd != 0 && MEM_rd == EX_rs1)
            forwardA = 2'b10; // EX/MEM.ALUOut
        if (MEM_regWrite && MEM_rd != 0 && MEM_rd == EX_rs2)
            forwardB = 2'b10;
        // WB forwarding (only if no MEM forwarding)
        if (WB_regWrite && WB_rd != 0 && WB_rd == EX_rs1 && !(MEM_regWrite && MEM_rd != 0 && MEM_rd == EX_rs1))
            forwardA = 2'b01; // MEM/WB.writeData
        if (WB_regWrite && WB_rd != 0 && WB_rd == EX_rs2 && !(MEM_regWrite && MEM_rd != 0 && MEM_rd == EX_rs2))
            forwardB = 2'b01;
    end
endmodule