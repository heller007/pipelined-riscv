`timescale 1ns/1ps
// Unit test: Control - verifies opcode -> control signal decode.
// Bus packing: {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp[1:0], jal, jalr, lui, auipc}
module tb_Control;
    reg  [6:0] opcode;
    wire branch, memRead, memtoReg, memWrite, ALUSrc, regWrite, jal, jalr, lui, auipc;
    wire [1:0] ALUOp;
    integer errors = 0, checks = 0;

    Control dut (.opcode(opcode), .branch(branch), .memRead(memRead), .memtoReg(memtoReg),
                 .ALUOp(ALUOp), .memWrite(memWrite), .ALUSrc(ALUSrc), .regWrite(regWrite),
                 .jal(jal), .jalr(jalr), .lui(lui), .auipc(auipc));

    wire [11:0] bus = {ALUSrc, memtoReg, regWrite, memRead, memWrite, branch, ALUOp, jal, jalr, lui, auipc};

    task check;
        input [255:0] name;
        input [11:0]  exp;
        begin
            #1; checks = checks + 1;
            if (bus !== exp) begin
                errors = errors + 1;
                $display("  FAIL %0s: opcode=%b got=%b exp=%b", name, opcode, bus, exp);
            end else
                $display("  pass %0s = %b", name, bus);
        end
    endtask

    initial begin
        $dumpfile("build/unit/tb_Control.vcd");
        $dumpvars(0, tb_Control);
    end

    initial begin
        opcode=7'b0110011; check("R-type",  12'b001000_10_00_00);
        opcode=7'b0010011; check("I-type",  12'b101000_11_00_00);
        opcode=7'b0100011; check("sw",      12'b100010_00_00_00);
        opcode=7'b0000011; check("lw",      12'b111100_00_00_00);
        opcode=7'b1100011; check("branch",  12'b000001_01_00_00);
        opcode=7'b1101111; check("jal",     12'b001000_11_10_00);
        opcode=7'b1100111; check("jalr",    12'b101000_11_01_00);
        opcode=7'b0110111; check("lui",     12'b001000_00_00_10);
        opcode=7'b0010111; check("auipc",   12'b001000_00_00_01);
        opcode=7'b0000000; check("default", 12'b000000_00_00_00);

        if (errors == 0) $display("RESULT tb_Control PASS (%0d checks)", checks);
        else             $display("RESULT tb_Control FAIL (%0d of %0d failed)", errors, checks);
        $finish;
    end
endmodule
