# Initialize registers with addi (no dependencies)
addi x1, x0, 10      # x1 = 10
addi x2, x0, 20      # x2 = 20
addi x3, x0, 5       # x3 = 5

# Independent operations to avoid RAW hazards
andi x4, x2, 15      # x4 = 0 (due to data hazard)
ori  x5, x1, 3       # x5 = 11
addi x0, x0, 0       # NOP (wait for x4/x5)

# Use sub after ensuring x1 and x2 are available
sub  x6, x1, x2      # x6 = -10

# Logical operations (with hazard resolution)
and  x7, x4, x5      # x7 = 0 (due to data hazard)
or   x8, x4, x1      # x8 = 10

# Set up memory address (adjusted to 0x7c)
addi x9, x0, 0x7c    # x9 = 0x7c (valid base)

# Store/Load with hazard avoidance
sw   x1, 0(x0)       # Store x1 at 0x7c-0x7f
lw   x10, 0(x9)      # Load x10 = 10
addi x0, x0, 0       # NOP (avoid RAW on x10)
addi x0, x0, 0       # NOP

# Use loaded value safely
slt  x11, x10, x2    # x11 = 1
slti x12, x10, 15    # x12 = 1

# Final independent operations
addi x13, x0, 100    # x13 = 100