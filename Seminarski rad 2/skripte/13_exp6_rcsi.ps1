# 13_exp6_rcsi.ps1   (odeljak 5.10)
# Dva pisca nad redom 1 i 0, 1, 4, 8 citalaca. Skripta sama prepozna da li je RCSI uključen (RC ili RCSI)
# i upise rezultat u exp6_RC.csv odnosno exp6_RCSI.csv.
# Vrednosti u radu: $seconds = 10, $reps = 5. Za probu skripta: $seconds = 5, $reps = 1.
$cs = "Server=localhost;Database=SUBP_Seminarski2;Integrated Security=True;TrustServerCertificate=True;Max Pool Size=100"
$seconds = 10
$reps    = 5
$writers = 2

function Get-Rcsi {
    $c = New-Object System.Data.SqlClient.SqlConnection $cs; $c.Open()
    $cmd = $c.CreateCommand()
    $cmd.CommandText = "SELECT is_read_committed_snapshot_on FROM sys.databases WHERE name = 'SUBP_Seminarski2'"
    $v = [int]$cmd.ExecuteScalar(); $c.Close()
    if ($v -eq 1) { 'RCSI' } else { 'RC' }
}
$label = Get-Rcsi
$out = "$HOME\exp6_$label.csv"
"Stanje baze: $label"

$worker = {
    param($cs, $role, $seconds, $startAt)
    $c = New-Object System.Data.SqlClient.SqlConnection $cs; $c.Open()
    $cmd = $c.CreateCommand()
    if ($role -eq 'writer') { $cmd.CommandText = "BEGIN TRAN; UPDATE dbo.Racuni SET Saldo = Saldo + 1 WHERE RacunId = 1; WAITFOR DELAY '00:00:00.010'; COMMIT;" }
    else                    { $cmd.CommandText = "SELECT Saldo FROM dbo.Racuni WHERE RacunId = 1" }
    $ok = 0; $err = 0; $lat = 0.0; $max = 0.0
    while ([DateTime]::UtcNow -lt $startAt) { Start-Sleep -Milliseconds 1 }
    $end = $startAt.AddSeconds($seconds)
    while ([DateTime]::UtcNow -lt $end) {
        $t = [Diagnostics.Stopwatch]::StartNew()
        try {
            if ($role -eq 'writer') { [void]$cmd.ExecuteNonQuery() } else { [void]$cmd.ExecuteScalar() }
            $ms = $t.Elapsed.TotalMilliseconds; $ok++; $lat += $ms; if ($ms -gt $max) { $max = $ms }
        } catch { $err++ }
    }
    $c.Close()
    [pscustomobject]@{ role = $role; ok = $ok; err = $err; lat = $lat; max = $max }
}

function Get-LckWaits {
    $c = New-Object System.Data.SqlClient.SqlConnection $cs; $c.Open()
    $cmd = $c.CreateCommand()
    $cmd.CommandText = "SELECT ISNULL(SUM(wait_time_ms),0), ISNULL(SUM(waiting_tasks_count),0) FROM sys.dm_os_wait_stats WHERE wait_type LIKE 'LCK_M_%'"
    $r = $cmd.ExecuteReader(); [void]$r.Read()
    $v = [pscustomobject]@{ ms = [double]$r[0]; n = [double]$r[1] }
    $r.Close(); $c.Close(); $v
}

function Run-Test($writers, $readers, $seconds) {
    $total = $writers + $readers
    $pool = [runspacefactory]::CreateRunspacePool(1, $total); $pool.Open()
    $w0 = Get-LckWaits
    $startAt = [DateTime]::UtcNow.AddSeconds(2)
    $roles = @(); 1..$writers | ForEach-Object { $roles += 'writer' }; if ($readers -gt 0) { 1..$readers | ForEach-Object { $roles += 'reader' } }
    $jobs = $roles | ForEach-Object {
        $x = [powershell]::Create(); $x.RunspacePool = $pool
        [void]$x.AddScript($worker).AddArgument($cs).AddArgument($_).AddArgument($seconds).AddArgument($startAt)
        [pscustomobject]@{ ps = $x; h = $x.BeginInvoke() }
    }
    $res = $jobs | ForEach-Object { $_.ps.EndInvoke($_.h); $_.ps.Dispose() }
    $pool.Close()
    $w1 = Get-LckWaits
    $wr = $res | Where-Object { $_.role -eq 'writer' }
    $rd = $res | Where-Object { $_.role -eq 'reader' }
    $wok = ($wr | Measure-Object ok -Sum).Sum; $wlat = ($wr | Measure-Object lat -Sum).Sum
    $rok = if ($rd) { ($rd | Measure-Object ok -Sum).Sum } else { 0 }
    $rlat = if ($rd) { ($rd | Measure-Object lat -Sum).Sum } else { 0 }
    $rmax = if ($rd) { ($rd | Measure-Object max -Maximum).Maximum } else { 0 }
    [pscustomobject]@{
        State = $label; Writers = $writers; Readers = $readers
        WriterTPS = [math]::Round($wok / $seconds, 1)
        WriterLatMs = if ($wok) { [math]::Round($wlat / $wok, 2) } else { $null }
        ReaderTPS = [math]::Round($rok / $seconds, 1)
        ReaderLatMs = if ($rok) { [math]::Round($rlat / $rok, 3) } else { $null }
        ReaderMaxMs = [math]::Round($rmax, 1)
        Errors = ($res | Measure-Object err -Sum).Sum
        LckWaitMs = [math]::Round($w1.ms - $w0.ms); LckWaitCount = [math]::Round($w1.n - $w0.n)
    }
}

"Zagrevanje..."; [void](Run-Test $writers 2 5)
$all = @()
foreach ($n in 0, 1, 4, 8) {
    for ($r = 1; $r -le $reps; $r++) {
        $row = Run-Test $writers $n $seconds
        $row | Add-Member -NotePropertyName Rep -NotePropertyValue $r
        $all += $row
        "$label readers=$n rep=$r : writerTPS=$($row.WriterTPS) readerTPS=$($row.ReaderTPS) readerLat=$($row.ReaderLatMs)ms"
    }
}
$all | Export-Csv $out -NoTypeInformation
"Sacuvano u $out"
$all | Format-Table State, Readers, Rep, WriterTPS, WriterLatMs, ReaderTPS, ReaderLatMs, ReaderMaxMs, Errors, LckWaitMs, LckWaitCount -AutoSize
