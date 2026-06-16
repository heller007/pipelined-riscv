`timescale 1ns/1ps
// Unit test: HazardDetectionUnit - load-use stalls + branch/jalr operand stalls.
module tb_HazardDetectionUnit;
    reg  [4:0] ID_rs1, ID_rs2, EX_rd, MEM_rd, WB_rd;
    reg        EX_regWrite, MEM_regWrite, WB_regWrite, EX_memRead;
    reg  [6:0] ID_opcode;
    wire       stall;
    integer errors = 0, checks = 0;

    HazardDetectionUnit dut (.ID_rs1(ID_rs1), .ID_rs2(ID_rs2),
                             .EX_rd(EX_rd), .MEM_rd(MEM_rd), .WB_rd(WB_rd),
                             .EX_regWrite(EX_regWrite), .MEM_regWrite(MEM_regWrite),
                             .WB_regWrite(WB_regWrite), .EX_memRead(EX_memRead),
                             .ID_opcode(ID_opcode), .stall(stall));

    task check;
        input [255:0] name;
        input         exp;
        begin
            #1; checks = checks + 1;
            if (stall !== exp) begin
                errors = errors + 1;
                $display("  FAIL %0s: got=%b exp=%b", name, stall, exp);
            end else
                $display("  pass %0s = %b", name, stall);
        end
    endtask

    // helper to clear all stimulus
    task clear;
        begin
            ID_rs1=0; ID_rs2=0; EX_rd=0; MEM_rd=0; WB_rd=0;
            EX_regWrite=0; MEM_regWrite=0; WB_regWrite=0; EX_memRead=0;
            ID_opcode=7'b0110011;
        end
    endtask

    initial begin
        $dumpfile("build/unit/tb_HazardDetectionUnit.vcd");
        $dumpvars(0, tb_HazardDetectionUnit);
    end

    initial begin
        // ---- load-use hazards (consumer is R-type) ----
        clear; EX_memRead=1; EX_regWrite=1; EX_rd=5; ID_rs1=5; ID_rs2=2; ID_opcode=7'b0110011; check("load-use rs1 (R)", 1'b1);
        clear; EX_memRead=1; EX_regWrite=1; EX_rd=5; ID_rs1=1; ID_rs2=5; ID_opcode=7'b0110011; check("load-use rs2 (R)", 1'b1);
        clear; EX_memRead=1; EX_regWrite=1; EX_rd=5; ID_rs1=1; ID_rs2=2; ID_opcode=7'b0110011; check("no dependency",    1'b0);
        clear; EX_regWrite=1; EX_rd=5; ID_rs1=5; ID_rs2=2; ID_opcode=7'b0110011;               check("ALU dep (forwarded, no stall)", 1'b0);
        clear; EX_memRead=1; EX_regWrite=1; EX_rd=0; ID_rs1=0; ID_rs2=2; ID_opcode=7'b0110011; check("EX_rd = x0",       1'b0);

        // ---- branch operand hazards (resolved in ID, must stall) ----
        clear; ID_opcode=7'b1100011; ID_rs1=5; ID_rs2=2; EX_regWrite=1; EX_rd=5;  check("branch dep in EX",  1'b1);
        clear; ID_opcode=7'b1100011; ID_rs1=5; ID_rs2=2; MEM_regWrite=1; MEM_rd=2; check("branch dep in MEM", 1'b1);
        clear; ID_opcode=7'b1100011; ID_rs1=5; ID_rs2=2; WB_regWrite=1; WB_rd=5;  check("branch dep in WB",  1'b1);
        clear; ID_opcode=7'b1100011; ID_rs1=5; ID_rs2=2; EX_regWrite=1; EX_rd=9;  check("branch no dep",     1'b0);

        // ---- jalr operand hazard (uses rs1 only) ----
        clear; ID_opcode=7'b1100111; ID_rs1=7; MEM_regWrite=1; MEM_rd=7; check("jalr dep rs1 in MEM", 1'b1);
        clear; ID_opcode=7'b1100111; ID_rs1=1; ID_rs2=7; EX_regWrite=1; EX_rd=7; check("jalr ignores rs2", 1'b0); // rs2 match must NOT stall jalr
        clear; ID_opcode=7'b1100111; ID_rs1=7; WB_regWrite=1; WB_rd=3; check("jalr no dep", 1'b0);

        if (errors == 0) $display("RESULT tb_HazardDetectionUnit PASS (%0d checks)", checks);
        else             $display("RESULT tb_HazardDetectionUnit FAIL (%0d of %0d failed)", errors, checks);
        $finish;
    end
endmodule
