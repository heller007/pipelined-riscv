`timescale 1ns/1ps
// Unit test: ALUCtrl - verifies ALUOp/funct3/funct7 -> ALUCtl decode.
// funct7[1]=inst[30] (sub/sra), funct7[0]=inst[25] (M-ext mul/div).
module tb_ALUCtrl;
    reg  [1:0] ALUOp;
    reg  [1:0] funct7;
    reg  [2:0] funct3;
    wire [3:0] ALUCtl;
    integer errors = 0, checks = 0;

    ALUCtrl dut (.ALUOp(ALUOp), .funct7(funct7), .funct3(funct3), .ALUCtl(ALUCtl));

    task check;
        input [255:0] name;
        input [3:0]   exp;
        begin
            #1; checks = checks + 1;
            if (ALUCtl !== exp) begin
                errors = errors + 1;
                $display("  FAIL %0s: ALUOp=%b f7=%b f3=%b got=%b exp=%b",
                         name, ALUOp, funct7, funct3, ALUCtl, exp);
            end else
                $display("  pass %0s = %b", name, ALUCtl);
        end
    endtask

    initial begin
        $dumpfile("build/unit/tb_ALUCtrl.vcd");
        $dumpvars(0, tb_ALUCtrl);
    end

    initial begin
        // R-type (ALUOp=10)
        ALUOp=2'b10; funct3=3'b000; funct7=2'b00; check("add",  4'b0010);
        ALUOp=2'b10; funct3=3'b000; funct7=2'b10; check("sub",  4'b0110);
        ALUOp=2'b10; funct3=3'b000; funct7=2'b01; check("mul",  4'b1000);
        ALUOp=2'b10; funct3=3'b111; funct7=2'b00; check("and",  4'b0000);
        ALUOp=2'b10; funct3=3'b110; funct7=2'b00; check("or",   4'b0001);
        ALUOp=2'b10; funct3=3'b100; funct7=2'b00; check("xor",  4'b0100);
        ALUOp=2'b10; funct3=3'b100; funct7=2'b01; check("div",  4'b1011);
        ALUOp=2'b10; funct3=3'b001; funct7=2'b00; check("sll",  4'b0011);
        ALUOp=2'b10; funct3=3'b101; funct7=2'b00; check("srl",  4'b0101);
        ALUOp=2'b10; funct3=3'b101; funct7=2'b10; check("sra",  4'b1101);
        ALUOp=2'b10; funct3=3'b010; funct7=2'b00; check("slt",  4'b0111);
        ALUOp=2'b10; funct3=3'b011; funct7=2'b00; check("sltu", 4'b1001);
        // I-type (ALUOp=11) addi -> add
        ALUOp=2'b11; funct3=3'b000; funct7=2'b00; check("addi", 4'b0010);
        // lw/sw (ALUOp=00) -> add
        ALUOp=2'b00; funct3=3'b010; funct7=2'b00; check("lw/sw", 4'b0010);
        // Branches (ALUOp=01)
        ALUOp=2'b01; funct3=3'b000; funct7=2'b00; check("beq",  4'b0110);
        ALUOp=2'b01; funct3=3'b001; funct7=2'b00; check("bne",  4'b1111);
        ALUOp=2'b01; funct3=3'b100; funct7=2'b00; check("blt",  4'b0111);
        ALUOp=2'b01; funct3=3'b101; funct7=2'b00; check("bge",  4'b1010);

        if (errors == 0) $display("RESULT tb_ALUCtrl PASS (%0d checks)", checks);
        else             $display("RESULT tb_ALUCtrl FAIL (%0d of %0d failed)", errors, checks);
        $finish;
    end
endmodule
