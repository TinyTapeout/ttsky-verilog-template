// 8-bit shift register used for both directions
// mosi shifts in at bit 0 and miso comes out of bit 7 (msb first), so during
// a read the readback byte leaves while the master's dummy byte fills in

module spi_shift (
    input logic clk,
    input logic rst_n,
    input logic shift_en,         // one pulse per synced sclk rising edge
    input logic serial_in,        // synced mosi
    input logic load_en,          // load the readback byte before it is sent
    input logic [7:0] load_data,  // readback byte from the top-level mux
    output logic [7:0] data_q,
    output logic serial_out       // miso
);

    // load wins over shift, but the slave never asks for both in one clk
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            data_q <= 8'h00;
        else if (load_en)
            data_q <= load_data;
        else if (shift_en)
            data_q <= {data_q[6:0], serial_in};
    end

    assign serial_out = data_q[7];

endmodule
