`timescale 1ns/1ps
// Unit test: Register file - verifies reset values, write/read, and x0 hardwired 0.
// Note: rst is active-low (the design initializes registers when ~rst), and x2 resets to 128.
module tb_Register;
    reg         clk, rst, regWrite;
    reg  [4:0]  readReg1, readReg2, writeReg;
    reg  [31:0] writeData;
    wire [31:0] readData1, readData2;
    integer errors = 0, checks = 0;

    Register dut (.clk(clk), .rst(rst), .regWrite(regWrite),
                  .readReg1(readReg1), .readReg2(readReg2), .writeReg(writeReg),
                  .writeData(writeData), .readData1(readData1), .readData2(readData2));

    always #5 clk = ~clk;

    task check;
        input [255:0] name;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            checks = checks + 1;
            if (got !== exp) begin
                errors = errors + 1;
                $display("  FAIL %0s: got=%h exp=%h", name, got, exp);
            end else
                $display("  pass %0s = %h", name, got);
        end
    endtask

    initial begin
        $dumpfile("build/unit/tb_Register.vcd");
        $dumpvars(0, tb_Register);
    end

    initial begin
        clk=0; rst=0; regWrite=0; writeReg=0; writeData=0; readReg1=0; readReg2=0;
        @(posedge clk); #1;        // reset pulse initializes the register file
        rst = 1;                   // release reset

        readReg1=2; #1; check("x2 reset = 128", readData1, 32'd128);
        readReg1=0; #1; check("x0 reads 0",     readData1, 32'd0);

        // write x5 = 42
        @(negedge clk); regWrite=1; writeReg=5; writeData=32'd42;
        @(posedge clk); #1; regWrite=0;
        readReg1=5; #1; check("x5 written = 42", readData1, 32'd42);

        // writing x0 must stay 0
        @(negedge clk); regWrite=1; writeReg=0; writeData=32'hDEAD;
        @(posedge clk); #1; regWrite=0;
        readReg2=0; #1; check("x0 stays 0", readData2, 32'd0);

        if (errors == 0) $display("RESULT tb_Register PASS (%0d checks)", checks);
        else             $display("RESULT tb_Register FAIL (%0d of %0d failed)", errors, checks);
        $finish;
    end
endmodule
