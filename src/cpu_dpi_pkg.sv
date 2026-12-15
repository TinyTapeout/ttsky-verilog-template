
package cpu_dpi_pkg;
   import "DPI-C" function void resetReferenceModel();
   import "DPI-C" function int instructionCount();
   import "DPI-C" function int processInstruct(input byte retiredPC, input byte raw_instruction, 
    input byte expNextPC, input logic expRegWriteFlag, input byte expDestReg,
    input byte expRegValue, input logic expMemWriteFlag, input byte expMemAddr,
    input byte expMemData, input logic expDone);
   



endpackage












