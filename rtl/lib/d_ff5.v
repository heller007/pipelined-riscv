module d_ff5 (
  input  clk,    // Clock
  input  reset,  // Asynchronous reset (active-high)
  input  [4:0] d,      // Data input
  output reg [4:0] q    // Data output
);

always @(posedge clk) begin
  if (~reset) q <= 5'b0; // Reset takes priority (asynchronous)
  else       q <= d;    // Normal operation
end

endmodule