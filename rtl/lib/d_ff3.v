module d_ff3 (
  input  clk,    // Clock
  input  reset,  // Asynchronous reset (active-high)
  input  [2:0] d,      // Data input
  output reg [2:0] q    // Data output
);

always @(posedge clk) begin
  if (~reset) q <= 3'b0; // Reset takes priority (asynchronous)
  else       q <= d;    // Normal operation
end

endmodule