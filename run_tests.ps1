# Compile and run every per-module unit testbench with Icarus Verilog.
# Usage:  ./run_tests.ps1
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
New-Item -ItemType Directory -Force "build/unit" | Out-Null

$tests = @(
    @{ name = "tb_ALU";                 src = "rtl/core/ALU.v" },
    @{ name = "tb_ALUCtrl";             src = "rtl/core/ALUCtrl.v" },
    @{ name = "tb_ImmGen";              src = "rtl/core/ImmGen.v" },
    @{ name = "tb_Control";             src = "rtl/core/Control.v" },
    @{ name = "tb_BranchUnit";          src = "rtl/core/BranchUnit.v" },
    @{ name = "tb_ForwardingUnit";      src = "rtl/core/ForwardingUnit.v" },
    @{ name = "tb_HazardDetectionUnit"; src = "rtl/core/HazardDetectionUnit.v" },
    @{ name = "tb_Register";            src = "rtl/core/Register.v" }
)

$failed = 0
foreach ($t in $tests) {
    $name = $t.name
    $vvp  = "build/unit/$name.vvp"
    Write-Host "==== $name ====" -ForegroundColor Cyan
    iverilog -g2012 -o $vvp -s $name "sim/unit/$name.v" $t.src
    if ($LASTEXITCODE -ne 0) { Write-Host "  COMPILE FAILED" -ForegroundColor Red; $failed++; continue }
    $out = vvp $vvp
    $out | ForEach-Object { Write-Host $_ }
    if ($out -match "FAIL") { $failed++ }
    if (Test-Path "build/unit/$name.vcd") { Write-Host "  waveform -> build/unit/$name.vcd" -ForegroundColor DarkGray }
}

# Integration test: full pipeline + a known program exercising data forwarding.
Write-Host "==== tb_pipe_fwd (integration) ====" -ForegroundColor Cyan
$ipvvp = "build/pipe_fwd.vvp"
iverilog -g2012 -o $ipvvp -s tb_pipe_fwd `
    sim/integration/tb_pipe_fwd.v rtl/core/*.v rtl/mem/*.v rtl/lib/*.v 2>$null
if ($LASTEXITCODE -ne 0) { Write-Host "  COMPILE FAILED" -ForegroundColor Red; $failed++ }
else {
    $iout = vvp $ipvvp +IMEM=sw/test_fwd.DAT 2>$null | Where-Object { $_ -notmatch 'WARNING' }
    $iout | ForEach-Object { Write-Host $_ }
    if ($iout -match "FAIL") { $failed++ }
}

Write-Host ""
if ($failed -eq 0) { Write-Host "ALL TESTS PASSED" -ForegroundColor Green }
else { Write-Host "$failed TEST FILE(S) HAD FAILURES" -ForegroundColor Red; exit 1 }
