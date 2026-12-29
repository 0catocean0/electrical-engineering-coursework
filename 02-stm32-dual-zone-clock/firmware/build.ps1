param([string]$ArmBin = 'D:/keil5/ARM/ARMCLANG/bin')
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$build = Join-Path $root 'build'
New-Item -ItemType Directory -Path $build -Force | Out-Null
$beijing = [DateTimeOffset]::UtcNow.ToOffset([TimeSpan]::FromHours(8))
@(
    "#define BUILD_YEAR $($beijing.Year)", "#define BUILD_MONTH $($beijing.Month)",
    "#define BUILD_DAY $($beijing.Day)", "#define BUILD_HOUR $($beijing.Hour)",
    "#define BUILD_MINUTE $($beijing.Minute)", "#define BUILD_SECOND $($beijing.Second)"
) | Set-Content -LiteralPath (Join-Path $build 'build_time.h') -Encoding ASCII

$compiler = Join-Path $ArmBin 'armclang.exe'
$linker = Join-Path $ArmBin 'armlink.exe'
$converter = Join-Path $ArmBin 'fromelf.exe'
$sources = Get-ChildItem -LiteralPath (Join-Path $root 'src') -Filter '*.c' -File
$objects = foreach ($source in $sources) {
    $object = Join-Path $build ($source.BaseName + '.o')
    & $compiler --target=arm-arm-none-eabi -mcpu=cortex-m3 -mthumb -std=c11 -Os -g -ffreestanding -fno-builtin -ffunction-sections -fdata-sections -Wall -Wextra -Werror -I $build -c $source.FullName -o $object
    if ($LASTEXITCODE -ne 0) { throw "Compilation failed for $($source.Name)" }
    $object
}
$elf = Join-Path $build 'rev_g_clock.elf'
$map = Join-Path $build 'rev_g_clock.map'
& $linker --scatter (Join-Path $root 'stm32f103c8.sct') --entry=Reset_Handler --no_scanlib --no_startup --datacompressor=off --map --info=sizes,totals --list $map --output $elf @objects
if ($LASTEXITCODE -ne 0) { throw 'Link failed' }
& $converter --i32combined --output (Join-Path $build 'rev_g_clock.hex') $elf
if ($LASTEXITCODE -ne 0) { throw 'HEX conversion failed' }
& $converter --bincombined --output (Join-Path $build 'rev_g_clock.bin') $elf
if ($LASTEXITCODE -ne 0) { throw 'BIN conversion failed' }
Get-Item -LiteralPath (Join-Path $build 'rev_g_clock.hex'), (Join-Path $build 'rev_g_clock.bin'), $elf | Select-Object Name,Length
Select-String -LiteralPath $map -Pattern 'Total RO  Size|Total RW  Size|Total ROM Size'
