module d_ff (
  input  clk,    // Clock
  input  reset,  // Asynchronous reset (active-high)
  input  d,      // Data input
  output reg q    // Data output
);

always @(posedge clk) begin
  if (~reset) q <= 1'b0; // Reset takes priority (asynchronous)
  else       q <= d;    // Normal operation
end

endmodule

