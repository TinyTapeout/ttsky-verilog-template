import cpu_dpi_pkg::*;


class cpu_scoreboard;
    mailbox #(cpu_retire_trans) monTrans;
    int num_pass;
    int num_fail;
    int total_instructions;

    function new(mailbox #(cpu_retire_trans) monTrans);
       this.num_pass = 0;
       this.num_fail = 0;
       this.monTrans = monTrans;
    endfunction

    task run();
       cpu_retire_trans temp;
       byte expNextPC, expDestReg, expRegValue, expMemAddr, expMemData;
       logic expRegWriteFlag, expMemWriteFlag, expDone;
       int retStatus;
       bit failed;

       forever begin
        monTrans.get(temp);
        total_instructions++;
        retStatus = processInstruct(temp.currPC, temp.currInstruct, expNextPC, expRegWriteFlag,
            expDestReg, expRegValue, expMemWriteFlag, expMemAddr, expMemData, expDone);
        
        failed = 0;

        if(retStatus != 0) begin
            num_fail++;
            $fatal(1, "The instruction %0h with ID %0d at PC %0h, as PC is mismatched.", temp.currInstruct, temp.ID, temp.currPC);
        end

        if(temp.regWriteFlag != expRegWriteFlag) begin
            failed = 1'b1;
            $error("There is a mismatch on register write between actual and expected.");
        end
        else if(expRegWriteFlag) begin
            if(temp.rd != expDestReg) begin
                failed = 1'b1;
                $error("There is a mismatch in destination register index. Expected: %0h, Actual: %0h", expDestReg, temp.rd);
            end
            else if(temp.rdResult != expRegValue) begin
                failed = 1'b1;
                $error("There is a mismatch in the result stored in destination register. Expected value: %0h, Actual value: %0h", expRegValue, temp.rdResult);
            end
        end

        




        if(temp.memWriteFlag != expMemWriteFlag) begin
            failed = 1'b1;
            $error("There is a mismatch on memory write between actual and expected.");
        end
        else if(expMemWriteFlag) begin
            if(temp.memAddr != expMemAddr) begin
                failed = 1'b1;
                $error("There is a mismatch in memory address. Expected: %0h, Actual: %0h", expMemAddr, temp.memAddr);
            end
            else if(temp.memData != expMemData) begin
                failed = 1'b1;
                $error("There is a mismatch in the result stored at memory address. Expected value: %0h, Actual value: %0h", expMemData, temp.memData);
            end
        end

        if(temp.nextPC != expNextPC) begin
            failed = 1'b1;
            $error("There is a mismatch in the expected and actual next PC. The actual next PC: %0h and expected next PC: %0h", temp.nextPC, expNextPC);
        end

        if(failed) num_fail++;
        else num_pass++;

       end
       
       
    endtask


endclass








