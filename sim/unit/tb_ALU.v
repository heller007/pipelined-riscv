`timescale 1ns/1ps
// Unit test: ALU - verifies every ALUCtl operation.
module tb_ALU;
    reg  [3:0]  ALUCtl;
    reg  [31:0] A, B;
    wire [31:0] ALUOut;
    wire        zero;
    integer errors = 0, checks = 0;

    ALU dut (.ALUCtl(ALUCtl), .A(A), .B(B), .ALUOut(ALUOut), .zero(zero));

    task check;
        input [255:0] name;
        input [31:0]  exp;
        begin
            #1; checks = checks + 1;
            if (ALUOut !== exp) begin
                errors = errors + 1;
                $display("  FAIL %0s: ALUCtl=%b A=%h B=%h got=%h exp=%h",
                         name, ALUCtl, A, B, ALUOut, exp);
            end else
                $display("  pass %0s = %h", name, ALUOut);
        end
    endtask

    initial begin
        $dumpfile("build/unit/tb_ALU.vcd");
        $dumpvars(0, tb_ALU);
    end

    initial begin
        ALUCtl=4'b0010; A=32'd7;          B=32'd5; check("add",            32'd12);
        ALUCtl=4'b0110; A=32'd7;          B=32'd5; check("sub",            32'd2);
        ALUCtl=4'b1111; A=32'd7;          B=32'd7; check("sub(bne path)",  32'd0);
        ALUCtl=4'b0000; A=32'hFF;         B=32'h0F; check("and",           32'h0F);
        ALUCtl=4'b0001; A=32'hF0;         B=32'h0F; check("or",            32'hFF);
        ALUCtl=4'b0100; A=32'hFF;         B=32'h0F; check("xor",           32'hF0);
        ALUCtl=4'b0011; A=32'd1;          B=32'd4; check("sll",            32'd16);
        ALUCtl=4'b0101; A=32'h80000000;   B=32'd1; check("srl",            32'h40000000);
        ALUCtl=4'b1101; A=32'h80000000;   B=32'd1; check("sra",            32'hC0000000);
        ALUCtl=4'b0111; A=32'hFFFFFFFF;   B=32'd1; check("slt(-1<1)",      32'd1);
        ALUCtl=4'b0111; A=32'd5;          B=32'd2; check("slt(5<2)",       32'd0);
        ALUCtl=4'b1001; A=32'hFFFFFFFF;   B=32'd1; check("sltu(big<1)",    32'd0);
        ALUCtl=4'b1010; A=32'd5;          B=32'd5; check("bge(5>=5)",      32'd1);
        ALUCtl=4'b1010; A=32'd2;          B=32'd5; check("bge(2>=5)",      32'd0);
        ALUCtl=4'b1000; A=32'd3;          B=32'd4; check("mul",            32'd12);
        ALUCtl=4'b1011; A=-32'sd10;       B=32'sd5; check("div(-10/5)",   -32'sd2);
        ALUCtl=4'b1011; A=32'sd7;         B=32'sd0; check("div by zero -> -1", 32'hFFFFFFFF);
        ALUCtl=4'b1011; A=32'h80000000;   B=32'hFFFFFFFF; check("div overflow -> INT_MIN", 32'h80000000);

        if (errors == 0) $display("RESULT tb_ALU PASS (%0d checks)", checks);
        else             $display("RESULT tb_ALU FAIL (%0d of %0d failed)", errors, checks);
        $finish;
    end
endmodule
