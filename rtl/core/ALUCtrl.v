module ALUCtrl (
    input [1:0] ALUOp,
    input [1:0] funct7,   // funct7[1]=inst[30] (sub/sra), funct7[0]=inst[25] (M-ext mul/div)
    input [2:0] funct3,
    output reg [3:0] ALUCtl
);
   always@(*) begin
    case(ALUOp)
        //R-type and I-type
        2'b10, 2'b11 : begin
            case(funct3) 
                3'b000 : if(ALUOp == 2'b11) begin ALUCtl = 4'b0010; end //addi (jalr) 
                    else begin 
                        if (funct7[0]) ALUCtl = 4'b1000; //mul
                        else if (funct7[1]) ALUCtl = 4'b0110; //sub
                        else ALUCtl = 4'b0010; //add
                    end
                3'b111 : ALUCtl = 4'b0000; //and (i)
                3'b110 : ALUCtl = 4'b0001; //or (i)
                3'b001 : ALUCtl = 4'b0011; //sll (i)
                3'b010 : ALUCtl = 4'b0111; //slt (i)
                3'b011 : ALUCtl = 4'b1001; //sltu (i)
                3'b100 : ALUCtl = (ALUOp == 2'b10 && funct7[0]) ? 4'b1011 : 4'b0100; //div (R-type) else xor/xori
                3'b101 : ALUCtl = funct7[1] ? 4'b1101 : 4'b0101; //sra or srl (i)
                default: ALUCtl = 4'b0;
            endcase
        end
        2'b00 : begin ALUCtl = 4'b0010; end //lw and sw
        2'b01 : begin
            case(funct3)
                3'b000 : ALUCtl = 4'b0110; //beq (sub)
                3'b001 : ALUCtl = 4'b1111; //bne (sub)
                3'b100 : ALUCtl = 4'b0111; //blt (slt)
                3'b101 : ALUCtl = 4'b1010; //bge
                default: ALUCtl = 4'b0;
            endcase
        end
        default: ALUCtl = 4'b0; 
    endcase
   end
endmodule