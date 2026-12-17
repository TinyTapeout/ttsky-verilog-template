`timescale 1ns/1ps

// testing the spi slave on its own for now. the cpu and the tiny tapeout
// top level are separate, so we don't need them finished to run this test.
module tb_spi_slave;
    logic clk = 0;
    always #10 clk = ~clk; // toggles every 10 ns, so the full clk period is 20 ns (50 mhz)

    logic rst_n = 0;
    logic sclk = 0;
    logic cs_n = 1;
    logic mosi = 0;
    wire miso;
    logic [7:0] rb_data;
    wire [4:0] rb_sel;
    wire [2:0] wr_addr;
    wire [7:0] wr_data;
    wire imem_we, dmem_we, start_pulse;

    spi_slave dut (
        .clk(clk), .rst_n(rst_n), .sclk(sclk),
        .cs_n(cs_n), .mosi(mosi), .miso(miso),
        .rb_data(rb_data), .rb_sel(rb_sel),
        .wr_addr(wr_addr), .wr_data(wr_data),
        .imem_we(imem_we), .dmem_we(dmem_we),
        .start_pulse(start_pulse)
    );

    // these arrays stand in for the actual cpu memories/registers.
    // they let us check where the spi writes ended up and give the slave
    // something to send back on miso (no instructions are executed here).
    logic [7:0] imem [0:3];
    logic [7:0] dmem [0:3];
    logic [7:0] regs [0:3];
    localparam logic [7:0] MOCK_STATUS = 8'h5A;

    always @* begin
        case (rb_sel[4:3])
            2'b01: rb_data = dmem[rb_sel[1:0]];
            2'b10: rb_data = regs[rb_sel[1:0]];
            2'b11: rb_data = MOCK_STATUS;
            default: rb_data = 8'h00; // just a placeholder for reserved reads; the spec doesn't promise zero
        endcase
    end

    integer imem_count, dmem_count, start_count;
    logic [2:0] last_addr;
    logic [7:0] last_data;
    logic prev_imem, prev_dmem, prev_start;
    integer i;

    // the actual cpu would look at the write enables on a rising clk edge,
    // so we'll do the same here and keep track of how many writes we get.
    // if a pulse is high twice in a row, or two different enables are high
    // together, we know something went wrong.
    always @(posedge clk) begin
        if (!rst_n) begin
            imem_count = 0;
            dmem_count = 0;
            start_count = 0;
            last_addr = 0;
            last_data = 0;
            prev_imem = 0;
            prev_dmem = 0;
            prev_start = 0;
            for (i=0; i<4; i=i+1) begin
                imem[i] <= 8'h83;
                dmem[i] <= 8'h00;
            end
            regs[0] <= 8'hA5;
            regs[1] <= 8'h3C;
            regs[2] <= 8'h81;
            regs[3] <= 8'h7E;
        end else begin
            if ((imem_we & prev_imem) ||
                (dmem_we & prev_dmem) ||
                (start_pulse & prev_start))
                $fatal(1, "Write/START pulse lasted more than one clk");
            if ((imem_we & dmem_we) ||
                (imem_we & start_pulse) ||
                (dmem_we & start_pulse))
                $fatal(1, "Overlapping write/START pulses");

            if (imem_we) begin
                imem_count = imem_count + 1;
                imem[wr_addr[1:0]] <= wr_data;
                last_addr = wr_addr;
                last_data = wr_data;
            end
            if (dmem_we) begin
                dmem_count = dmem_count + 1;
                dmem[wr_addr[1:0]] <= wr_data;
                last_addr = wr_addr;
                last_data = wr_data;
            end
            if (start_pulse)
                start_count = start_count + 1;
            prev_imem = imem_we;
            prev_dmem = dmem_we;
            prev_start = start_pulse;
        end
    end

    // each half of sclk is 80 ns, giving us a 160 ns period (6.25 mhz).
    // this is the fastest ratio in our team's spec, but we can increase
    // half_period later to test slower transfers too. the small offset
    // in the initial block keeps us from driving pins right on clk edges.
    integer half_period = 80;

    task automatic select_slave;
        begin
            sclk = 0;
            cs_n = 0;
        end
    endtask

    task automatic deselect_slave;
        begin
            sclk = 0;
            cs_n = 1;
            mosi = 0;
            #100; // leave cs_n high for 5 clk cycles so the slave can reset its framing
        end
    endtask

    // this task acts like the external spi master sending one bit in mode 0.
    // set mosi while sclk is low, then sample miso 1 ns after the rising edge.
    // the slave hasn't shifted to its next bit yet because of the synchronizer.
    task automatic transfer_bit(input logic tx, output logic rx);
        begin
            mosi = tx;
            #(half_period);
            sclk = 1;
            #1;
            rx = miso;
            #(half_period-1);
            sclk = 0;
        end
    endtask

    task automatic transfer_byte(input logic [7:0] tx,
                                 output logic [7:0] rx);
        integer b;
        logic r;
        begin
            for (b=7; b>=0; b=b-1) begin
                transfer_bit(tx[b], r);
                rx[b] = r;
            end
        end
    endtask

    // check all three pulse counts, not just the one we're expecting.
    // this also catches unexpected writes during a read or reserved command.
    task automatic counts(input integer n_i, n_d, n_s);
        begin
            if (imem_count !== n_i || dmem_count !== n_d ||
                start_count !== n_s)
                $fatal(1, "Pulse counts: IMEM %0d/%0d DMEM %0d/%0d START %0d/%0d",
                       imem_count, n_i, dmem_count, n_d, start_count, n_s);
        end
    endtask

    // this only sends the command and data bytes, so it doesn't change cs_n.
    // we can reuse it for multiple writes in the same selected frame.
    // kind tells the test which pulse we expect: 0 = none, 1 = imem,
    // 2 = dmem, 3 = start (these numbers are only used by the testbench).
    task automatic write_frame(input logic [7:0] cmd, data,
                               input integer kind);
        logic [7:0] ignored;
        integer before_i, before_d, before_s;
        begin
            before_i = imem_count;
            before_d = dmem_count;
            before_s = start_count;
            transfer_byte(cmd, ignored);
            counts(before_i, before_d, before_s); // just the command byte shouldn't cause a write yet
            transfer_byte(data, ignored);
            // the last rising sclk edge was at least 80 ns ago, so the
            // synchronized write pulse should have reached our mock memory by now.
            case (kind)
                1: counts(before_i+1, before_d, before_s);
                2: counts(before_i, before_d+1, before_s);
                3: counts(before_i, before_d, before_s+1);
                default: counts(before_i, before_d, before_s);
            endcase
            if (kind == 1 || kind == 2) begin
                if (last_addr !== cmd[2:0] || last_data !== data)
                    $fatal(1, "Write mismatch cmd=%h, data=%h got addr=%h data=%h",
                           cmd, data, last_addr, last_data);
                if (kind == 1 && imem[cmd[1:0]] !== data)
                    $fatal(1, "IMEM write not received");
                if (kind == 2 && dmem[cmd[1:0]] !== data)
                    $fatal(1, "DMEM write not received");
            end
        end
    endtask

    task automatic write_tx(input logic [7:0] cmd, data,
                            input integer kind);
        begin
            select_slave();
            write_frame(cmd, data, kind);
            deselect_slave();
        end
    endtask

    // the first received byte isn't useful during a read. the second
    // one should contain the selected data, while mosi just sends 0x00.
    // check_data can be disabled for reserved reads where the value is unknown.
    task automatic read_frame(input logic [7:0] cmd, expected,
                              input logic check_data);
        logic [7:0] ignored, received;
        integer before_i, before_d, before_s;
        begin
            before_i = imem_count;
            before_d = dmem_count;
            before_s = start_count;
            transfer_byte(cmd, ignored);
            if (rb_sel !== {cmd[5:4], cmd[2:0]})
                $fatal(1, "Incorrect readback select: cmd=%h rb_sel=%h",cmd,rb_sel);
            transfer_byte(8'h00, received);
            if (check_data && received !== expected)
                $fatal(1, "Read mismatch cmd=%h expected=%h got=%h",
                       cmd, expected, received);
            counts(before_i, before_d, before_s);
        end
    endtask

    task automatic read_tx(input logic [7:0] cmd, expected,
                           input logic check_data);
        begin
            select_slave();
            read_frame(cmd, expected, check_data);
            deselect_slave();
        end
    endtask

    // cut off a write after nbits bits instead of sending all 16.
    // we'll use this for each incomplete length, since even 15 bits
    // shouldn't be enough to cause a write. let the last high phase
    // finish before releasing cs_n to stay within the expected spi timing.
    task automatic abort_write(input integer nbits);
        logic [15:0] packet;
        logic ignored;
        integer b, before_i, before_d, before_s;
        begin
            packet = 16'h92_FF;
            before_i = imem_count;
            before_d = dmem_count;
            before_s = start_count;
            select_slave();
            for (b=15; b>15-nbits; b=b-1)
                transfer_bit(packet[b], ignored);
            deselect_slave();
            counts(before_i, before_d, before_s);
        end
    endtask

    integer n;
    logic ignored_bit;
    logic [7:0] ignored_byte;
    integer pause_i, pause_d, pause_s;
    initial begin
        $dumpfile("spi_slave.vcd");
        $dumpvars(0, tb_spi_slave);
        #103; // hold reset low for just over 5 clk cycles, offset by 3 ns
        rst_n = 1;
        #100;
        counts(0,0,0);

        // send some bits while the slave isn't selected. these should
        // have no effect, since cs_n is still high.
        transfer_byte(8'hFF, ignored_byte);
        transfer_byte(8'hFF, ignored_byte);
        counts(0,0,0);

        // write to all four slots of each memory. try a few different
        // bit patterns so we're not only testing bytes full of 0s or 1s.
        write_tx(8'h80, 8'h00, 1);
        write_tx(8'h81, 8'h55, 1);
        write_tx(8'h82, 8'hAA, 1);
        write_tx(8'h83, 8'hFF, 1);
        write_tx(8'h90, 8'hA5, 2);
        write_tx(8'h91, 8'h3C, 2);
        write_tx(8'h92, 8'h81, 2);
        write_tx(8'h93, 8'h7E, 2);
        counts(4,4,0);

        // read the values back the same way a real spi master would,
        // one bit at a time on miso (just checking rb_data would miss
        // bugs in the shift register).
        read_tx(8'h10, 8'hA5, 1);
        read_tx(8'h11, 8'h3C, 1);
        read_tx(8'h12, 8'h81, 1);
        read_tx(8'h13, 8'h7E, 1);
        read_tx(8'h20, 8'hA5, 1);
        read_tx(8'h21, 8'h3C, 1);
        read_tx(8'h22, 8'h81, 1);
        read_tx(8'h23, 8'h7E, 1);
        read_tx(8'h30, MOCK_STATUS, 1);

        // only bit 0 of the data byte should trigger start. try values
        // with the upper bits set too, and check that reserved reg writes
        // don't accidentally generate any pulse.
        write_tx(8'hB0, 8'h00, 0);
        write_tx(8'hB0, 8'hFE, 0);
        write_tx(8'hB0, 8'h01, 3);
        write_tx(8'hB0, 8'h81, 3);
        write_tx(8'hA2, 8'hFF, 0);
        read_tx(8'h00, 8'h00, 0); // don't compare the data here because reserved read data is unspecified
        counts(4,4,2);

        // according to the spec, command bits 6 and 3 are ignored.
        // the memories and registers only use the low two address bits,
        // so index 4 should act like index 0, etc.
        write_tx(8'hC0, 8'h12, 1);
        write_tx(8'h8D, 8'h34, 1);
        write_tx(8'h94, 8'h96, 2);
        read_tx(8'h14, 8'h96, 1);
        read_tx(8'h6C, 8'hA5, 1);
        write_tx(8'hB1, 8'h01, 3);
        read_tx(8'h37, MOCK_STATUS, 1);
        counts(6,5,3);

        // keep cs_n low across a few reads and writes to see if the slave
        // correctly starts the next command without needing cs_n to go high.
        select_slave();
        write_frame(8'h91, 8'hD2, 2);
        read_frame(8'h11, 8'hD2, 1);
        read_frame(8'h23, 8'h7E, 1);
        write_frame(8'h83, 8'h83, 1);
        deselect_slave();
        counts(7,6,3);

        // try every incomplete length, then read the original value back
        // to make sure none of the partial writes changed dmem.
        for (n=1; n<=15; n=n+1)
            abort_write(n);
        read_tx(8'h12, 8'h81, 1);
        counts(7,6,3);

        // what if the master sends the command and takes a while before
        // sending the data? keep cs_n low during the pause and check that
        // no write happens until we finish the transaction.
        select_slave();
        transfer_byte(8'h90, ignored_byte);
        pause_i = imem_count;
        pause_d = dmem_count;
        pause_s = start_count;
        #5000;
        counts(pause_i,pause_d,pause_s);
        transfer_byte(8'hF0, ignored_byte);
        deselect_slave();
        counts(7,7,3);
        read_tx(8'h10, 8'hF0, 1);

        // try a slower sclk and shift its phase relative to clk a little.
        // the spi master and our system clock aren't actually synchronized.
        #4;
        half_period = 120;
        write_tx(8'h93, 8'h69, 2);
        read_tx(8'h13, 8'h69, 1);
        counts(7,8,3);

        // since we're only dealing with 8-bit data, we can try all 256
        // possible values without taking too long. write each one and
        // read it back at our fastest specified sclk rate.
        half_period = 80;
        for (n=0; n<256; n=n+1) begin
            #2; // vary the phase while avoiding the exact rising edges of clk
            write_tx(8'h92, n[7:0], 2);
            read_tx(8'h12, n[7:0], 1);
        end
        counts(7,264,3);

        // reset after receiving the command and one bit of data. after
        // reset, a new write should work normally without using anything
        // left over from that incomplete transaction.
        select_slave();
        transfer_byte(8'h91, ignored_byte);
        transfer_bit(1'b1, ignored_bit);
        rst_n = 0;
        cs_n = 1;
        sclk = 0;
        mosi = 0;
        #100;
        rst_n = 1;
        #100;
        counts(0,0,0);
        write_tx(8'h90, 8'hB6, 2);
        read_tx(8'h10, 8'hB6, 1);
        counts(0,1,0);

        $display("PASS: all standalone SPI protocol checks completed");
        $finish;
    end

    // a time limit in case a test hangs instead of reaching $finish.
    initial begin
        #10000000;
        $fatal(1, "Testbench timeout");
    end
endmodule
