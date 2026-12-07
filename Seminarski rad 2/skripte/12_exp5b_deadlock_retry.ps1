# 12_exp5b_deadlock_retry.ps1   (odeljak 5.9)
# Transakcija menja dva nasumicna reda iz skupa 1..10. Rezimi: ordered, cross, retry.
# Vrednosti u radu: $seconds = 10, $reps = 5. Za probu skripta: $seconds = 5, $reps = 1 (5 s je prekratko za zakljucke).
# Napomena: pauza pre ponavljanja je 5 do 25 ms; dokumentacija preporucuje oko 1 do 3 s.
$cs = "Server=localhost;Database=SUBP_Seminarski2;Integrated Security=True;TrustServerCertificate=True;Max Pool Size=100"
$seconds = 10
$reps    = 5
$out     = "$HOME\exp5b_rezultati.csv"

$worker = {
    param($cs, $mode, $seconds, $startAt)
    $c = New-Object System.Data.SqlClient.SqlConnection $cs
    $c.Open()
    $cmd = $c.CreateCommand()
    $cmd.CommandText = "BEGIN TRAN; UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = @a; WAITFOR DELAY '00:00:00.010'; UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = @b; COMMIT;"
    $pa = $cmd.Parameters.Add("@a", [System.Data.SqlDbType]::Int)
    $pb = $cmd.Parameters.Add("@b", [System.Data.SqlDbType]::Int)
    $rnd = New-Object System.Random ([Guid]::NewGuid().GetHashCode())
    $ok = 0; $dead = 0; $retry = 0; $lost = 0; $err = 0; $lat = 0.0
    while ([DateTime]::UtcNow -lt $startAt) { Start-Sleep -Milliseconds 1 }
    $end = $startAt.AddSeconds($seconds)
    while ([DateTime]::UtcNow -lt $end) {
        $a = $rnd.Next(1, 11)
        do { $b = $rnd.Next(1, 11) } while ($b -eq $a)
        if ($mode -eq 'ordered' -and $a -gt $b) { $tmp = $a; $a = $b; $b = $tmp }
        $pa.Value = $a; $pb.Value = $b
        $t0 = [Diagnostics.Stopwatch]::StartNew()
        $attempt = 0; $done = $false
        while (-not $done) {
            $attempt++
            try { [void]$cmd.ExecuteNonQuery(); $ok++; $lat += $t0.Elapsed.TotalMilliseconds; $done = $true }
            catch {
                $e = $_.Exception
                while ($e.InnerException) { $e = $e.InnerException }
                if ($e -is [System.Data.SqlClient.SqlException] -and $e.Number -eq 1205) {
                    $dead++
                    if ($mode -eq 'retry' -and $attempt -lt 10) { $retry++; Start-Sleep -Milliseconds ($rnd.Next(5, 25)) }
                    else { $lost++; $done = $true }
                } else { $err++; $done = $true }
            }
        }
    }
    $c.Close()
    [pscustomobject]@{ ok = $ok; dead = $dead; retry = $retry; lost = $lost; err = $err; lat = $lat }
}

function Run-Test($workers, $mode, $seconds) {
    $pool = [runspacefactory]::CreateRunspacePool(1, $workers); $pool.Open()
    $startAt = [DateTime]::UtcNow.AddSeconds(2)
    $jobs = 1..$workers | ForEach-Object {
        $x = [powershell]::Create(); $x.RunspacePool = $pool
        [void]$x.AddScript($worker).AddArgument($cs).AddArgument($mode).AddArgument($seconds).AddArgument($startAt)
        [pscustomobject]@{ ps = $x; h = $x.BeginInvoke() }
    }
    $res = $jobs | ForEach-Object { $_.ps.EndInvoke($_.h); $_.ps.Dispose() }
    $pool.Close()
    $ok   = ($res | Measure-Object ok    -Sum).Sum
    $dead = ($res | Measure-Object dead  -Sum).Sum
    $retr = ($res | Measure-Object retry -Sum).Sum
    $lost = ($res | Measure-Object lost  -Sum).Sum
    $err  = ($res | Measure-Object err   -Sum).Sum
    $lat  = ($res | Measure-Object lat   -Sum).Sum
    [pscustomobject]@{
        Mode = $mode; Workers = $workers; TPS = [math]::Round($ok / $seconds, 1)
        AvgLatencyMs = if ($ok) { [math]::Round($lat / $ok, 2) } else { $null }
        Deadlocks = $dead; DeadlocksPerSec = [math]::Round($dead / $seconds, 1)
        Retries = $retr; Lost = $lost; Errors = $err
    }
}

"Zagrevanje (cross, 8 radnika, 5 s)..."; [void](Run-Test 8 'cross' 5)
$all = @()
foreach ($mode in 'ordered', 'cross', 'retry') {
    foreach ($n in 4, 8, 16) {
        for ($r = 1; $r -le $reps; $r++) {
            $row = Run-Test $n $mode $seconds
            $row | Add-Member -NotePropertyName Rep -NotePropertyValue $r
            $all += $row
            "$mode N=$n rep=$r : TPS=$($row.TPS) deadlocks=$($row.Deadlocks) lost=$($row.Lost)"
        }
    }
}
$all | Export-Csv $out -NoTypeInformation
"Sacuvano u $out"
$all | Format-Table Mode, Workers, Rep, TPS, AvgLatencyMs, Deadlocks, DeadlocksPerSec, Retries, Lost, Errors -AutoSize
