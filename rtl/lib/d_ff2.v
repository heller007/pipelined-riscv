module d_ff2 (
  input  clk,    // Clock
  input  reset,  // Asynchronous reset (active-high)
  input  [1:0] d,      // Data input
  output reg [1:0] q    // Data output
);

always @(posedge clk) begin
  if (~reset) q <= 2'b0; // Reset takes priority (asynchronous)
  else       q <= d;    // Normal operation
end

endmodule