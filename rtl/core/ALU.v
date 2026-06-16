module ALU (
    input [3:0] ALUCtl,
    input [31:0] A, B,
    output reg [31:0] ALUOut,
    output reg zero
);
    always @(*) begin
        case (ALUCtl)
            4'b0010: begin ALUOut = A + B; zero = (ALUOut == 32'b0) ? 1'b1 : 1'b0; end  // add, addi, lw, sw
            4'b0110: begin ALUOut = A - B; zero = (ALUOut == 32'b0) ? 1'b1 : 1'b0; end  // sub, beq
            4'b1111: begin ALUOut = A - B; zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1; end  // sub, bne
            4'b0000: begin ALUOut = A & B; zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1; end  // and, andi
            4'b0001: begin ALUOut = A | B; zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1; end  // or, ori
            4'b0100: begin ALUOut = A ^ B; zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1; end  // xor, xori
            4'b0011: begin ALUOut = A << B[4:0]; zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1; end  // sll, slli
            4'b0101: begin ALUOut = A >> B[4:0]; zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1; end  // srl, srli
            4'b1101: begin ALUOut = $signed(A) >>> B[4:0]; zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1; end  // sra, srai
            4'b0111: begin ALUOut = ($signed(A) < $signed(B)) ? 32'b1 : 32'b0; zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1; end  // slt, slti, blt
            4'b1001: begin ALUOut = (A < B) ? 32'b1 : 32'b0; zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1; end  // sltu, sltui
            4'b1010: begin ALUOut = ($signed(A) >= $signed(B)) ? 32'b1 : 32'b0; zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1; end  // bge
            4'b1000: begin ALUOut = A * B; zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1; end  // mul
            4'b1011: begin                                        // div (signed), RISC-V semantics
                if (B == 32'b0)
                    ALUOut = 32'hFFFFFFFF;                         // divide by zero -> -1
                else if (A == 32'h80000000 && B == 32'hFFFFFFFF)
                    ALUOut = 32'h80000000;                         // signed overflow -> INT_MIN
                else
                    ALUOut = $signed(A) / $signed(B);
                zero = (ALUOut == 32'b0) ? 1'b0 : 1'b1;
            end
            default: begin zero = 1'b0; ALUOut = 32'b0; end
        endcase
    end
endmodule