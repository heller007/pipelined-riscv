module HazardDetectionUnit (
    input [4:0] ID_rs1, ID_rs2,
    input [4:0] EX_rd, MEM_rd, WB_rd,
    input       EX_regWrite, MEM_regWrite, WB_regWrite,
    input       EX_memRead,
    input [6:0] ID_opcode,
    output reg  stall
);
    reg uses_rs1, uses_rs2;
    reg is_ctrl;   // branch or jalr: resolved in ID with no operand forwarding

    always @(*) begin
        stall    = 1'b0;
        uses_rs1 = 1'b0;
        uses_rs2 = 1'b0;

        case (ID_opcode)
            7'b0110011: begin uses_rs1 = 1'b1; uses_rs2 = 1'b1; end // R-type
            7'b0010011: begin uses_rs1 = 1'b1;                 end // I-type
            7'b0000011: begin uses_rs1 = 1'b1;                 end // load
            7'b0100011: begin uses_rs1 = 1'b1; uses_rs2 = 1'b1; end // store
            7'b1100011: begin uses_rs1 = 1'b1; uses_rs2 = 1'b1; end // branch
            7'b1100111: begin uses_rs1 = 1'b1;                 end // jalr
            default:    begin uses_rs1 = 1'b0; uses_rs2 = 1'b0; end
        endcase

        is_ctrl = (ID_opcode == 7'b1100011) || (ID_opcode == 7'b1100111);

        // 1) Load-use hazard: a load result in EX cannot be forwarded in time.
        if (EX_memRead && EX_rd != 5'd0 &&
            ((uses_rs1 && EX_rd == ID_rs1) || (uses_rs2 && EX_rd == ID_rs2)))
            stall = 1'b1;

        // 2) Branch / JALR are evaluated in ID without operand forwarding, so any
        //    in-flight producer (EX, MEM or WB) of a needed source register
        //    forces a stall until that producer has written back.
        if (is_ctrl) begin
            if (EX_regWrite && EX_rd != 5'd0 &&
                ((uses_rs1 && EX_rd == ID_rs1) || (uses_rs2 && EX_rd == ID_rs2)))
                stall = 1'b1;
            if (MEM_regWrite && MEM_rd != 5'd0 &&
                ((uses_rs1 && MEM_rd == ID_rs1) || (uses_rs2 && MEM_rd == ID_rs2)))
                stall = 1'b1;
            if (WB_regWrite && WB_rd != 5'd0 &&
                ((uses_rs1 && WB_rd == ID_rs1) || (uses_rs2 && WB_rd == ID_rs2)))
                stall = 1'b1;
        end
    end
endmodule
