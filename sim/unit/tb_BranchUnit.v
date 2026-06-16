`timescale 1ns/1ps
// Unit test: BranchUnit - verifies every branch condition (funct3).
module tb_BranchUnit;
    reg  [2:0]  funct3;
    reg  [31:0] rs1, rs2;
    wire        taken;
    integer errors = 0, checks = 0;

    BranchUnit dut (.funct3(funct3), .rs1_data(rs1), .rs2_data(rs2), .branch_taken(taken));

    task check;
        input [255:0] name;
        input         exp;
        begin
            #1; checks = checks + 1;
            if (taken !== exp) begin
                errors = errors + 1;
                $display("  FAIL %0s: f3=%b rs1=%h rs2=%h got=%b exp=%b",
                         name, funct3, rs1, rs2, taken, exp);
            end else
                $display("  pass %0s = %b", name, taken);
        end
    endtask

    initial begin
        $dumpfile("build/unit/tb_BranchUnit.vcd");
        $dumpvars(0, tb_BranchUnit);
    end

    initial begin
        funct3=3'b000; rs1=32'd5;        rs2=32'd5; check("beq  eq",   1'b1);
        funct3=3'b000; rs1=32'd5;        rs2=32'd6; check("beq  ne",   1'b0);
        funct3=3'b001; rs1=32'd5;        rs2=32'd6; check("bne  ne",   1'b1);
        funct3=3'b001; rs1=32'd5;        rs2=32'd5; check("bne  eq",   1'b0);
        funct3=3'b100; rs1=32'hFFFFFFFF; rs2=32'd1; check("blt  -1<1", 1'b1);
        funct3=3'b100; rs1=32'd5;        rs2=32'd1; check("blt  5<1",  1'b0);
        funct3=3'b101; rs1=32'd5;        rs2=32'd5; check("bge  5>=5", 1'b1);
        funct3=3'b101; rs1=32'hFFFFFFFF; rs2=32'd1; check("bge  -1>=1",1'b0);
        funct3=3'b110; rs1=32'd1;        rs2=32'hFFFFFFFF; check("bltu 1<big",  1'b1);
        funct3=3'b111; rs1=32'hFFFFFFFF; rs2=32'd1;        check("bgeu big>=1", 1'b1);

        if (errors == 0) $display("RESULT tb_BranchUnit PASS (%0d checks)", checks);
        else             $display("RESULT tb_BranchUnit FAIL (%0d of %0d failed)", errors, checks);
        $finish;
    end
endmodule
