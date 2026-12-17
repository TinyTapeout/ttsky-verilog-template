import cpuPkg::*;

module alu (
    input logic [7:0] src1, src2,
    input aluOp sel,
    input logic [1:0] mode,        // mode for shift operations
    output logic [7:0] result,
    output logic eq,               // src1 == src2
    output logic lt                // signed src1 < src2
);

    logic [7:0] diff;     // difference between src1 and src2 for comparison
    logic sub_overflow;   // overflow flag for subtraction

    // re-use the subtractor logic for comparison and ALU operations
    assign diff = src1 - src2;
    assign sub_overflow = (src1[7] ^ src2[7]) & (diff[7] ^ src1[7]);

    // datapath only stores these into EQ/LT on a valid CMP in EX
    // other instructions will not update these flags, but they will still be computed
    assign eq = (diff == 8'h00);
    assign lt = diff[7] ^ sub_overflow;

    always_comb begin
        case (sel)
            ADDS: result = src1 + src2;
            SUBS: result = diff;
            ANDS: result = src1 & src2;
            ORS: result = src1 | src2;
            XORS: result = src1 ^ src2;
            SHIFTS: begin
                case (mode)
                    2'b00: result = src1 << 1;              
                    2'b01: result = src1 >> 1;      
                    2'b10: result = $signed(src1) >>> 1;   
                    default: result = 8'h00;
                endcase
            end
            default: result = 8'h00;
        endcase
    end

endmodule
