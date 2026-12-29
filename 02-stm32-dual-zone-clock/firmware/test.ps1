$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    $tests = @(
        @{Name='clock'; Files=@('src/clock.c','tests/test_clock.c')},
        @{Name='app'; Files=@('src/clock.c','src/display.c','tests/test_app.c')},
        @{Name='sensor'; Files=@('src/clock.c','src/sensor.c','tests/test_sensor.c')}
    )
    if (-not (Test-Path -LiteralPath 'build/build_time.h')) { throw 'Run build.ps1 first' }
    $log = 'build/host_test_results.txt'
    foreach ($test in $tests) {
        $output = 'build/test_' + $test.Name + '.exe'
        $inputFiles = $test.Files
        & gcc -std=c11 -O2 -Wall -Wextra -Werror -DFIRMWARE_HOST_TEST -I src -I build @inputFiles -o $output
        if ($LASTEXITCODE -ne 0) { throw "Host test compile failed: $($test.Name)" }
        $result = & $output
        if ($LASTEXITCODE -ne 0) { throw "Host test failed: $($test.Name)" }
        if ($test.Name -eq 'clock') { $result | Set-Content -LiteralPath $log -Encoding UTF8 }
        else { $result | Add-Content -LiteralPath $log -Encoding UTF8 }
        $result
    }
} finally { Pop-Location }
