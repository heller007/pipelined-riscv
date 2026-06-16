`timescale 1ns/1ps
// Unit test: ImmGen - verifies I/S/B/J immediate extraction & sign-extension.
module tb_ImmGen;
    reg  [31:0] inst;
    wire signed [31:0] imm;
    integer errors = 0, checks = 0;

    ImmGen #(.Width(32)) dut (.inst(inst), .imm(imm));

    task check;
        input [255:0]      name;
        input signed [31:0] exp;
        begin
            #1; checks = checks + 1;
            if (imm !== exp) begin
                errors = errors + 1;
                $display("  FAIL %0s: inst=%h got=%0d exp=%0d", name, inst, imm, exp);
            end else
                $display("  pass %0s = %0d", name, imm);
        end
    endtask

    initial begin
        $dumpfile("build/unit/tb_ImmGen.vcd");
        $dumpvars(0, tb_ImmGen);
    end

    initial begin
        // I-type: addi x1,x0,10  (opcode 0010011)  imm=+10
        inst = {12'd10, 5'd0, 3'b000, 5'd1, 7'b0010011};            check("I-type +10", 32'sd10);
        // I-type: negative immediate (0xFFF) -> -1
        inst = {12'hFFF, 5'd0, 3'b000, 5'd1, 7'b0010011};           check("I-type -1",  -32'sd1);
        // S-type: sw, imm=+8  (opcode 0100011) imm[11:5]=0, imm[4:0]=01000
        inst = {7'b0000000, 5'd1, 5'd2, 3'b010, 5'b01000, 7'b0100011}; check("S-type +8", 32'sd8);
        // B-type: imm=+8 (opcode 1100011)
        // {imm12, imm10:5, rs2, rs1, funct3, imm4:1, imm11, opcode}
        inst = {1'b0, 6'b000000, 5'd1, 5'd2, 3'b000, 4'b0100, 1'b0, 7'b1100011}; check("B-type +8", 32'sd8);
        // J-type: imm=+16 (opcode 1101111)
        // {imm20, imm10:1, imm11, imm19:12, rd, opcode}
        inst = {1'b0, 10'b0000001000, 1'b0, 8'b00000000, 5'd1, 7'b1101111};      check("J-type +16", 32'sd16);
        // U-type: LUI x1, 0xABCDE -> imm = 0xABCDE000 (opcode 0110111)
        inst = {20'hABCDE, 5'd1, 7'b0110111};                                    check("U-type LUI", 32'hABCDE000);
        // U-type: AUIPC x1, 0x00001 -> imm = 0x00001000 (opcode 0010111)
        inst = {20'h00001, 5'd1, 7'b0010111};                                    check("U-type AUIPC", 32'h00001000);

        if (errors == 0) $display("RESULT tb_ImmGen PASS (%0d checks)", checks);
        else             $display("RESULT tb_ImmGen FAIL (%0d of %0d failed)", errors, checks);
        $finish;
    end
endmodule
