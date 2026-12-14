#include "svdpi.h"
#include <cstdint>
#include <iostream>


static uint8_t ref_registers[4];
static uint8_t ref_data_memory[4];
static uint8_t expectedPC;
static svBit refEQ;
static svBit refLT;
int executedInstructs;

void resetReferenceModel() {
    for(int i = 0; i < 4; i++) {
        ref_registers[i] = 0;
        ref_data_memory[i] = 0;
    }

    expectedPC = 0;

    executedInstructs = 0;

    refEQ = 0;
    refLT = 0;
}

int instructionCount() {
    return executedInstructs;
}

int processInstruct(unsigned char retiredPC,
    unsigned char raw_instruction,
    unsigned char *expNextPC,
    svBit         *expRegWriteFlag,
    unsigned char *expDestReg,
    unsigned char *expRegValue,
    svBit         *expMemWriteFlag,
    unsigned char *expMemAddr,
    unsigned char *expMemData,
    svBit *expDone) {
    
    if(retiredPC != expectedPC) return -1;

    uint8_t opcode = raw_instruction >> 4;
    uint8_t operands = raw_instruction & (15 << 4);

    uint8_t rd = (raw_instruction >> 2) & 3;
    uint8_t rsImm = raw_instruction & 3;

    
    bool branchTaken = false;
    
    *expMemWriteFlag = 0;
    *expRegWriteFlag = 0;

    uint8_t tempNextPC = expectedPC + 1;
    *expDone = 0;

    switch(opcode) {
        case 1:
          ref_registers[rd] += ref_registers[rsImm];
          *expDestReg = rd;
          *expRegValue = ref_registers[rd];
          *expRegWriteFlag = 1;
          break;
        case 2:
          ref_registers[rd] -= ref_registers[rsImm];
          *expDestReg = rd;
          *expRegValue = ref_registers[rd];
          *expRegWriteFlag = 1;
          break;
        case 3:
          ref_registers[rd] &= ref_registers[rsImm];
          *expDestReg = rd;
          *expRegValue = ref_registers[rd];
          *expRegWriteFlag = 1;
          break;
        case 4:
          ref_registers[rd] |= ref_registers[rsImm];
          *expDestReg = rd;
          *expRegValue = ref_registers[rd];
          *expRegWriteFlag = 1;
          break;
        case 5: 
          ref_registers[rd] ^= ref_registers[rsImm];
          *expDestReg = rd;
          *expRegValue = ref_registers[rd];
          *expRegWriteFlag = 1;
          break;
        case 9: 
          ref_registers[rd] += rsImm;
          *expDestReg = rd;
          *expRegValue = ref_registers[rd];
          *expRegWriteFlag = 1;
          break;
        case 10:
          ref_registers[rd] -= rsImm;
          *expDestReg = rd;
          *expRegValue = ref_registers[rd];
          *expRegWriteFlag = 1;
          break;
        case 11:
          ref_registers[rd] &= rsImm;
          *expDestReg = rd;
          *expRegValue = ref_registers[rd];
          *expRegWriteFlag = 1;
          break;
        case 12:
          ref_registers[rd] |= rsImm;
          *expDestReg = rd;
          *expRegValue = ref_registers[rd];
          *expRegWriteFlag = 1;
          break;
        case 13: 
          ref_registers[rd] ^= rsImm;
          *expDestReg = rd;
          *expRegValue = ref_registers[rd];
          *expRegWriteFlag = 1;
          break;
        case 8:
          if(rsImm == 3) {
            *expDone = 1;
            tempNextPC = expectedPC;
            break;
          }
          else if(rsImm == 0) ref_registers[rd] <<= 1;
          else if(rsImm == 1) ref_registers[rd] >>= 1;
          else if(rsImm == 2) ref_registers[rd] = (uint8_t)((int8_t)(ref_registers[rd]) >> 1);
          *expDestReg = rd;
          *expRegWriteFlag = 1;
          *expRegValue = ref_registers[rd];
          break;
        case 14:
          ref_registers[rd] = ref_data_memory[ref_registers[rsImm] & 3];
          *expDestReg = rd;
          *expRegValue = ref_registers[rd];
          *expRegWriteFlag = 1;
          break;
        case 15: // rsImm is bottom 2-bits, rd is next two bits
          ref_data_memory[ref_registers[rsImm] & 3] = ref_registers[rd];
          *expMemAddr = ref_registers[rsImm] & 3;
          *expMemData = ref_registers[rd];
          *expMemWriteFlag = 1;
          break;
        case 0:
          refEQ = (ref_registers[rsImm] == ref_registers[rd]);
          refLT = ((int8_t)ref_registers[rd] < (int8_t)ref_registers[rsImm]);
          break;
        case 6: // JE
            if (refEQ) {
                branchTaken = true;
                tempNextPC = raw_instruction & 7;
            }
            break;
        case 7: // JL
            if (refLT) {
                branchTaken = true;
                tempNextPC = raw_instruction & 7;
            }
            break;
        
    }

    if(retiredPC == 7 && branchTaken == 0) {
        *expDone = 1;
        tempNextPC = retiredPC;
    }
    expectedPC = tempNextPC;
    *expNextPC = tempNextPC;
    executedInstructs++;

    return 0;
}





