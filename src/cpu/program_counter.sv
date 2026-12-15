module program_counter (
  input logic clk,
  input logic rst_n,
  input logic freeze,
  input logic take_branch,
  input logic signed [3:0] offset,
  output logic [7:0] current
);

logic [7:0] counter;
logic [7:0] extended_offset;

assign extended_offset = {{4{offset[3]}}, offset};

always_ff @(posedge clk or negedge rst_n) begin
  if (!rst_n)
    counter <= 8'h00;
  else if (!freeze) begin
    if (take_branch)
      counter <= counter + 8'd1 + extended_offset;
    else
      counter <= counter + 8'd1;
  end
end

assign current = counter;
endmodule
