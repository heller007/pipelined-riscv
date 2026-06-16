`timescale 1ns/1ps
// Integration test: back-to-back data forwarding through the full pipeline.
// Program (sw/test_fwd.DAT):
//   addi x1, x0, 5      ; x1 = 5
//   addi x2, x1, 3      ; x2 = 8   (forward x1 from prior instruction)
//   addi x3, x2, 4      ; x3 = 12  (forward x2 from prior instruction)
//   addi x5, x0, 99     ; x5 = 99  (independent)
//   <NOPs>
module tb_pipe_fwd;
    reg clk = 0, start = 0;
    integer errors = 0;

    PiplineRiscV dut (.clk(clk), .start(start));

    always #5 clk = ~clk;

    task chk;
        input [255:0] name;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("  FAIL %0s: got=%0d exp=%0d", name, got, exp);
            end else
                $display("  pass %0s = %0d", name, got);
        end
    endtask

    initial begin
        #20 start = 1;     // release reset
        #300;              // let the program finish + drain
        chk("x1",            dut.m_Register.regs[1], 32'd5);
        chk("x2 (fwd x1)",   dut.m_Register.regs[2], 32'd8);
        chk("x3 (fwd x2)",   dut.m_Register.regs[3], 32'd12);
        chk("x5",            dut.m_Register.regs[5], 32'd99);
        if (errors == 0) $display("RESULT tb_pipe_fwd PASS");
        else             $display("RESULT tb_pipe_fwd FAIL (%0d failed)", errors);
        $finish;
    end
endmodule
