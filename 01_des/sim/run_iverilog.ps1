param(
    [string]$IcarusBin = '',
    [switch]$Wave
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if ($IcarusBin) {
    $compiler = Join-Path $IcarusBin 'iverilog.exe'
    $runtime = Join-Path $IcarusBin 'vvp.exe'
} else {
    $compiler = (Get-Command iverilog -ErrorAction Stop).Source
    $runtime = (Get-Command vvp -ErrorAction Stop).Source
}
$libraryDir = Join-Path (Split-Path -Parent (Split-Path -Parent $compiler)) 'lib/ivl'
$compilerPrefix = @()
if (Test-Path -LiteralPath $libraryDir) {
    # Native Windows Icarus needs backslashes in the internal -B command paths.
    $compilerPrefix += '-B' + $libraryDir.Replace('/','\')
}
Push-Location -LiteralPath $projectRoot
try {
    foreach ($test in @('tb_rom','tb_des_core','tb_des_verify','tb_des_demo')) {
        $arguments = $compilerPrefix + @('-g2005-sv','-Wall','-s',$test,'-o',"sim/$test.vvp",'-f','rtl/files.f',"tb/$test.sv")
        & $compiler @arguments
        if ($LASTEXITCODE -ne 0) { throw "Compile failed: $test" }
        $runArgs=@("sim/$test.vvp", "+batch")
        if ($Wave -and $test -in @('tb_des_verify','tb_des_demo')) { $runArgs += '+wave' }
        if ($test -eq 'tb_des_demo') { $runArgs += '+trace_keys' }
        & $runtime @runArgs
        if ($LASTEXITCODE -ne 0) { throw "Simulation failed: $test" }
    }
    Write-Output 'PASS: all four simulation suites'
} finally {
    Pop-Location
}
