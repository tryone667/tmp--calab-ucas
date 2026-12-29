param(
    [Parameter(Mandatory=$true)][string]$OutputDir,
    [string]$Vivado="vivado.bat",
    [string]$Revision="ae9508bf5b3875498bcbbaa856cc259c2733ebe8",
    [switch]$PrepareOnly
)
$ErrorActionPreference = "Stop"
$root = (Resolve-Path "$PSScriptRoot/../..").Path
if (Test-Path -LiteralPath $OutputDir) {throw "Use a new output directory"}
$out = (New-Item -ItemType Directory -Path $OutputDir).FullName
# A clean archive avoids copying another Vivado session or modified PLL IPs.
git -C $root archive --format=zip -o "$out/perf.zip" $Revision -- perf
if ($LASTEXITCODE) {throw "Cannot export perf. Fetch history or use -Revision HEAD on a clean 50 MHz checkout."}
Expand-Archive -LiteralPath "$out/perf.zip" -DestinationPath $out
Copy-Item -LiteralPath "$PSScriptRoot/myCPU" -Destination "$out/perf/myCPU" -Recurse
$dir = "$out/perf/soc_verify/soc_axi/run_vivado"
if ((Get-Content "$out/perf/func/obj/test.meta" -Raw).Trim() -ne "perf") {throw "Missing perf image"}
if ($PrepareOnly) {Write-Output $dir; return}
Push-Location $dir
try {
    & $Vivado -mode batch -source "$PSScriptRoot/build.tcl"
    if ($LASTEXITCODE -or !(Test-Path "./exp25_50MHz.bit")) {throw "Check vivado.log and implementation reports"}
    Write-Output "$dir/exp25_50MHz.bit"
} finally {
    Pop-Location
}
