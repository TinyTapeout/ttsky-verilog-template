// spi slave, mode 0 (sclk idles low, sample on the rising edge), msb first
// every transaction is 2 bytes while cs_n is low: a command byte, then a data
// byte (the value for a write, a dummy 0x00 for a read)
// command byte: [7] write/read, [5:4] region (imem, dmem, reg, sys), [2:0] index
// full protocol and command list are in the spi slave tab of the spec doc

module spi_slave (
    input logic clk,
    input logic rst_n,

    // spi pins (asynchronous to clk)
    input logic sclk,
    input logic cs_n,
    input logic mosi,
    output logic miso,

    // readback: rb_sel picks the byte, rb_data is loaded and shifted out on miso
    input logic [7:0] rb_data,
    output logic [4:0] rb_sel,       // {region, index}

    // writes: one-clk pulses, wr_addr/wr_data are only valid during a pulse
    output logic [2:0] wr_addr,
    output logic [7:0] wr_data,
    output logic imem_we,
    output logic dmem_we,
    output logic start_pulse
);

    localparam logic [1:0] REGION_IMEM = 2'b00;
    localparam logic [1:0] REGION_DMEM = 2'b01;
    localparam logic [1:0] REGION_REG = 2'b10;
    localparam logic [1:0] REGION_SYS = 2'b11;

    localparam logic BYTE_CMD = 1'b0;
    localparam logic BYTE_DATA = 1'b1;

    // synchronizers
    // sclk is never used as a clock, all three pins are sampled with clk.
    // cs_n resets high so the slave starts deselected
    logic sclk_sync, cs_n_sync, mosi_sync;

    spi_synchronizer #(.RESET_VAL(1'b0)) u_sync_sclk (
        .clk(clk),
        .rst_n(rst_n),
        .async_in(sclk),
        .sync_2(sclk_sync)
    );

    spi_synchronizer #(.RESET_VAL(1'b1)) u_sync_cs_n (
        .clk(clk),
        .rst_n(rst_n),
        .async_in(cs_n),
        .sync_2(cs_n_sync)
    );

    spi_synchronizer #(.RESET_VAL(1'b0)) u_sync_mosi (
        .clk(clk),
        .rst_n(rst_n),
        .async_in(mosi),
        .sync_2(mosi_sync)
    );

    // sclk rising edge detect
    // compare synced sclk with its value one clk ago (0 -> 1 is a rising edge).
    // edges are ignored while cs_n is high, so other slaves' traffic is skipped
    logic sclk_prev;
    logic sclk_rise;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            sclk_prev <= 1'b0;
        else
            sclk_prev <= sclk_sync;
    end

    assign sclk_rise = sclk_sync & ~sclk_prev & ~cs_n_sync;

    // shift register
    // shifts on every rising edge, loads rb_data one clk after a read command
    logic load_flag;
    logic [7:0] shift_q;
    logic [7:0] rx_byte;

    spi_shift u_shift (
        .clk(clk),
        .rst_n(rst_n),
        .shift_en(sclk_rise),
        .serial_in(mosi_sync),
        .load_en(load_flag),
        .load_data(rb_data),
        .data_q(shift_q),
        .serial_out(miso)
    );

    // the full byte as it looks after this edge's shift, so a byte can be
    // decoded in the same clk its 8th bit arrives
    assign rx_byte = {shift_q[6:0], mosi_sync};

    // bit counter and byte flop
    // bit_cnt counts 8 edges per byte, then byte_sel flips (command <-> data).
    // both reset while cs_n is high, so a cut-off transaction starts over
    logic [2:0] bit_cnt;
    logic byte_sel;
    logic byte_done;   // 8th rising edge of the current byte

    assign byte_done = sclk_rise & (bit_cnt == 3'd7);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            bit_cnt <= 3'd0;
            byte_sel <= BYTE_CMD;
        end else if (cs_n_sync) begin
            bit_cnt <= 3'd0;
            byte_sel <= BYTE_CMD;
        end else if (sclk_rise) begin
            bit_cnt <= bit_cnt + 3'd1;   // 7 wraps to 0
            if (bit_cnt == 3'd7)
                byte_sel <= ~byte_sel;
        end
    end

    // command decode and write pulses
    // the saved command drives rb_sel and wr_addr directly, and wr_data comes
    // straight from the shift register, which holds the data byte for >= 8 clk
    // after the last edge (sclk phases are >= 4 clk), so no extra copy flops
    logic cmd_write;                 // saved write/read bit
    logic [4:0] cmd_sel;             // saved {region, index}
    logic [1:0] cmd_region;

    assign cmd_region = cmd_sel[4:3];
    assign rb_sel = cmd_sel;
    assign wr_addr = cmd_sel[2:0];
    assign wr_data = shift_q;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cmd_write <= 1'b0;
            cmd_sel <= 5'd0;
            load_flag <= 1'b0;
            imem_we <= 1'b0;
            dmem_we <= 1'b0;
            start_pulse <= 1'b0;
        end else begin
            // pulses default low so each one lasts exactly one clk
            load_flag <= 1'b0;
            imem_we <= 1'b0;
            dmem_we <= 1'b0;
            start_pulse <= 1'b0;

            if (byte_done) begin
                if (byte_sel == BYTE_CMD) begin
                    // end of byte 1: save the command. on a read, rb_sel points
                    // at the target now and rb_data is loaded next clk, so bit 7
                    // is already on miso before byte 2 starts
                    cmd_write <= rx_byte[7];
                    cmd_sel <= {rx_byte[5:4], rx_byte[2:0]};
                    load_flag <= ~rx_byte[7];
                end else if (byte_sel == BYTE_DATA) begin
                    // end of byte 2: commit the write. this is the only place a
                    // write happens, so a transaction cut off early changes nothing.
                    // the core drops imem/dmem writes while the cpu is running
                    if (cmd_write) begin
                        case (cmd_region)
                            REGION_IMEM: imem_we <= 1'b1;
                            REGION_DMEM: dmem_we <= 1'b1;
                            REGION_REG: ;                             // reserved, no effect
                            REGION_SYS: start_pulse <= rx_byte[0];    // 0xb0, bit 0 = start
                            default: ;
                        endcase
                    end
                end
            end
        end
    end

    // command bits 6 and 3 are reserved and ignored, tied off for lint
    logic _unused;
    assign _unused = &{1'b0, rx_byte[6], rx_byte[3]};

endmodule
