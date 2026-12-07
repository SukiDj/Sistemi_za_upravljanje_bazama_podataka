# E6: ublazavanje uticaja analitike na OLTP u mesanom opterecenju (SQL Server 2025)
# Isti dizajn kao E3, ali analiticki upiti se izvrsavaju sa razlicitim ogranicenjem paralelizma (OPTION (MAXDOP n)).
# Scenariji po tabeli i ponavljanju: OLTP (samo OLTP), pa za svaki MAXDOP iz liste: ANALITIKA (sama) i MESANO (OLTP + analitika).
# Belezi se i da li je u bazi ukljucen RCSI (READ_COMMITTED_SNAPSHOT), pa se ista skripta koristi za oba dela eksperimenta.
# Rezultati se dopisuju u e6_rezultati.csv u tekucem folderu.

# PODESAVANJA
$Server       = "localhost"
$Baza         = "SUBP_Seminarski3"
$Tabele       = @("Orders_A", "Orders_B", "Orders_D")
$MaxdopLista  = @(8, 2)    # redosled ostaje: 8 je referenca u istoj seriji, prava: 8, 4, 2, 1
$Trajanje     = 15               # sekundi po scenariju (probna serija: 6 - 15)
$Ponavljanja  = 3                # (probna serija: 1 - 3)
$Serija       = 4                # PROMENI za svako novo pokretanje (probna = 1, prava = 2, RCSI deo = 3), da se ne ponove OrderId
$OltpRadnika  = 4
$AnaRadnika   = 1
$Zagrevanje   = 5                # sekundi zagrevanja pre svake tabele (rezultat se odbacuje); probna: 3 - 5
$Csv          = Join-Path (Get-Location) "e6b_rezultati.csv"
# Za Windows autentifikaciju
$ConnStr      = "Server=$Server;Database=$Baza;Integrated Security=SSPI;TrustServerCertificate=True;Pooling=False;Application Name=E6"
$Cekanja      = @("WRITELOG", "LCK_M_S", "LCK_M_X", "LCK_M_U", "LCK_M_IX", "CXPACKET", "CXCONSUMER", "SOS_SCHEDULER_YIELD", "PAGELATCH_EX", "PAGELATCH_SH")

