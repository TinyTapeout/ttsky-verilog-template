// 2-flop synchronizer for one spi pin (sclk, cs_n or mosi)
// one instance is used per pin in spi_slave

module spi_synchronizer #(
    parameter logic RESET_VAL = 1'b0   // pin's idle level: cs_n uses 1, sclk and mosi use 0
) (
    input logic clk,
    input logic rst_n,
    input logic async_in,   // raw pin from the master
    output logic sync_2     // same value, safe to use in the clk domain
);

    // first stage
    logic sync_1;

    // second stage
    // on reset both stages start at the pin's idle level
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sync_1 <= RESET_VAL;
            sync_2 <= RESET_VAL;
        end else begin
            sync_1 <= async_in;
            sync_2 <= sync_1;
        end
    end

endmodule
