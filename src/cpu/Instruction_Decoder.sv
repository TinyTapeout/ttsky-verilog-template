import cpuPkg::*;

// instruction decoder (ID stage)
// turns the 8-bit instruction into control bits for the pipeline.
// added --> regWrite, useImm, memRead, memWrite, flagWrite, isJE, isJL, usesA, usesB
// SHIFT mode 11 now writes nothing, LW/SW/JE/JL no longer set aluSel = ADDS
module instruction_decoder (
    input instruction instr,
    output regIdxAddr rA,         // instr[3:2] = Rd / Ra / Rs
    output regIdxAddr rB,         // instr[1:0] = Rs / Rb / Rm (or imm, mode, offset bits)
    output aluOp aluSel,          // old --> aluOperation; ALU operation for EX
    output logic useImm,          // 1 = use immediate value, 0 = use register value in EX
    output logic regWrite,        // old --> datapath reg_write_enable; writes Rd in WB
    output logic memRead,         // old --> datapath selRegInput, inverted; 1 = LW, Rd gets DMEM data in WB
    output logic memWrite,        // old --> datapath mem_write_enable; SW writes DMEM in EX
    output logic flagWrite,       // old --> datapath flag_write_enable; CMP writes EQ and LT in EX
    output logic isJE,            // new --> jump if EQ, resolved in EX (offset = instr[3:0], old jumpTarget)
    output logic isJL,            // new --> jump if LT, resolved in EX
    output logic usesA,           // new --> instr[3:2] is read as a register (hazard checks)
    output logic usesB            // new --> instr[1:0] is read as a register (hazard checks)
);

    logic [3:0] opcode;

    assign opcode = instr[7:4];
    assign rA = instr[3:2];
    assign rB = instr[1:0];

    always_comb begin
        // defaults --> writes/reads nothing, each case only turns on what it needs
        // ensures no latches and anything not listed acts as a NOP
        // (bubbles/stalls are handled by the valid bits, not here)
        aluSel = ADDS;
        useImm = 1'b0;
        regWrite = 1'b0;
        memRead = 1'b0;
        memWrite = 1'b0;
        flagWrite = 1'b0;
        isJE = 1'b0;
        isJL = 1'b0;
        usesA = 1'b0;
        usesB = 1'b0;

        case (opcode)
            // R-type --> Rd <- Rd op Rs
            // reads both Rd and Rs, result written back to Rd in WB
            4'b0001: begin
                aluSel = ADDS;
                regWrite = 1'b1;
                usesA = 1'b1;
                usesB = 1'b1;
            end
            4'b0010: begin
                aluSel = SUBS;
                regWrite = 1'b1;
                usesA = 1'b1;
                usesB = 1'b1;
            end
            4'b0011: begin
                aluSel = ANDS;
                regWrite = 1'b1;
                usesA = 1'b1;
                usesB = 1'b1;
            end
            4'b0100: begin
                aluSel = ORS;
                regWrite = 1'b1;
                usesA = 1'b1;
                usesB = 1'b1;
            end
            4'b0101: begin
                aluSel = XORS;
                regWrite = 1'b1;
                usesA = 1'b1;
                usesB = 1'b1;
            end

            // I-type --> Rd <- Rd op imm (imm = instr[1:0], zero-extended)
            // [1:0] is a number, not a register --> useImm picks it in EX,
            // usesB stays 0 so the hazard unit never forwards/stalls on it
            4'b1001: begin
                aluSel = ADDS;
                useImm = 1'b1;
                regWrite = 1'b1;
                usesA = 1'b1;
            end
            4'b1010: begin
                aluSel = SUBS;
                useImm = 1'b1;
                regWrite = 1'b1;
                usesA = 1'b1;
            end
            4'b1011: begin
                aluSel = ANDS;
                useImm = 1'b1;
                regWrite = 1'b1;
                usesA = 1'b1;
            end
            4'b1100: begin
                aluSel = ORS;
                useImm = 1'b1;
                regWrite = 1'b1;
                usesA = 1'b1;
            end
            4'b1101: begin
                aluSel = XORS;
                useImm = 1'b1;
                regWrite = 1'b1;
                usesA = 1'b1;
            end

            // CMP --> EQ/LT <- compare Ra and Rb (signed)
            // ALU does Ra - Rb only to make the flags, no register is written
            4'b0000: begin
                aluSel = SUBS;
                flagWrite = 1'b1;
                usesA = 1'b1;
                usesB = 1'b1;
            end

            // JE / JL --> if EQ / LT is set, PC <- PC + 1 + offset (offset = instr[3:0], signed)
            // reads no registers, EX checks the flag and flushes the 2 younger instrs if taken
            4'b0110: begin
                isJE = 1'b1;
            end
            4'b0111: begin
                isJL = 1'b1;
            end

            // SHIFT --> Rd <- Rd shifted by 1, mode = instr[1:0]
            // 00 left, 01 logical right, 10 arithmetic right
            // 11 --> NOP: skips the if, so everything stays at the defaults (writes nothing)
            4'b1000: begin
                if (rB != 2'b11) begin
                    aluSel = SHIFTS;
                    regWrite = 1'b1;
                    usesA = 1'b1;
                end
            end

            // LW --> Rd <- DMEM[Rm] (address = low 2 bits of Rm)
            // only Rm is read, Rd is just written --> usesA stays 0
            // memRead makes WB pick the DMEM data and lets the hazard unit catch load-use
            4'b1110: begin
                memRead = 1'b1;
                regWrite = 1'b1;
                usesB = 1'b1;
            end

            // SW --> DMEM[Rm] <- Rs (address = low 2 bits of Rm)
            // [3:2] is the data (Rs), [1:0] is the address (Rm) --> both read, no register written
            4'b1111: begin
                memWrite = 1'b1;
                usesA = 1'b1;
                usesB = 1'b1;
            end
        endcase
    end

endmodule