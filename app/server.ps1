# KiCad Symbol Fields Editor - local server, started by "KiCad Symbol Fields Editor.cmd"
# - serves the files of this folder (index.html, styles.css, js/...) on
#   http://localhost/app/<random token>/ (only this computer, only with the token)
# - opens it in an Edge/Chrome app window with its own profile
# - opens/saves .kicad_sym anywhere on the PC through Windows Open/Save dialogs
# - keeps <file>.bak before the first save of each file in a session
# - remembers the last library in %APPDATA%\KiCadSymbolFieldsEditor\settings.json
# - quits when the app window is closed

$ErrorActionPreference = 'Stop'
$KsfeName = 'KiCad Symbol Fields Editor'
$haveForms = $true
try { Add-Type -AssemblyName System.Windows.Forms; Add-Type -AssemblyName System.Drawing } catch { $haveForms = $false }

function Fail([string]$msg) {
    if ($haveForms) { [void][System.Windows.Forms.MessageBox]::Show($msg, $KsfeName, 'OK', 'Error') }
    else { Write-Host $msg }
}

try {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $appDir = [IO.Path]::GetFullPath($PSScriptRoot)
    $self = $env:KSFE_SELF   # the launcher .cmd (target of shortcuts)
    if (-not $self) { $self = Join-Path (Split-Path -Parent $appDir) 'KiCad Symbol Fields Editor.cmd' }
    $mime = @{ '.html' = 'text/html; charset=utf-8'; '.css' = 'text/css; charset=utf-8'; '.js' = 'text/javascript; charset=utf-8';
               '.ico' = 'image/x-icon'; '.svg' = 'image/svg+xml'; '.png' = 'image/png'; '.json' = 'application/json; charset=utf-8' }

    $cfgDir = Join-Path ([Environment]::GetFolderPath('ApplicationData')) 'KiCadSymbolFieldsEditor'
    [void](New-Item -ItemType Directory -Force -Path $cfgDir)
    $settingsFile = Join-Path $cfgDir 'settings.json'
    $serverFile   = Join-Path $cfgDir 'server.json'
    $profileDir   = Join-Path $cfgDir 'browser'

    function JStr([string]$v) {
        if ($null -eq $v) { return '""' }
        return '"' + ($v -replace '\\', '\\' -replace '"', '\"' -replace "`r", '\r' -replace "`n", '\n' -replace "`t", '\t') + '"'
    }

    $layoutFile = Join-Path $cfgDir 'layout.json'
    $lastFile = ''
    $recent = @()
    if (Test-Path -LiteralPath $settingsFile) {
        try {
            $j = [IO.File]::ReadAllText($settingsFile, [Text.Encoding]::UTF8) | ConvertFrom-Json
            if ($j.lastFile) { $lastFile = [string]$j.lastFile }
            if ($j.recent) { $recent = @($j.recent | ForEach-Object { [string]$_ }) }
        } catch { }
    }
    function SetLastFile([string]$p) {
        if ($script:lastFile -eq $p -and $script:recent.Count -gt 0 -and $script:recent[0] -eq $p) { return }
        $script:lastFile = $p
        $script:recent = @(@($p) + @($script:recent | Where-Object { $_ -ne $p }) | Select-Object -First 10)
        $rj = ($script:recent | ForEach-Object { JStr $_ }) -join ','
        [IO.File]::WriteAllText($settingsFile, '{"lastFile":' + (JStr $p) + ',"recent":[' + $rj + ']}', $utf8)
    }

    function FindBrowser {
        $c = @()
        foreach ($exe in 'msedge.exe', 'chrome.exe') {
            foreach ($hive in 'HKCU:', 'HKLM:') {
                try {
                    $v = (Get-ItemProperty -LiteralPath "$hive\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\$exe" -ErrorAction Stop).'(default)'
                    if ($v) { $c += $v }
                } catch { }
            }
        }
        $c += "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
              "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
              "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
              "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
              "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe"
        foreach ($p in $c) { if ($p) { $p = $p.Trim('"'); if (Test-Path -LiteralPath $p) { return $p } } }
        return $null
    }
    function OpenWindow([string]$url) {
        if ($env:KSFE_NOBROWSER) { return $null }
        $b = FindBrowser
        if ($b) {
            $a = @("--app=$url", "--user-data-dir=`"$profileDir`"", '--no-first-run', '--no-default-browser-check')
            if (-not (Test-Path -LiteralPath $profileDir)) { $a += '--window-size=1600,950' }
            return (Start-Process -FilePath $b -ArgumentList $a -PassThru)
        }
        Start-Process $url
        return $null
    }

    # ---- already running? just open another window of it
    if (Test-Path -LiteralPath $serverFile) {
        try {
            $s = [IO.File]::ReadAllText($serverFile, [Text.Encoding]::UTF8) | ConvertFrom-Json
            $u = "http://localhost:$($s.port)/app/$($s.token)/"
            $r = Invoke-WebRequest -UseBasicParsing -Uri ($u + 'api/ping') -TimeoutSec 2
            if ($r.StatusCode -eq 200) { [void](OpenWindow $u); exit }
        } catch { }
    }

    # ---- start the server
    $token = [guid]::NewGuid().ToString('N')
    $listener = $null
    $port = 8765
    while (-not $listener) {
        $l = New-Object System.Net.HttpListener
        $l.Prefixes.Add("http://localhost:$port/")
        try { $l.Start(); $listener = $l }
        catch { $l.Close(); $port++; if ($port -gt 8800) { throw 'Nelze otevrit zadny port 8765-8800.' } }
    }
    $base = "/app/$token/"
    $url  = "http://localhost:$port$base"
    [IO.File]::WriteAllText($serverFile, "{`"port`":$port,`"token`":`"$token`"}", $utf8)
    Write-Host "$KsfeName bezi na $url"
    $proc = OpenWindow $url

    function Send($ctx, [int]$code, [byte[]]$bytes, [string]$type) {
        $r = $ctx.Response
        $r.StatusCode = $code
        $r.ContentType = $type
        $r.Headers['Cache-Control'] = 'no-store'
        $r.ContentLength64 = $bytes.Length
        $r.OutputStream.Write($bytes, 0, $bytes.Length)
        $r.OutputStream.Close()
    }
    function SendText($ctx, [int]$code, [string]$text, [string]$type = 'text/plain; charset=utf-8') {
        Send $ctx $code ($utf8.GetBytes($text)) $type
    }
    function SendJson($ctx, [string]$json) { SendText $ctx 200 $json 'application/json; charset=utf-8' }
    function Q($req, [string]$name) {
        $raw = $req.RawUrl; $i = $raw.IndexOf('?')
        if ($i -lt 0) { return '' }
        foreach ($kv in $raw.Substring($i + 1).Split('&')) {
            $k = $kv.IndexOf('=')
            if ($k -gt 0 -and [Uri]::UnescapeDataString($kv.Substring(0, $k)) -eq $name) {
                return [Uri]::UnescapeDataString($kv.Substring($k + 1).Replace('+', ' '))
            }
        }
        return ''
    }
    function LibPath([string]$p) {
        if ([string]::IsNullOrEmpty($p)) { return $null }
        if (-not [IO.Path]::IsPathRooted($p)) { return $null }
        if (-not $p.ToLower().EndsWith('.kicad_sym')) { return $null }
        return [IO.Path]::GetFullPath($p)
    }
    function Mtime([string]$p) {
        if (-not (Test-Path -LiteralPath $p)) { return '' }
        return [string]((Get-Item -LiteralPath $p).LastWriteTimeUtc.Ticks)
    }
    function StartDir([string]$d) {
        if (-not [string]::IsNullOrEmpty($d) -and (Test-Path -LiteralPath $d -PathType Container)) { return $d }
        if ($script:lastFile) { $ld = Split-Path -Parent $script:lastFile; if (Test-Path -LiteralPath $ld -PathType Container) { return $ld } }
        return [Environment]::GetFolderPath('MyDocuments')
    }
    function NewOwner {
        $f = New-Object System.Windows.Forms.Form
        $f.TopMost = $true; $f.ShowInTaskbar = $false; $f.Opacity = 0
        $f.StartPosition = 'CenterScreen'; $f.Size = New-Object System.Drawing.Size(1, 1)
        $f.Show(); $f.Activate()
        return $f
    }
    $filter = 'KiCad knihovna symbolu (*.kicad_sym)|*.kicad_sym|Vsechny soubory (*.*)|*.*'

    $backedUp = @{}
    $clients  = @{}
    $byeAt    = $null
    $lastSeen = Get-Date
    $lastTick = Get-Date
    $task = $listener.GetContextAsync()
    while ($true) {
        $got = $task.Wait(1000)
        $now = Get-Date
        if (($now - $lastTick).TotalSeconds -gt 15) { $lastSeen = $now }   # computer was asleep
        $lastTick = $now
        if (-not $got) {
            $idle = ($now - $lastSeen).TotalSeconds
            if ($byeAt -and $clients.Count -eq 0 -and $lastSeen -le $byeAt -and ($now - $byeAt).TotalSeconds -gt 2.5) { break }
            $alive = $proc -and -not $proc.HasExited
            if ($proc -and $proc.HasExited -and $idle -gt 8) { break }
            if (-not $alive -and $idle -gt 180) { break }
            continue
        }
        $ctx  = $task.Result
        $task = $listener.GetContextAsync()
        $req  = $ctx.Request
        $p    = $req.Url.AbsolutePath
        if (-not $p.StartsWith($base)) { try { SendText $ctx 404 'Not found' } catch { }; continue }
        $lastSeen = Get-Date
        $isBye = $false
        try {
            $rel = $p.Substring($base.Length)
            switch ($rel) {
                { -not $_.StartsWith('api/') } {
                    # static files of the app folder
                    $relFile = if ($_ -eq '') { 'index.html' } else { [Uri]::UnescapeDataString($_) }
                    $full = [IO.Path]::GetFullPath((Join-Path $appDir $relFile))
                    $ext = [IO.Path]::GetExtension($full).ToLower()
                    if ($full.StartsWith($appDir + [IO.Path]::DirectorySeparatorChar) -and $mime.ContainsKey($ext) -and (Test-Path -LiteralPath $full -PathType Leaf)) {
                        Send $ctx 200 ([IO.File]::ReadAllBytes($full)) $mime[$ext]
                    } else { SendText $ctx 404 'Not found' }
                    break
                }
                'api/ping' {
                    $id = Q $req 'id'; if ($id) { $clients[$id] = $true }
                    SendText $ctx 200 'ok'; break
                }
                'api/bye' {
                    $id = Q $req 'id'; if ($id) { $clients.Remove($id) }
                    $isBye = $true; $byeAt = Get-Date
                    SendText $ctx 200 'ok'; break
                }
                'api/state' {
                    $ex = if ($lastFile -and (Test-Path -LiteralPath $lastFile)) { 'true' } else { 'false' }
                    $rj = ($recent | ForEach-Object { '{"path":' + (JStr $_) + ',"exists":' + $(if (Test-Path -LiteralPath $_) { 'true' } else { 'false' }) + '}' }) -join ','
                    SendJson $ctx ('{"lastFile":' + (JStr $lastFile) + ',"exists":' + $ex + ',"recent":[' + $rj + ']}'); break
                }
                'api/shortcut' {
                    $ico = Join-Path $cfgDir 'icon.ico'
                    Copy-Item -LiteralPath (Join-Path $appDir 'icon.ico') -Destination $ico -Force
                    $ws = New-Object -ComObject WScript.Shell
                    $made = @()
                    $targets = @()
                    if ((Q $req 'desktop') -eq '1') { $targets += [Environment]::GetFolderPath('Desktop') }
                    if ((Q $req 'start') -eq '1')   { $targets += [Environment]::GetFolderPath('Programs') }
                    foreach ($d in $targets) {
                        $lnkPath = Join-Path $d ($KsfeName + '.lnk')
                        $lnk = $ws.CreateShortcut($lnkPath)
                        # target is cmd.exe (not the .cmd itself) so the shortcut can be pinned to the taskbar
                        $lnk.TargetPath = $env:ComSpec
                        $lnk.Arguments = '/c ""' + $self + '""'
                        $lnk.WorkingDirectory = Split-Path -Parent $self
                        $lnk.IconLocation = "$ico,0"
                        $lnk.WindowStyle = 7
                        $lnk.Description = 'Tabulkovy editor poli knihoven symbolu KiCad'
                        $lnk.Save()
                        $made += JStr $lnkPath
                    }
                    SendJson $ctx ('{"made":[' + ($made -join ',') + ']}'); break
                }
                'api/mtime' {
                    $f = LibPath (Q $req 'path')
                    SendText $ctx 200 $(if ($f) { Mtime $f } else { '' }); break
                }
                'api/layout' {
                    if ($req.HttpMethod -eq 'PUT') {
                        $ms = New-Object IO.MemoryStream
                        $req.InputStream.CopyTo($ms)
                        if ($ms.Length -gt 0 -and $ms.Length -lt 500000) { [IO.File]::WriteAllBytes($layoutFile, $ms.ToArray()) }
                        SendText $ctx 200 'ok'
                    } elseif (Test-Path -LiteralPath $layoutFile) {
                        Send $ctx 200 ([IO.File]::ReadAllBytes($layoutFile)) 'application/json; charset=utf-8'
                    } else { SendJson $ctx '{}' }
                    break
                }
                'api/files' {
                    $d = Q $req 'dir'
                    $files = @()
                    if ($d -and (Test-Path -LiteralPath $d -PathType Container)) {
                        $files = @(Get-ChildItem -LiteralPath $d -File | Where-Object { $_.Extension -eq '.kicad_sym' } |
                                   Sort-Object Name | ForEach-Object { JStr $_.FullName })
                    }
                    SendJson $ctx ('{"files":[' + ($files -join ',') + ']}'); break
                }
                { $_ -eq 'api/browse' -or $_ -eq 'api/saveas' } {
                    if (-not $haveForms) { throw 'Windows dialogy nejsou k dispozici' }
                    $owner = NewOwner
                    try {
                        if ($rel -eq 'api/browse') {
                            $dlg = New-Object System.Windows.Forms.OpenFileDialog
                            $dlg.Title = 'Otevrit knihovnu symbolu KiCad'
                            $dlg.InitialDirectory = StartDir (Q $req 'dir')
                        } else {
                            $dlg = New-Object System.Windows.Forms.SaveFileDialog
                            $dlg.Title = 'Ulozit knihovnu symbolu jako'
                            $dlg.OverwritePrompt = $true
                            $dlg.DefaultExt = 'kicad_sym'
                            $cur = Q $req 'path'
                            $d = $null
                            if ($cur) { $d = Split-Path -Parent $cur; $dlg.FileName = Split-Path -Leaf $cur }
                            $dlg.InitialDirectory = StartDir $d
                        }
                        $dlg.Filter = $filter
                        $sel = ''
                        if ($dlg.ShowDialog($owner) -eq [System.Windows.Forms.DialogResult]::OK) { $sel = $dlg.FileName }
                    } finally { $owner.Close(); $owner.Dispose() }
                    if ($sel -and -not (LibPath $sel)) { throw 'Soubor musi mit priponu .kicad_sym' }
                    SendJson $ctx ('{"path":' + (JStr $sel) + '}'); break
                }
                'api/file' {
                    $f = LibPath (Q $req 'path')
                    if (-not $f) { SendText $ctx 400 'Neplatna cesta k souboru .kicad_sym'; break }
                    if ($req.HttpMethod -eq 'GET') {
                        if (-not (Test-Path -LiteralPath $f)) { SendText $ctx 404 "Soubor nenalezen: $f"; break }
                        $bytes = [IO.File]::ReadAllBytes($f)
                        $ctx.Response.Headers['X-Mtime'] = (Mtime $f)
                        SetLastFile $f
                        Send $ctx 200 $bytes 'text/plain; charset=utf-8'; break
                    }
                    if ($req.HttpMethod -ne 'PUT') { SendText $ctx 405 'Method not allowed'; break }
                    $exists = Test-Path -LiteralPath $f
                    if (-not (Test-Path -LiteralPath (Split-Path -Parent $f) -PathType Container)) { SendText $ctx 400 'Slozka neexistuje'; break }
                    if ($exists -and $req.Headers['X-Force'] -ne '1' -and $req.Headers['X-Mtime'] -ne (Mtime $f)) {
                        SendText $ctx 409 'Soubor byl mezitim zmenen na disku'; break
                    }
                    $ms = New-Object IO.MemoryStream
                    $req.InputStream.CopyTo($ms)
                    $bytes = $ms.ToArray()
                    if ($bytes.Length -lt 20) { throw 'Prazdna data - neulozeno' }
                    if ($exists -and -not $backedUp.ContainsKey($f)) {
                        Copy-Item -LiteralPath $f -Destination ($f + '.bak') -Force
                    }
                    $backedUp[$f] = $true
                    [IO.File]::WriteAllBytes($f, $bytes)
                    SetLastFile $f
                    $ctx.Response.Headers['X-Mtime'] = (Mtime $f)
                    SendText $ctx 200 'ok'; break
                }
                default { SendText $ctx 404 'Not found' }
            }
        }
        catch {
            try { SendText $ctx 500 $_.Exception.Message } catch { }
        }
        finally {
            if (-not $isBye) { $lastSeen = Get-Date }
        }
    }
    $listener.Stop()
    try {
        $s = [IO.File]::ReadAllText($serverFile, [Text.Encoding]::UTF8) | ConvertFrom-Json
        if ($s.token -eq $token) { Remove-Item -LiteralPath $serverFile -Force }
    } catch { }
}
catch {
    Fail ("Chyba: " + $_.Exception.Message)
}