# RADNIK: OLTP
$oltpBlok = {
    param($ConnStr, $Tabela, $KrajTicks, $IdBase, $Seed)
    $conn = New-Object System.Data.SqlClient.SqlConnection($ConnStr)
    $conn.Open()
    $rnd = New-Object System.Random($Seed)
    $lat = New-Object 'System.Collections.Generic.List[double]'
    $greske = 0
    $brojac = 0

    $cRead = $conn.CreateCommand()
    $cRead.CommandText = "SELECT CustomerId, Amount, Status FROM dbo.$Tabela WHERE OrderId = @id"
    [void]$cRead.Parameters.Add("@id", [System.Data.SqlDbType]::Int)

    $cUpd = $conn.CreateCommand()
    $cUpd.CommandText = "UPDATE dbo.$Tabela SET Status = CASE WHEN Status = 3 THEN 2 ELSE 3 END, Amount = Amount + 1 WHERE OrderId = @id"
    [void]$cUpd.Parameters.Add("@id", [System.Data.SqlDbType]::Int)

    $cIns = $conn.CreateCommand()
    $cIns.CommandText = "INSERT INTO dbo.$Tabela (OrderId, CustomerId, ProductId, Region, Status, OrderDate, Amount) VALUES (@id, @c, @p, @r, 1, @d, @a)"
    [void]$cIns.Parameters.Add("@id", [System.Data.SqlDbType]::Int)
    [void]$cIns.Parameters.Add("@c", [System.Data.SqlDbType]::Int)
    [void]$cIns.Parameters.Add("@p", [System.Data.SqlDbType]::Int)
    [void]$cIns.Parameters.Add("@r", [System.Data.SqlDbType]::TinyInt)
    [void]$cIns.Parameters.Add("@d", [System.Data.SqlDbType]::DateTime2)
    $pa = $cIns.Parameters.Add("@a", [System.Data.SqlDbType]::Decimal)
    $pa.Precision = 12
    $pa.Scale = 2

    $osnova = [DateTime]"2028-01-01"
    $sw = New-Object System.Diagnostics.Stopwatch
    $t0 = [DateTime]::UtcNow
    while ([DateTime]::UtcNow.Ticks -lt $KrajTicks) {
        $x = $rnd.Next(100)
        $sw.Restart()
        try {
            if ($x -lt 50) {
                $cRead.Parameters["@id"].Value = $rnd.Next(1, 10000001)
                $rd = $cRead.ExecuteReader()
                while ($rd.Read()) { }
                $rd.Close()
            }
            elseif ($x -lt 80) {
                $cUpd.Parameters["@id"].Value = $rnd.Next(1, 10000001)
                [void]$cUpd.ExecuteNonQuery()
            }
            else {
                $brojac++
                $cIns.Parameters["@id"].Value = [int]($IdBase + $brojac)
                $cIns.Parameters["@c"].Value = $rnd.Next(1, 100001)
                $cIns.Parameters["@p"].Value = $rnd.Next(1, 5001)
                $cIns.Parameters["@r"].Value = [byte]$rnd.Next(1, 11)
                $cIns.Parameters["@d"].Value = $osnova.AddMinutes($brojac)
                $cIns.Parameters["@a"].Value = [decimal]($rnd.Next(0, 100000) / 100.0)
                [void]$cIns.ExecuteNonQuery()
            }
            $sw.Stop()
            $lat.Add($sw.Elapsed.TotalMilliseconds)
        }
        catch {
            $sw.Stop()
            $greske++
            if ($rd -ne $null -and -not $rd.IsClosed) { $rd.Close() }
        }
    }
    $sek = ([DateTime]::UtcNow - $t0).TotalSeconds
    $conn.Close()
    return [pscustomobject]@{ Lat = $lat.ToArray(); Greske = $greske; Sek = $sek }
}

# RADNIK: ANALITIKA (sa OPTION (MAXDOP n))
$anaBlok = {
    param($ConnStr, $Tabela, $KrajTicks, $Maxdop)
    $conn = New-Object System.Data.SqlClient.SqlConnection($ConnStr)
    $conn.Open()
    $opt = " OPTION (MAXDOP $Maxdop)"
    $upiti = @(
        @{ Id = "Q1"; Sql = ("SELECT YEAR(OrderDate), MONTH(OrderDate), COUNT_BIG(*), SUM(Amount) FROM dbo.$Tabela WHERE Status = 3 GROUP BY YEAR(OrderDate), MONTH(OrderDate)" + $opt) },
        @{ Id = "Q2"; Sql = ("SELECT TOP (10) CustomerId, SUM(Amount) FROM dbo.$Tabela GROUP BY CustomerId ORDER BY SUM(Amount) DESC" + $opt) },
        @{ Id = "Q3"; Sql = ("SELECT Region, COUNT_BIG(*), AVG(Amount) FROM dbo.$Tabela WHERE OrderDate >= '2025-06-01' AND OrderDate < '2025-07-01' GROUP BY Region" + $opt) },
        @{ Id = "Q4"; Sql = ("SELECT TOP (10) ProductId, SUM(Amount) FROM dbo.$Tabela WHERE Region = 5 AND OrderDate >= '2025-01-01' AND OrderDate < '2026-01-01' GROUP BY ProductId ORDER BY SUM(Amount) DESC" + $opt) }
    )
    $lat = @{}
    foreach ($q in "Q1", "Q2", "Q3", "Q4") { $lat[$q] = New-Object 'System.Collections.Generic.List[double]' }
    $sw = New-Object System.Diagnostics.Stopwatch
    $i = 0
    $greske = 0
    while ([DateTime]::UtcNow.Ticks -lt $KrajTicks) {
        $q = $upiti[$i % 4]
        $i++
        $cmd = $conn.CreateCommand()
        $cmd.CommandText = $q.Sql
        $cmd.CommandTimeout = 300
        $sw.Restart()
        try {
            $rd = $cmd.ExecuteReader()
            while ($rd.Read()) { }
            $rd.Close()
            $sw.Stop()
            $lat[$q.Id].Add($sw.Elapsed.TotalMilliseconds)
        }
        catch {
            $sw.Stop()
            $greske++
        }
    }
    $conn.Close()
    return [pscustomobject]@{ Q1 = $lat["Q1"].ToArray(); Q2 = $lat["Q2"].ToArray(); Q3 = $lat["Q3"].ToArray(); Q4 = $lat["Q4"].ToArray(); Greske = $greske }
}

