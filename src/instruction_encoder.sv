
package instruction_encoder;

    import cpuPkg::*;

   function logic [7:0] encode_r(logic [1:0] rs, logic [1:0] rd, cpu_op instruction); // ADD, SUB, AND, OR, XOR, CMP
      logic [7:0] instruct;
      
      instruct[3:2] = rd;
      instruct[1:0] = rs;

      case(instruction)
        ADD: instruct[7:4] = 4'b0001;
        SUB: instruct[7:4] = 4'b0010;
        AND: instruct[7:4] = 4'b0011;
        OR: instruct[7:4] = 4'b0100;
        XOR: instruct[7:4] = 4'b0101;
        CMP: instruct[7:4] = 4'b0000;
      endcase

      return instruct;
   endfunction

   function logic [7:0] encode_i(logic [1:0] rd, logic [1:0] imm, cpu_op instruction); // ADDI, SUBI, ANDI, ORI, XORI
      logic [7:0] instruct;
      
      instruct[3:2] = rd;
      instruct[1:0] = imm;

      case(instruction)
        ADDI: instruct[7:4] = 4'b1001;
        SUBI: instruct[7:4] = 4'b1010;
        ANDI: instruct[7:4] = 4'b1011;
        ORI: instruct[7:4] = 4'b1100;
        XORI: instruct[7:4] = 4'b1101;
      endcase

      return instruct;

   endfunction


   function logic [7:0] encode_mem(logic [1:0] rd, logic [1:0] rm, cpu_op instruction); // LW, SW
      logic [7:0] instruct;
      
      instruct[3:2] = rd;
      instruct[1:0] = rm;

      case(instruction)
        LW: instruct[7:4] = 4'b1110;
        SW: instruct[7:4] = 4'b1111;
      endcase

      return instruct;

   endfunction

   function logic [7:0] encode_shift(logic [1:0] rd, logic [1:0] mode); // SHIFT
      logic [7:0] instruct;
      
      instruct[3:2] = rd;
      instruct[1:0] = mode;

      instruct[7:4] = 4'b1000;

      return instruct;

   endfunction

   function logic [7:0] encode_branch(logic [3:0] targetField, cpu_op instruction); // JE, JL
      logic [7:0] instruct;

      instruct[3:0] = targetField;

      case(instruction)
        JE: instruct[7:4] = 4'b0110;
        JL: instruct[7:4] = 4'b0111;
      endcase
   endfunction

   return instruct;
endpackage








