
class retire_monitor;
    virtual cpuInf.retireMon rMon;
    mailbox #(cpu_retire_trans) monToSb;

    function new(virtual cpuInf.retireMon rMon, mailbox #(cpu_retire_trans) monToSb);
      this.rMon = rMon;
      this.monToSb = monToSb;
    endfunction

    task run();
      cpu_retire_trans temp;

      forever begin
        @(rMon.cbReitreMon);
        if(rMon.cbReitreMon.retire_valid && !rMon.retireMon.reset) begin
           temp = new(rMon.cbReitreMon.currPC, rMon.cbReitreMon.currInstruct, rMon.cbReitreMon.nextPC, rMon.cbReitreMon.rs, rMon.cbReitreMon.rd, 
        rMon.cbReitreMon.rsValue, rMon.cbReitreMon.rdResult, rMon.cbReitreMon.memAddr, rMon.cbReitreMon.memData, rMon.cbReitreMon.eq, 
        rMon.cbReitreMon.lt);
           monToSb.put(temp); 
            
        end
        
      end
    endtask
endclass









