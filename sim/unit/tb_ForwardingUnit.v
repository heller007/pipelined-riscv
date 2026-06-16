`timescale 1ns/1ps
// Unit test: ForwardingUnit - verifies EX/MEM and MEM/WB forwarding + priority.
// forward code: 00=regfile, 01=WB(writeData), 10=MEM(ALUOut).
module tb_ForwardingUnit;
    reg  [4:0] EX_rs1, EX_rs2, MEM_rd, WB_rd;
    reg        MEM_regWrite, WB_regWrite;
    wire [1:0] forwardA, forwardB;
    integer errors = 0, checks = 0;

    ForwardingUnit dut (.EX_rs1(EX_rs1), .EX_rs2(EX_rs2), .MEM_rd(MEM_rd), .WB_rd(WB_rd),
                        .MEM_regWrite(MEM_regWrite), .WB_regWrite(WB_regWrite),
                        .forwardA(forwardA), .forwardB(forwardB));

    task check;
        input [255:0] name;
        input [1:0]   eA;
        input [1:0]   eB;
        begin
            #1; checks = checks + 1;
            if (forwardA !== eA || forwardB !== eB) begin
                errors = errors + 1;
                $display("  FAIL %0s: gotA=%b gotB=%b expA=%b expB=%b",
                         name, forwardA, forwardB, eA, eB);
            end else
                $display("  pass %0s: A=%b B=%b", name, forwardA, forwardB);
        end
    endtask

    initial begin
        $dumpfile("build/unit/tb_ForwardingUnit.vcd");
        $dumpvars(0, tb_ForwardingUnit);
    end

    initial begin
        EX_rs1=1; EX_rs2=2; MEM_rd=3; WB_rd=4; MEM_regWrite=1; WB_regWrite=1; check("no forward",   2'b00, 2'b00);
        EX_rs1=3; EX_rs2=2; MEM_rd=3; WB_rd=4; MEM_regWrite=1; WB_regWrite=1; check("MEM -> A",     2'b10, 2'b00);
        EX_rs1=1; EX_rs2=3; MEM_rd=3; WB_rd=4; MEM_regWrite=1; WB_regWrite=0; check("MEM -> B",     2'b00, 2'b10);
        EX_rs1=4; EX_rs2=2; MEM_rd=3; WB_rd=4; MEM_regWrite=1; WB_regWrite=1; check("WB -> A",      2'b01, 2'b00);
        EX_rs1=5; EX_rs2=2; MEM_rd=5; WB_rd=5; MEM_regWrite=1; WB_regWrite=1; check("MEM>WB prio",  2'b10, 2'b00);
        EX_rs1=0; EX_rs2=0; MEM_rd=0; WB_rd=0; MEM_regWrite=1; WB_regWrite=1; check("x0 no forward",2'b00, 2'b00);

        if (errors == 0) $display("RESULT tb_ForwardingUnit PASS (%0d checks)", checks);
        else             $display("RESULT tb_ForwardingUnit FAIL (%0d of %0d failed)", errors, checks);
        $finish;
    end
endmodule
