import cpuPkg::*;


class cpu_retire_trans;
    // Current instruction: PC & instruction
    logic [7:0] currPC, currInstruct;
    cpu_op InstructOp;

    // Next Instruction PC
    logic [7:0] nextPC;

    // Register write - reg idx, data
    logic [1:0] rs, rd;
    logic [7:0] rsValue; // Rs register value or immediate value
    logic [7:0] rdResult;

    logic memWriteFlag, regWriteFlag;

    // mem write - mem idx, write or read, data
    logic [1:0] memAddr;
    logic [7:0] memData; // Value written, if write, otherwise value read, if read

    logic eq, lt;
    const int ID;
    static int nextID = 1;



    function new(logic [7:0] currPC, logic [7:0] currInstruct, logic [7:0] nextPC, logic [1:0] rs, logic [1:0] rd, 
    logic [7:0] rsValue, logic [7:0] rdResult, logic [1:0] memAddr, logic [7:0] memData, logic eq, logic lt);
      this.currPC = currPC;
      this.currInstruct = currInstruct;
      this.nextPC = nextPC;
      this.rs = rs;
      this.rd = rd;
      this.rsValue = rsValue;
      this.rdResult = rdResult;
      this.memAddr = memAddr;
      this.memData = memData;
      this.InstructOp   = decodeInstruction();

      this.eq = eq;
      this.lt = lt;
      this.ID = nextID;
      nextID++;
    endfunction

    function cpu_op decodeInstruction();
      cpu_op tempInstruct;

      this.regWriteFlag = 1'b1;
      this.memWriteFlag = 1'b0;

      case(this.currInstruct[7:4])
        4'b0001: tempInstruct = ADD;
        4'b0010: tempInstruct = SUB; 
        4'b0011: tempInstruct = AND;
        4'b0100: tempInstruct = OR;
        4'b0101: tempInstruct = XOR;
        4'b1001: tempInstruct = ADDI;
        4'b1010: tempInstruct = SUBI;
        4'b1011: tempInstruct = ANDI;
        4'b1100: tempInstruct = ORI;
        4'b1101: tempInstruct = XORI;
        4'b1110: tempInstruct = LW;
        4'b1111: begin
          tempInstruct = SW;
          this.regWriteFlag = 1'b0;
          this.memWriteFlag = 1'b1;
        end
        4'b0000: tempInstruct = CMP;
        4'b0110: tempInstruct = JE;
        4'b0111: tempInstruct = JL;
        4'b1000: begin
          if(currInstruct[1:0] != 2'b11) tempInstruct = SHIFT;
          else begin
            tempInstruct = HALT;
            memWriteFlag = 1'b0;
            regWriteFlag = 1'b0;
          end
        end
        default: tempInstruct = ILLEGAL;
      endcase

      return tempInstruct;
    endfunction

    function cpu_retire_trans copy();
      cpu_retire_trans a = new(this.currPC, this.currInstruct, this.nextPC, this.rs, this.rd, this.rsValue, this.rdResult, this.memAddr, this.memData, this.eq, this.lt);
      return a;
    endfunction

    function void summary();

      if(InstructOp == SW) begin
        $display("For instruction %s, transID %0d, the data %0h is stored at memory address %0h.", instructOp.name(), ID, memData, memAddr);
      end
      else if(InstructOp == LW) begin
        $display("For instruction %s, transID %0d, the value %0h is stored at register index %0d.", instructOp.name(), ID, rdResult, rd);
      end
      else if(InstructOp == CMP) begin
        $display("For instruction %s, transID %0d, the comparison flags for eq is %0b and for lt is %0b.", instructOp.name(), ID, eq, lt);
      end
      else if(InstructOp == JE || InstructOp == JL) begin
        $display("The next instruction Program Counter is %0h.", nextPC);
      end
      else begin
        $display("For instruction %s, transID %0d, the result %0h is stored at register index %0d.", instructOp.name(), ID, rdResult, rd);
      end
    endfunction
endclass













