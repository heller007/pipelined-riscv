module d_ff32 (
  input  clk,    // Clock
  input  reset,  // Asynchronous reset (active-high)
  input  [31:0] d,      // Data input
  output reg [31:0] q    // Data output
);

always @(posedge clk) begin
  if (~reset) q <= 32'b0; // Reset takes priority (asynchronous)
  else       q <= d;    // Normal operation
end

endmodule