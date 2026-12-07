# 11_exp5_propusnost.ps1   (odeljak 5.8)
# Propusnost: 'spread' (nasumicni redovi) i 'hot' (uvek red 1).
# Vrednosti u radu: $seconds = 10, $reps = 5. Za probu skripta: $seconds = 5, $reps = 1.
$cs = "Server=localhost;Database=SUBP_Seminarski2;Integrated Security=True;TrustServerCertificate=True;Max Pool Size=100"
$seconds = 10
$reps    = 5
$out     = "$HOME\exp5_rezultati.csv"

$worker = {
    param($cs, $mode, $seconds, $startAt)
    $c = New-Object System.Data.SqlClient.SqlConnection $cs
    $c.Open()
    $cmd = $c.CreateCommand()
    $cmd.CommandText = "BEGIN TRAN; UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = @id; WAITFOR DELAY '00:00:00.010'; COMMIT;"
    $p = $cmd.Parameters.Add("@id", [System.Data.SqlDbType]::Int)
    $rnd = New-Object System.Random ([Guid]::NewGuid().GetHashCode())
    $ok = 0; $dead = 0; $err = 0; $lat = 0.0
    while ([DateTime]::UtcNow -lt $startAt) { Start-Sleep -Milliseconds 1 }
    $end = $startAt.AddSeconds($seconds)
    while ([DateTime]::UtcNow -lt $end) {
        if ($mode -eq 'hot') { $p.Value = 1 } else { $p.Value = $rnd.Next(1, 200001) }
        $t = [Diagnostics.Stopwatch]::StartNew()
        try { [void]$cmd.ExecuteNonQuery(); $ok++; $lat += $t.Elapsed.TotalMilliseconds }
        catch {
            $e = $_.Exception
            while ($e.InnerException) { $e = $e.InnerException }
            if ($e -is [System.Data.SqlClient.SqlException] -and $e.Number -eq 1205) { $dead++ } else { $err++ }
        }
    }
    $c.Close()
    [pscustomobject]@{ ok = $ok; dead = $dead; err = $err; lat = $lat }
}

function Get-LckWaits {
    $c = New-Object System.Data.SqlClient.SqlConnection $cs
    $c.Open()
    $cmd = $c.CreateCommand()
    $cmd.CommandText = "SELECT ISNULL(SUM(wait_time_ms),0), ISNULL(SUM(waiting_tasks_count),0) FROM sys.dm_os_wait_stats WHERE wait_type LIKE 'LCK_M_%'"
    $r = $cmd.ExecuteReader(); [void]$r.Read()
    $v = [pscustomobject]@{ ms = [double]$r[0]; n = [double]$r[1] }
    $r.Close(); $c.Close(); $v
}

function Run-Test($workers, $mode, $seconds) {
    $pool = [runspacefactory]::CreateRunspacePool(1, $workers); $pool.Open()
    $w0 = Get-LckWaits
    $startAt = [DateTime]::UtcNow.AddSeconds(2)
    $jobs = 1..$workers | ForEach-Object {
        $x = [powershell]::Create(); $x.RunspacePool = $pool
        [void]$x.AddScript($worker).AddArgument($cs).AddArgument($mode).AddArgument($seconds).AddArgument($startAt)
        [pscustomobject]@{ ps = $x; h = $x.BeginInvoke() }
    }
    $res = $jobs | ForEach-Object { $_.ps.EndInvoke($_.h); $_.ps.Dispose() }
    $pool.Close()
    $w1 = Get-LckWaits
    $ok   = ($res | Measure-Object ok   -Sum).Sum
    $dead = ($res | Measure-Object dead -Sum).Sum
    $err  = ($res | Measure-Object err  -Sum).Sum
    $lat  = ($res | Measure-Object lat  -Sum).Sum
    [pscustomobject]@{
        Mode = $mode; Workers = $workers; TPS = [math]::Round($ok / $seconds, 1)
        AvgLatencyMs = if ($ok) { [math]::Round($lat / $ok, 2) } else { $null }
        Deadlocks = $dead; Errors = $err
        LckWaitMs = [math]::Round($w1.ms - $w0.ms); LckWaitCount = [math]::Round($w1.n - $w0.n)
    }
}

"Zagrevanje..."; [void](Run-Test 4 'spread' 5)
$all = @()
foreach ($mode in 'spread', 'hot') {
    foreach ($n in 1, 2, 4, 8, 16) {
        for ($r = 1; $r -le $reps; $r++) {
            $row = Run-Test $n $mode $seconds
            $row | Add-Member -NotePropertyName Rep -NotePropertyValue $r
            $all += $row
            $row | Format-Table -AutoSize | Out-String -Width 200
        }
    }
}
$all | Export-Csv $out -NoTypeInformation
"Sacuvano u $out"
$all | Format-Table Mode, Workers, Rep, TPS, AvgLatencyMs, Deadlocks, Errors, LckWaitMs, LckWaitCount -AutoSize
