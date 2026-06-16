module Control (
    input [6:0] opcode,
    output reg branch,
    output reg memRead,
    output reg memtoReg,
    output reg [1:0] ALUOp,
    output reg memWrite,
    output reg ALUSrc,
    output reg regWrite,
    output reg jal,
    output reg jalr,
    output reg lui,
    output reg auipc
);
    // Bundle order:
    // {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp[1:0], jal, jalr, lui, auipc}
    always@(*) begin
        case(opcode)
            7'b0110011 : {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr, lui, auipc} = 12'b001000_10_00_00; // R-type
            7'b0010011 : {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr, lui, auipc} = 12'b101000_11_00_00; // I-type
            7'b0100011 : {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr, lui, auipc} = 12'b100010_00_00_00; // sw-type
            7'b0000011 : {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr, lui, auipc} = 12'b111100_00_00_00; // lw-type
            7'b1100011 : {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr, lui, auipc} = 12'b000001_01_00_00; // B-type
            7'b1101111 : {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr, lui, auipc} = 12'b001000_11_10_00; // jal-type
            7'b1100111 : {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr, lui, auipc} = 12'b101000_11_01_00; // jalr-type
            7'b0110111 : {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr, lui, auipc} = 12'b001000_00_00_10; // LUI (U-type)
            7'b0010111 : {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr, lui, auipc} = 12'b001000_00_00_01; // AUIPC (U-type)
            default    : {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr, lui, auipc} = 12'b000000_00_00_00;
        endcase
    end
endmodule
