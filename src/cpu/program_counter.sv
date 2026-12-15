module program_counter (
  input logic clk,
  input logic rst,
  input logic freeze,
  input logic branch,
  output logic current
);

logic [7:0] counter;

always_ff @(posedge clk or posedge rst) begin
  if (rst)
    counter <= 0;
  else begin
    
