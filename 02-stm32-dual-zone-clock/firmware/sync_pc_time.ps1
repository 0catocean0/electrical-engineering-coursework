param([string]$Programmer = 'D:/stm32/ST-LINK Utility/ST-LINK_CLI.exe')
$ErrorActionPreference = 'Stop'
$log = Join-Path $PSScriptRoot 'build/rtc_sync_verified.txt'
$connection = @('-c', 'SWD', 'Freq=100', 'HOTPLUG')

function Read-Clock {
    $before = [DateTimeOffset]::Now
    $raw = & $Programmer @connection -r32 0x20004F80 0x7C
    if ($LASTEXITCODE -ne 0) { throw 'Unable to read device diagnostics' }
    $after = [DateTimeOffset]::Now
    $diagnostics = @(
        foreach ($row in $raw) {
            if ($row -match '^0x20004F[0-9A-Fa-f]{2}\s*:\s*(.+)$') {
                foreach ($word in (($Matches[1]).Trim() -split '\s+')) {
                    [Convert]::ToUInt32($word, 16)
                }
            }
        }
    )
    if ($diagnostics.Count -ne 31 -or $diagnostics[0] -ne 0x434C4B47) { throw 'Unexpected diagnostics or firmware version' }
    $stamp = '{0:D8}{1:D6}' -f $diagnostics[8], $diagnostics[9]
    $rtc = [datetime]::ParseExact($stamp, 'yyyyMMddHHmmss', [Globalization.CultureInfo]::InvariantCulture)
    [pscustomobject]@{Rtc=$rtc; Before=$before; After=$after; Data=$diagnostics}
}

function Get-ErrorSeconds($reading) {
    $elapsed = $reading.After.LocalDateTime - $reading.Before.LocalDateTime
    $estimate = $reading.Before.LocalDateTime.AddTicks([long]($elapsed.Ticks / 2))
    ($reading.Rtc - $estimate).TotalSeconds
}

$first = Read-Clock
if (($first.Data[3] -band 1) -eq 0) { throw 'DS3231 is unavailable on J2' }
$delay = 825
$matched = $false
foreach ($attempt in 1..2) {
    $now = [DateTimeOffset]::Now
    $target = $now.AddMilliseconds($delay)
    $date = ('0x{0:X8}' -f [uint32]$target.ToString('yyyyMMdd'))
    $time = ('0x{0:X8}' -f [uint32]$target.ToString('HHmmss'))
    $nonce = [uint32](($now.ToUnixTimeMilliseconds() % 2000000000) + 1)
    $request = ('0x{0:X8}' -f $nonce)
    $out = & $Programmer @connection -w32 0x20004FEC $date -w32 0x20004FF0 $time -w32 0x20004FF4 $request
    if ($LASTEXITCODE -ne 0) { $out; throw 'Failed to submit clock calibration' }
    $actual = Read-Clock
    if ($actual.Data[30] -ne $nonce) { throw 'DS3231 write was not acknowledged by firmware' }
    $errorSeconds = Get-ErrorSeconds $actual
    $offset = $now.ToString('zzz')
    "Attempt $attempt target $($target.ToString('yyyy-MM-dd HH:mm:ss zzz')) readback $($actual.Rtc.ToString('yyyy-MM-dd HH:mm:ss')) error to PC midpoint $([Math]::Round($errorSeconds,3)) s" | Tee-Object -FilePath $log -Append
    if ([Math]::Abs($errorSeconds) -le 1.4) { $matched = $true; break }
    $delay = [Math]::Max(0, $delay - [Math]::Round($errorSeconds * 1000))
}
if (!$matched) { throw 'Clock set but offset larger than the one-second readback tolerance' }
Start-Sleep -Milliseconds 1700
$later = Read-Clock
if ($later.Rtc -le $actual.Rtc -or [Math]::Abs((Get-ErrorSeconds $later)) -gt 1.4) { throw 'Clock did not continue to match system time' }
"RTC $($later.Rtc.ToString('yyyy-MM-dd HH:mm:ss')) $offset; PC $($later.After.ToString('yyyy-MM-dd HH:mm:ss.fff zzz')); clock advances." | Tee-Object -FilePath $log -Append
"I2C/SENSOR FLAGS=$($later.Data[3]); DHT sensor kind=$($later.Data[12]); temperature tenths=$($later.Data[13]); humidity=$($later.Data[14]); valid sensor samples=$($later.Data[6]); key events=$($later.Data[15])" | Tee-Object -FilePath $log -Append