# POMOCNE FUNKCIJE
$pool = [RunspaceFactory]::CreateRunspacePool(1, 16)
$pool.Open()
$ctrl = New-Object System.Data.SqlClient.SqlConnection($ConnStr)
$ctrl.Open()

$cmdRcsi = $ctrl.CreateCommand()
$cmdRcsi.CommandText = "SELECT CAST(is_read_committed_snapshot_on AS int) FROM sys.databases WHERE name = DB_NAME()"
$Rcsi = [int]$cmdRcsi.ExecuteScalar()

function Get-Waits {
    $cmd = $ctrl.CreateCommand()
    $cmd.CommandText = "SELECT wait_type, wait_time_ms FROM sys.dm_os_wait_stats WHERE wait_type IN ('" + ($Cekanja -join "','") + "')"
    $h = @{}
    $rd = $cmd.ExecuteReader()
    while ($rd.Read()) { $h[$rd.GetString(0)] = [int64]$rd.GetInt64(1) }
    $rd.Close()
    return $h
}

function Run-Scenario($Tabela, $Scen, $Rep, $Sek, $NOltp, $NAna, $IdBase, $Zapis, $Maxdop) {
    $w0 = Get-Waits
    $kraj = [DateTime]::UtcNow.AddSeconds($Sek).Ticks
    $poslovi = @()
    for ($w = 0; $w -lt $NOltp; $w++) {
        $ps = [powershell]::Create()
        $ps.RunspacePool = $pool
        [void]$ps.AddScript($oltpBlok).AddArgument($ConnStr).AddArgument($Tabela).AddArgument($kraj).AddArgument([int]($IdBase + $w * 100000)).AddArgument([int]($Rep * 1000 + $w))
        $poslovi += [pscustomobject]@{ Tip = "O"; PS = $ps; H = $ps.BeginInvoke(); Rez = $null }
    }
    for ($w = 0; $w -lt $NAna; $w++) {
        $ps = [powershell]::Create()
        $ps.RunspacePool = $pool
        [void]$ps.AddScript($anaBlok).AddArgument($ConnStr).AddArgument($Tabela).AddArgument($kraj).AddArgument([int]$Maxdop)
        $poslovi += [pscustomobject]@{ Tip = "A"; PS = $ps; H = $ps.BeginInvoke(); Rez = $null }
    }
    foreach ($p in $poslovi) {
        $out = $p.PS.EndInvoke($p.H)
        if ($p.PS.HadErrors) {
            foreach ($e in $p.PS.Streams.Error) { Write-Host ("GRESKA radnika: " + $e) -ForegroundColor Red }
        }
        $p.Rez = $out[0]
        $p.PS.Dispose()
    }
    $w1 = Get-Waits

    $svi = New-Object 'System.Collections.Generic.List[double]'
    $tps = 0.0
    $greskeO = 0
    foreach ($p in ($poslovi | Where-Object { $_.Tip -eq "O" })) {
        $r = $p.Rez
        if ($r.Lat.Count -gt 0) {
            $svi.AddRange([double[]]$r.Lat)
            $tps += $r.Lat.Count / $r.Sek
        }
        $greskeO += $r.Greske
    }
    $mean = $null
    $p95 = $null
    if ($svi.Count -gt 0) {
        $arr = $svi.ToArray()
        [Array]::Sort($arr)
        $mean = [Math]::Round(($arr | Measure-Object -Average).Average, 3)
        $p95 = [Math]::Round($arr[[int][Math]::Floor(0.95 * ($arr.Length - 1))], 3)
    }

    $anaMean = @{}
    $anaCnt = 0
    $greskeA = 0
    foreach ($q in "Q1", "Q2", "Q3", "Q4") {
        $vals = New-Object 'System.Collections.Generic.List[double]'
        foreach ($p in ($poslovi | Where-Object { $_.Tip -eq "A" })) {
            if ($p.Rez.$q.Count -gt 0) { $vals.AddRange([double[]]$p.Rez.$q) }
        }
        $anaCnt += $vals.Count
        if ($vals.Count -gt 0) { $anaMean[$q] = [Math]::Round(($vals.ToArray() | Measure-Object -Average).Average, 1) } else { $anaMean[$q] = $null }
    }
    foreach ($p in ($poslovi | Where-Object { $_.Tip -eq "A" })) { $greskeA += $p.Rez.Greske }

    $red = [ordered]@{
        Serija = $Serija; RCSI = $Rcsi; Ponavljanje = $Rep; Tabela = $Tabela; Scenarij = $Scen; Maxdop = $Maxdop
        OLTP_TPS = [Math]::Round($tps, 1); OLTP_Tx = $svi.Count
        OLTP_srednje_ms = $mean; OLTP_p95_ms = $p95; OLTP_greske = $greskeO
        ANA_upita = $anaCnt; Q1_ms = $anaMean["Q1"]; Q2_ms = $anaMean["Q2"]; Q3_ms = $anaMean["Q3"]; Q4_ms = $anaMean["Q4"]; ANA_greske = $greskeA
    }
    foreach ($c in $Cekanja) {
        $d = 0
        if ($w1.ContainsKey($c)) { $d = $w1[$c] }
        if ($w0.ContainsKey($c)) { $d = $d - $w0[$c] }
        $red["W_" + $c] = $d
    }
    $obj = [pscustomobject]$red
    Write-Host ("{0} | rep {1} | {2,-10} | MAXDOP {3} | OLTP {4,8} TPS, srednje {5} ms, p95 {6} ms (greske {7}) | ANA upita {8} (Q1 {9}, Q2 {10}, Q3 {11}, Q4 {12} ms)" -f $Tabela, $Rep, $Scen, $Maxdop, $obj.OLTP_TPS, $obj.OLTP_srednje_ms, $obj.OLTP_p95_ms, $greskeO, $anaCnt, $anaMean["Q1"], $anaMean["Q2"], $anaMean["Q3"], $anaMean["Q4"])
    if ($Zapis) { $obj | Export-Csv -Path $Csv -Append -NoTypeInformation -Encoding UTF8 }
}

# GLAVNA PETLJA
$pomeraj = ($Serija - 1) * 300000000
Write-Host ("Pocetak: " + (Get-Date) + " | RCSI = " + $Rcsi + " | CSV: " + $Csv)
for ($rep = 1; $rep -le $Ponavljanja; $rep++) {
    foreach ($t in $Tabele) {
        $osn = 400000000 + $pomeraj + ($rep - 1) * 50000000
        Run-Scenario $t "ZAGREVANJE" $rep $Zagrevanje $OltpRadnika $AnaRadnika $osn $false 8
        Run-Scenario $t "OLTP"       $rep $Trajanje   $OltpRadnika 0           ($osn + 1000000) $true 0
        $m = 0
        foreach ($md in $MaxdopLista) {
            Run-Scenario $t "ANALITIKA" $rep $Trajanje 0            $AnaRadnika 0                          $true $md
            Run-Scenario $t "MESANO"    $rep $Trajanje $OltpRadnika $AnaRadnika ($osn + (2 + $m) * 1000000) $true $md
            $m++
        }
    }
}
$pool.Close()
$ctrl.Close()
Write-Host ("Zavrseno: " + (Get-Date) + " | rezultati: " + $Csv)
