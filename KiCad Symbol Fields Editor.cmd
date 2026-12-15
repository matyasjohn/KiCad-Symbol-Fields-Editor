@echo off
rem KiCad Symbol Fields Editor - jednosouborova aplikace. Spust dvojklikem.
rem Za timto radkem nasleduje serverova cast (PowerShell) a samotna aplikace (HTML).
set "KSFE_SELF=%~f0"
start "" /min powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command "$t=[IO.File]::ReadAllText($env:KSFE_SELF,[Text.Encoding]::UTF8); $a=$t.IndexOf('#'+'#PS-BEGIN'); $b=$t.IndexOf('#'+'#PS-END'); $t=$t.Substring($a,$b-$a); iex $t"
exit /b
##PS-BEGIN
# KiCad Symbol Fields Editor - server part (embedded in the .cmd, started by its first lines)
# - serves the editor on http://localhost/app/<random token>/ (only this computer, only with the token)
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
    $iconB64 = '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'
    $self = $env:KSFE_SELF
    $all  = [IO.File]::ReadAllText($self, [Text.Encoding]::UTF8)
    $mEnd = $all.IndexOf('#' + '#PS-END')
    if ($mEnd -lt 0) { throw "Poskozeny soubor aplikace: $self" }
    $htmlBytes = $utf8.GetBytes($all.Substring($all.IndexOf("`n", $mEnd) + 1))
    $all = $null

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
                { $_ -eq '' -or $_ -eq 'index.html' } {
                    Send $ctx 200 $htmlBytes 'text/html; charset=utf-8'; break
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
                    [IO.File]::WriteAllBytes($ico, [Convert]::FromBase64String($iconB64))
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
##PS-END
<!DOCTYPE html>
<html lang="cs">
<head>
<meta charset="utf-8">
<title>KiCad Symbol Fields Editor</title>
<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'%3E%3Crect width='32' height='32' rx='6' fill='%231f6f6a'/%3E%3Cpath d='M7 9h18M7 16h18M7 23h18M13 6v20' stroke='%23fff' stroke-width='2.2'/%3E%3C/svg%3E">
<style>
:root{
  --bg:#f4f3ef; --panel:#ffffff; --line:#d9d6cc; --line2:#ebe8e0; --ink:#22201b; --muted:#7a766b;
  --accent:#1f6f6a; --accent-soft:#d8ecea; --dirty:#fff1bf; --dirty-ink:#7a5a00; --sel:#cfe5ff; --sel-line:#3b82f6;
  --absent:#f7f6f2; --err:#b42318;
}
*{box-sizing:border-box}
html,body{margin:0;height:100%;font:13px/1.35 "Segoe UI",system-ui,sans-serif;font-feature-settings:"calt" 0,"liga" 0;font-variant-ligatures:none;color:var(--ink);background:var(--bg)}
body{display:flex;flex-direction:column;overflow:hidden}
header{display:flex;align-items:center;gap:6px;padding:7px 10px;background:var(--panel);border-bottom:1px solid var(--line);flex-wrap:wrap}
header .title{font-weight:600;margin-right:8px;white-space:nowrap}
header .file{color:var(--ink);margin-right:8px;max-width:calc(100vw - 40px);min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;direction:rtl;text-align:left;font-family:ui-monospace,Consolas,monospace;font-size:12px;background:#f7f6f2;border:1px solid var(--line2);border-radius:5px;padding:3px 8px}
header .file>bdi{direction:ltr;unicode-bidi:isolate}
button{font:inherit;padding:4px 10px;border:1px solid var(--line);background:#fff;border-radius:5px;cursor:pointer;color:var(--ink)}
button:hover:not(:disabled){border-color:#b9b4a6;background:#faf9f6}
button:disabled{opacity:.45;cursor:default}
button.primary{background:var(--accent);border-color:var(--accent);color:#fff}
button.primary:hover:not(:disabled){background:#185a56}
button.alert{background:#fff1bf;border-color:#d19a00;color:#7a5a00;font-weight:600}
thead th.dragging{opacity:.45}
#dropMark{position:absolute;width:3px;background:var(--sel-line);z-index:10;pointer-events:none;display:none}
#dragGhost{position:fixed;z-index:60;pointer-events:none;background:#f1efe9;border:1px solid var(--sel-line);border-radius:4px;padding:4px 8px;font-weight:600;box-shadow:0 4px 14px rgba(0,0,0,.15);display:none}
.sep{width:1px;height:22px;background:var(--line);margin:0 4px}
input[type=search]{font:inherit;padding:4px 8px;border:1px solid var(--line);border-radius:5px;width:200px}
label.chk{display:flex;align-items:center;gap:4px;color:var(--muted);white-space:nowrap}
.spacer{flex:1}
#status{color:var(--muted);white-space:nowrap}
#status.err{color:var(--err)}
#status.ok{color:var(--accent)}
main{flex:1;display:flex;min-height:0}
#tableWrap{flex:1;overflow:auto;position:relative;background:var(--panel);outline:none}
#empty{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;flex-direction:column;gap:10px;color:var(--muted)}
#empty .big{font-size:16px;color:var(--ink)}
table{border-collapse:separate;border-spacing:0;table-layout:fixed;user-select:none}
th,td{border-right:1px solid var(--line2);border-bottom:1px solid var(--line2);padding:0 6px;height:24px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:0}
thead th{position:sticky;top:0;z-index:3;background:#f1efe9;font-weight:600;text-align:left;border-bottom:1px solid var(--line);cursor:pointer;height:28px}
thead th .key{font-weight:400;color:var(--muted);font-size:11px;margin-left:4px}
thead th .sort{color:var(--accent);margin-left:3px}
thead th .rs{position:absolute;right:-3px;top:0;bottom:0;width:7px;cursor:col-resize;z-index:4}
thead th{position:sticky}
th.rownum,td.rownum{position:sticky;left:0;z-index:2;background:#f7f6f2;color:var(--muted);text-align:right;font-size:11px}
thead th.rownum{z-index:5}
td.namecol,th.namecol{position:sticky;left:44px;z-index:2;background:#fff;border-right:1px solid var(--line)}
thead th.namecol{z-index:5;background:#f1efe9}
td.namecol{font-weight:600}
td.absent{background:var(--absent)}
td.dirty{background:var(--dirty)!important}
td.sel{background:var(--sel)!important}
td.sel.dirty{background:#e3e7c9!important}
td.active{box-shadow:inset 0 0 0 2px var(--sel-line)}
tr.activeRow td.rownum{color:var(--ink);font-weight:600}
tr.rowdirty td.rownum::before{content:"● ";color:#d19a00}
td .badge{font-weight:400;font-size:10px;color:var(--accent);background:var(--accent-soft);border-radius:3px;padding:0 4px;margin-left:5px}
td.editing{padding:0;overflow:visible}
td.editing input{width:100%;height:100%;border:0;outline:2px solid var(--sel-line);padding:0 5px;font:inherit;background:#fff}
#splitter{width:5px;cursor:col-resize;background:var(--line)}
#side{width:440px;min-width:260px;display:flex;flex-direction:column;background:var(--panel)}
#sideHead{padding:8px 10px;border-bottom:1px solid var(--line);display:flex;flex-direction:column;gap:5px}
#sideHead .nm{font-weight:600;font-size:14px;word-break:break-all}
#sideHead .row{display:flex;gap:6px;align-items:center;flex-wrap:wrap;color:var(--muted)}
#sideHead select{font:inherit;padding:2px 4px;border:1px solid var(--line);border-radius:4px}
#svgWrap{flex:1;min-height:0;position:relative;background:#fbfaf6}
#svgWrap svg{width:100%;height:100%;display:block;cursor:grab}
#svgWrap svg.pan{cursor:grabbing}
#svgWrap .hint{position:absolute;right:8px;bottom:6px;font-size:11px;color:var(--muted);pointer-events:none}
#info{border-top:1px solid var(--line);padding:8px 10px;max-height:34%;overflow:auto;font-size:12px}
#info dl{display:grid;grid-template-columns:auto 1fr;gap:2px 10px;margin:0}
#info dt{color:var(--muted)}
#info dd{margin:0;word-break:break-word}
#menu{position:fixed;z-index:50;background:#fff;border:1px solid var(--line);border-radius:6px;box-shadow:0 6px 24px rgba(0,0,0,.12);padding:4px;display:none;min-width:190px}
#menu div{padding:5px 10px;border-radius:4px;cursor:pointer}
#menu div:hover{background:var(--accent-soft)}
#menu div.dis{color:#bbb;pointer-events:none}
#menu hr{border:0;border-top:1px solid var(--line2);margin:4px 0}
#colsPanel{position:fixed;z-index:40;background:#fff;border:1px solid var(--line);border-radius:6px;box-shadow:0 6px 24px rgba(0,0,0,.12);padding:8px 10px;display:none;max-height:70vh;overflow:auto}
#colsPanel label{display:flex;gap:6px;padding:2px 0;align-items:center}
#drop{position:fixed;inset:0;background:rgba(31,111,106,.12);border:3px dashed var(--accent);display:none;align-items:center;justify-content:center;font-size:20px;color:var(--accent);z-index:100;pointer-events:none}
dialog{border:1px solid var(--line);border-radius:8px;padding:14px 16px;width:460px;box-shadow:0 10px 40px rgba(0,0,0,.2)}
dialog::backdrop{background:rgba(0,0,0,.25)}
kbd{font:11px ui-monospace,monospace;background:#f1efe9;border:1px solid var(--line);border-radius:3px;padding:0 4px}
</style>
</head>
<body>
<header>
  <span class="title">KiCad Symbol Fields</span>
  <span class="file" id="fileName">žádná knihovna</span>
  <button id="btnOpen">Otevřít…</button>
  <button id="btnSave" class="primary" disabled title="Ctrl+S">Uložit</button>
  <button id="btnSaveAs" disabled>Uložit jako…</button>
  <button id="btnReload" disabled title="Znovu načíst knihovnu z disku (F5) – např. po úpravě v KiCadu">↻ Znovu načíst</button>
  <span class="sep"></span>
  <button id="btnUndo" disabled title="Ctrl+Z">↶</button>
  <button id="btnRedo" disabled title="Ctrl+Y">↷</button>
  <span class="sep"></span>
  <button id="btnDerive" disabled title="Vytvořit odvozené symboly (stejná grafika, vlastní pole) z vybraného symbolu">+ Odvozený</button>
  <button id="btnDelSym" disabled title="Smazat vybrané symboly z knihovny">Smazat symbol</button>
  <span class="sep"></span>
  <button id="btnAddField" disabled>+ Pole</button>
  <button id="btnCols" disabled>Sloupce ▾</button>
  <label class="chk" title="Při přejmenování symbolu změnit i Value, pokud bylo shodné se starým názvem"><input type="checkbox" id="syncValue" checked> Value = název</label>
  <span class="sep"></span>
  <input type="search" id="search" placeholder="Hledat… (Ctrl+F)" disabled>
  <span class="spacer"></span>
  <span id="status"></span>
  <button id="btnShortcut" style="display:none" title="Vytvořit zástupce aplikace s ikonou na ploše nebo v nabídce Start">Zástupce…</button>
</header>
<main>
  <div id="tableWrap" tabindex="0">
    <div id="empty">
      <div class="big">Otevři knihovnu symbolů <b>.kicad_sym</b></div>
      <div>tlačítkem „Otevřít…“ (Ctrl+O)</div>
      <div style="margin-top:14px;font-size:12px;line-height:1.8;text-align:center">
        <kbd>Enter</kbd>/<kbd>F2</kbd>/dvojklik úprava · <kbd>Ctrl+C</kbd>/<kbd>Ctrl+V</kbd> kopírování bloků (i z Excelu)<br>
        <kbd>Ctrl+D</kbd> vyplnit dolů · <kbd>Del</kbd> smazat hodnotu · <kbd>Ctrl+Z</kbd> zpět · pravé tlačítko na záhlaví = správa pole
      </div>
    </div>
    <table id="grid"></table>
    <div id="dropMark"></div>
  </div>
  <div id="splitter"></div>
  <aside id="side">
    <div id="sideHead">
      <div class="nm" id="pvName">—</div>
      <div class="row" id="pvCtl"></div>
    </div>
    <div id="svgWrap"><svg id="svg" xmlns="http://www.w3.org/2000/svg"></svg><div class="hint">kolečko = zoom · táhnout = posun · dvojklik = celý</div></div>
    <div id="info"></div>
  </aside>
</main>
<div id="menu"></div>
<div id="dragGhost"></div>
<div id="colsPanel"></div>
<div id="drop">Pusť soubor .kicad_sym</div>
<dialog id="dlgSc">
  <div style="font-weight:600;font-size:14px;margin-bottom:6px">Vytvořit zástupce</div>
  <div style="color:var(--muted);margin-bottom:10px">Zástupce s ikonou spustí tuto aplikaci odtud, kde teď leží. Když ji později přesuneš, vytvoř zástupce znovu. Zástupce lze připnout i na hlavní panel.</div>
  <label class="chk" style="color:var(--ink);margin:4px 0"><input type="checkbox" id="scDesk" checked> Na plochu</label>
  <label class="chk" style="color:var(--ink);margin:4px 0 12px"><input type="checkbox" id="scStart"> Do nabídky Start</label>
  <div style="display:flex;gap:6px;justify-content:flex-end"><button id="scCancel">Zrušit</button><button id="scOk" class="primary">Vytvořit</button></div>
</dialog>
<dialog id="dlg">
  <div id="dlgTitle" style="font-weight:600;font-size:14px;margin-bottom:6px"></div>
  <div style="color:var(--muted);margin-bottom:8px">Názvy nových symbolů, každý na samostatný řádek. Převezmou grafiku a všechna pole rodiče; hodnoty pak upravíš v tabulce (i vložením sloupce z Excelu).</div>
  <textarea id="dlgNames" rows="10" style="width:100%;font:13px ui-monospace,Consolas,monospace;padding:6px;border:1px solid var(--line);border-radius:5px"></textarea>
  <label class="chk" style="margin:8px 0"><input type="checkbox" id="dlgSync"> Value = název symbolu</label>
  <div id="dlgErr" style="color:var(--err);min-height:18px"></div>
  <div style="display:flex;gap:6px;justify-content:flex-end"><button id="dlgCancel">Zrušit</button><button id="dlgOk" class="primary">Vytvořit</button></div>
</dialog>
<input type="file" id="fileInput" accept=".kicad_sym" style="display:none">

<script>
"use strict";
/* ============================================================
   S-expression parser (keeps source offsets for surgical edits)
   ============================================================ */
function parseSexpr(text){
  let i=0; const n=text.length;
  const isWs=c=>c===32||c===9||c===10||c===13;
  function skip(){ while(i<n && isWs(text.charCodeAt(i))) i++; }
  function list(){
    const node={t:'l',s:i,c:[]}; i++;
    for(;;){
      skip();
      if(i>=n) throw new Error('Neočekávaný konec souboru');
      const ch=text[i];
      if(ch===')'){ i++; node.e=i; return node; }
      if(ch==='('){ node.c.push(list()); continue; }
      if(ch==='"'){
        const s=i; i++; let parts=[]; let st=i;
        while(i<n && text[i]!=='"'){
          if(text[i]==='\\'){
            parts.push(text.slice(st,i)); const e=text[i+1];
            parts.push(e==='n'?'\n':e==='t'?'\t':e==='r'?'\r':e); i+=2; st=i;
          } else i++;
        }
        parts.push(text.slice(st,i)); i++;
        node.c.push({t:'s',v:parts.join(''),s,e:i}); continue;
      }
      const s=i;
      while(i<n){ const c=text.charCodeAt(i); if(isWs(c)||c===40||c===41) break; i++; }
      node.c.push({t:'a',v:text.slice(s,i),s,e:i});
    }
  }
  skip();
  if(text[i]!=='(') throw new Error('Soubor nezačíná „(“');
  return list();
}
const head=n=>n&&n.t==='l'&&n.c[0]?n.c[0].v:null;
const kids=(n,h)=>n.c.filter(x=>x.t==='l'&&head(x)===h);
const kid=(n,h)=>n.c.find(x=>x.t==='l'&&head(x)===h);
const num=(n,k)=>parseFloat(n.c[k].v);
const quote=s=>'"'+String(s).replace(/\\/g,'\\\\').replace(/"/g,'\\"').replace(/\n/g,'\\n')+'"';
function hasFlag(n,flag){ // (hide yes) | (hide) | bare atom hide
  if(!n) return false;
  for(const x of n.c){
    if(x.t==='a' && x.v===flag) return true;
    if(x.t==='l' && head(x)===flag) return !x.c[1] || x.c[1].v!=='no';
  }
  return false;
}

/* ============================================================
   Library model
   ============================================================ */
const MANDATORY=['Reference','Value','Footprint','Datasheet','Description'];
const LABELS={ki_keywords:'Klíčová slova',ki_fp_filters:'Filtry pouzder'};
const BASECOLS=['Reference','Value','Footprint','Datasheet','Description','ki_keywords','ki_fp_filters'];

let lib=null;           // {text, root, syms[], version}
let columns=[];         // ['__name', field keys...]
let hiddenCols=new Set();
let layout={order:[],widths:{},hidden:[],side:0};
let colWidths=layout.widths;
let fileHandle=null, fileName='';
let undoStack=[], redoStack=[];
let view=[];            // indexes into lib.syms (after filter/sort)
let sortState={col:null,dir:1};
let filterText='';
let act={r:0,c:1}, anchor={r:0,c:1};
let editing=null;
let pvUnit=1, pvStyle=1, pvSymName=null;

function buildLib(text){
  const root=parseSexpr(text);
  if(head(root)!=='kicad_symbol_lib') throw new Error('Toto není knihovna symbolů KiCad (kicad_symbol_lib)');
  const syms=[];
  for(const node of kids(root,'symbol')){
    const name=node.c[1].v;
    const propNodes=kids(node,'property');
    const entries=propNodes.map((p,ni)=>({key:p.c[1].v,value:p.c[2]&&p.c[2].t!=='l'?p.c[2].v:'',deleted:false,ni}));
    const ext=kid(node,'extends');
    const subs=kids(node,'symbol').map(sn=>{
      const nm=sn.c[1].v; const m=/_(\d+)_(\d+)$/.exec(nm);
      return {node:sn,name:nm,unit:m?+m[1]:0,style:m?+m[2]:1};
    });
    syms.push({node,origName:name,name,propNodes,entries,ext:ext?ext.c[1].v:null,extNode:ext?ext.c[1]:null,subs,
      power:!!kid(node,'power'),pinNames:kid(node,'pin_names'),pinNumbers:kid(node,'pin_numbers')});
  }
  const ver=kid(root,'version');
  return {text,root,syms,version:ver?ver.c[1].v:'?'};
}
function liveEntry(s,k){ return s.entries.find(e=>!e.deleted&&e.key===k); }
function getVal(s,col){ if(col==='__name') return s.name; const e=liveEntry(s,col); return e?e.value:null; }
function origOf(s,e){ const p=s.propNodes[e.ni]; return {key:p.c[1].v,value:p.c[2]&&p.c[2].t!=='l'?p.c[2].v:''}; }
function cellDirty(s,col){
  if(col==='__name') return s.name!==s.origName;
  const e=liveEntry(s,col);
  if(e){ if(e.ni<0) return true; const o=origOf(s,e); return o.value!==e.value||o.key!==e.key; }
  return s.entries.some(x=>x.deleted&&x.ni>=0&&x.key===col);
}
function symDirty(s){
  if(s.isNew) return !s.deleted;
  if(s.deleted) return true;
  if(s.name!==s.origName) return true;
  return s.entries.some(e=>e.ni<0?!e.deleted:(e.deleted||(()=>{const o=origOf(s,e);return o.key!==e.key||o.value!==e.value})()));
}
function isDirty(){ return lib && lib.syms.some(symDirty); }
const liveSyms=()=>lib.syms.filter(s=>!s.deleted);
function parentOf(s){ return s.parentRef || (s.ext?lib.syms.find(p=>!p.isNew&&p.origName===s.ext):null); }

function collectColumns(keepOrder){
  const counts=new Map();
  for(const s of liveSyms()) for(const e of s.entries) if(!e.deleted) counts.set(e.key,(counts.get(e.key)||0)+1);
  const cols=['__name'];
  if(keepOrder) for(const c of keepOrder) if(c!=='__name' && !cols.includes(c) && (counts.has(c)||MANDATORY.includes(c)||keepOrder._extra?.has(c))) cols.push(c);
  for(const b of BASECOLS) if(!cols.includes(b) && (counts.has(b)||MANDATORY.includes(b))) cols.push(b);
  const rest=[...counts.keys()].filter(k=>!cols.includes(k)).sort((a,b)=>counts.get(b)-counts.get(a)||a.localeCompare(b));
  return cols.concat(rest);
}

/* ---------- undo ---------- */
function snap(){
  return {cols:columns.slice(),list:lib.syms.slice(),st:lib.syms.map(s=>({name:s.name,deleted:!!s.deleted,entries:s.entries.map(e=>({...e}))}))};
}
function restore(st){
  columns=st.cols.slice(); lib.syms=st.list.slice();
  st.st.forEach((x,i)=>{ const s=lib.syms[i]; s.name=x.name; s.deleted=x.deleted; s.entries=x.entries.map(e=>({...e})); });
}
function change(fn){
  const before=snap();
  const ok=fn();
  if(ok===false) return false;
  undoStack.push(before); if(undoStack.length>300) undoStack.shift();
  redoStack=[]; afterChange(); return true;
}
function undo(){ if(!undoStack.length) return; redoStack.push(snap()); restore(undoStack.pop()); afterChange(true); }
function redo(){ if(!redoStack.length) return; undoStack.push(snap()); restore(redoStack.pop()); afterChange(true); }
function afterChange(structural){ if(structural) renderTable(); else refreshCells(); updateButtons(); renderPreview(); }

/* ---------- value setting ---------- */
const NAME_BAD=/[:\t\n\r]/;
function checkName(val,self){
  if(!val){ status('Název symbolu nesmí být prázdný','err'); return false; }
  if(NAME_BAD.test(val)){ status('Název nesmí obsahovat „:“','err'); return false; }
  if(lib.syms.some(o=>o!==self&&!o.deleted&&o.name===val)){ status('Symbol „'+val+'“ už v knihovně existuje','err'); return false; }
  return true;
}
function setCell(s,col,val){
  if(col==='__name'){
    val=val.trim();
    if(val===s.name) return true;
    if(!checkName(val,s)) return false;
    const old=s.name; s.name=val;
    if(document.getElementById('syncValue').checked){ const v=liveEntry(s,'Value'); if(v&&v.value===old) v.value=val; }
    return true;
  }
  const e=liveEntry(s,col);
  if(e){
    // empty value: KiCad's mandatory fields stay (empty), any other field is removed from the symbol
    if(val==='' && !MANDATORY.includes(col)){ if(e.ni<0) s.entries.splice(s.entries.indexOf(e),1); else e.deleted=true; return true; }
    e.value=val; return true;
  }
  if(val==='') return true;
  const dead=s.entries.find(x=>x.deleted&&x.key===col);
  if(dead){ dead.deleted=false; dead.value=val; return true; }
  s.entries.push({key:col,value:val,deleted:false,ni:-1});
  return true;
}

/* ---------- derived symbols & deleting symbols ---------- */
let newId=0;
function makeDerived(root,name,valueSync){
  const entries=root.entries.filter(e=>!e.deleted).map(e=>({key:e.key,value:e.value,deleted:false,ni:-1,
    src:e.ni>=0?root.propNodes[e.ni]:(e.src||null)}));
  if(valueSync){ const v=entries.find(e=>e.key==='Value'); if(v) v.value=name; }
  return {isNew:true,origName:'\u0000new'+(++newId),name,ext:root.origName,parentRef:root,node:null,propNodes:[],entries,subs:[],
    power:false,pinNames:null,pinNumbers:null};
}
function rootOf(s){ let g=s,guard=0; while(guard++<10){ const p=parentOf(g); if(!p) break; g=p; } return g; }
function selectedSyms(){ const q=selRect(), out=[]; for(let r=q.r0;r<=q.r1;r++){ const s=lib.syms[view[r]]; if(s&&!out.includes(s)) out.push(s); } return out; }
function deleteSymbols(){
  if(!lib||!view.length) return;
  const list=selectedSyms();
  const blocked=list.filter(s=>lib.syms.some(c=>!c.deleted&&!list.includes(c)&&parentOf(c)===s));
  if(blocked.length){ status('„'+blocked[0].name+'“ má odvozené symboly – smaž nejdřív je (nebo je označ spolu s ním)','err'); return; }
  if(!confirm(list.length===1?'Smazat symbol „'+list[0].name+'“ z knihovny?':'Smazat '+list.length+' symbolů z knihovny?\n\n'+list.map(s=>s.name).slice(0,20).join('\n')+(list.length>20?'\n…':''))) return;
  change(()=>{ for(const s of list) s.deleted=true; });
  renderTable(); moveTo(Math.min(act.r,view.length-1),act.c);
  status('Smazáno: '+list.length+' (Ctrl+Z vrátí)','ok');
}

/* ============================================================
   Saving: compute text edits against the original file
   ============================================================ */
function buildOutput(){
  const T=lib.text, edits=[]; const EOL=T.includes('\r\n')?'\r\n':'\n';
  const rep=(tok,str)=>edits.push({s:tok.s,e:tok.e,t:str});
  const lineStart=n=>{ const k=T.lastIndexOf('\n',n.s-1);
    return (k>=0 && /^[ \t]*$/.test(T.slice(k+1,n.s)))?((k>0&&T[k-1]==='\r')?k-1:k):n.s; };
  const indentOf=n=>{ const ls=T.lastIndexOf('\n',n.s-1)+1; return T.slice(ls,n.s).match(/^[ \t]*/)[0]; };
  const cloneProp=(src,key,value)=>{
    const body=T.slice(src.s,src.e);
    return body.slice(0,src.c[1].s-src.s)+quote(key)+' '+quote(value)+body.slice((src.c[2]&&src.c[2].t!=='l'?src.c[2]:src.c[1]).e-src.s);
  };
  const genericProp=(key,value,ind)=>{ const nl=EOL+ind;
    return '(property '+quote(key)+' '+quote(value)+nl+'\t(at 0 0 0)'+nl+'\t(hide yes)'+nl+'\t(effects'+nl+'\t\t(font'+nl+'\t\t\t(size 1.27 1.27)'+nl+'\t\t)'+nl+'\t)'+nl+')'; };
  const isHidden=p=>hasFlag(p,'hide')||hasFlag(kid(p,'effects'),'hide');
  // new derived symbols: inserted right after their parent (and its existing derived symbols), KiCad needs parent first
  const newAt=new Map();
  for(const s of lib.syms){
    if(!s.isNew||s.deleted) continue;
    const root=s.parentRef;
    let pos=root.node.e;
    for(const o of lib.syms) if(!o.isNew && o.ext===root.origName && o.node.e>pos) pos=o.node.e;
    const si=indentOf(root.node), pi=si+'\t';
    let t=EOL+si+'(symbol '+quote(s.name)+EOL+pi+'(extends '+quote(root.name)+')';
    for(const f of ['exclude_from_sim','in_bom','on_board','in_pos_files']){ const n=kid(root.node,f); if(n) t+=EOL+pi+T.slice(n.s,n.e); }
    const hiddenSrc=s.entries.map(e=>e.src).find(p=>p&&isHidden(p));
    for(const e of s.entries){
      if(e.deleted||(e.value===''&&!MANDATORY.includes(e.key))) continue;
      const src=e.src||hiddenSrc;
      t+=EOL+pi+(src?cloneProp(src,e.key,e.value):genericProp(e.key,e.value,pi));
    }
    const ef=kid(root.node,'embedded_fonts'); if(ef) t+=EOL+pi+T.slice(ef.s,ef.e);
    t+=EOL+si+')';
    newAt.set(pos,(newAt.get(pos)||'')+t);
  }
  for(const [pos,t] of newAt) edits.push({s:pos,e:pos,t});
  for(const s of lib.syms){
    if(s.isNew) continue;
    if(s.deleted){ edits.push({s:lineStart(s.node),e:s.node.e,t:''}); continue; }
    if(s.name!==s.origName){
      rep(s.node.c[1],quote(s.name));
      for(const sub of s.subs) if(sub.name.startsWith(s.origName+'_')) rep(sub.node.c[1],quote(s.name+sub.name.slice(s.origName.length)));
    }
    if(s.ext){
      const parent=lib.syms.find(p=>p.origName===s.ext);
      if(parent && parent.name!==parent.origName) rep(s.extNode,quote(parent.name));
    }
    const inserts=[];
    for(const e of s.entries){
      if(e.ni>=0){
        const pn=s.propNodes[e.ni];
        if(e.deleted){ edits.push({s:lineStart(pn),e:pn.e,t:''}); continue; }
        const o=origOf(s,e);
        if(o.key!==e.key) rep(pn.c[1],quote(e.key));
        if(o.value!==e.value){
          if(pn.c[2]&&pn.c[2].t!=='l') rep(pn.c[2],quote(e.value));
          else edits.push({s:pn.c[1].e,e:pn.c[1].e,t:' '+quote(e.value)});
        }
      } else if(!e.deleted && e.value!=='') inserts.push(e);
    }
    if(inserts.length){
      const last=s.propNodes[s.propNodes.length-1]; const ind=indentOf(last);
      const src=s.propNodes.find(isHidden);
      let txt='';
      for(const e of inserts) txt+=EOL+ind+(src&&src.c[2]&&src.c[2].t!=='l'?cloneProp(src,e.key,e.value):genericProp(e.key,e.value,ind));
      edits.push({s:last.e,e:last.e,t:txt});
    }
  }
  edits.sort((a,b)=>b.s-a.s||b.e-a.e);
  let out=T;
  for(let i=0;i<edits.length;i++){
    const d=edits[i];
    if(i>0 && d.e>edits[i-1].s) throw new Error('Interní chyba: překrývající se úpravy');
    out=out.slice(0,d.s)+d.t+out.slice(d.e);
  }
  return {text:out,count:edits.length};
}

async function save(as){ try{ await save0(as); } finally{ saving=false; } }
async function save0(as){
  if(!lib) return;
  commitEdit();
  let out;
  try{ out=buildOutput(); parseSexpr(out.text); }catch(err){ status('Uložení selhalo: '+err.message,'err'); return; }
  try{
    if(serverMode){
      saving=true;
      let path=serverPath, force=false;
      if(as){
        const r=await api('api/saveas?path='+encodeURIComponent(serverPath));
        path=(await r.json()).path; if(!path) return; force=true;
      }
      let r=await fetch('api/file?path='+encodeURIComponent(path),{method:'PUT',headers:force?{'X-Force':'1'}:{'X-Mtime':serverMtime},body:out.text});
      if(r.status===409){
        if(!confirm('Soubor\n'+path+'\nbyl mezitím změněn na disku (např. KiCadem).\n\nPřepsat ho přesto tvými změnami?')) { status('Neuloženo – soubor byl změněn na disku','err'); return; }
        r=await fetch('api/file?path='+encodeURIComponent(path),{method:'PUT',headers:{'X-Force':'1'},body:out.text});
      }
      if(!r.ok) throw new Error(await r.text());
      serverMtime=r.headers.get('X-Mtime')||''; serverPath=path; fileName=baseName(path);
      finishSave(out.text); showFileName(); refreshLibList(); markChanged(false); return;
    }
    let h=fileHandle;
    if(as || !h){
      if(window.showSaveFilePicker){
        h=await window.showSaveFilePicker({suggestedName:fileName||'library.kicad_sym'});
      } else { download(out.text,fileName||'library.kicad_sym'); finishSave(out.text); return; }
    }
    if(h.requestPermission && (await h.queryPermission({mode:'readwrite'}))!=='granted'){
      if((await h.requestPermission({mode:'readwrite'}))!=='granted'){ status('Bez oprávnění k zápisu','err'); return; }
    }
    const w=await h.createWritable(); await w.write(out.text); await w.close();
    fileHandle=h; fileName=h.name; serverMode=false; refreshLibList();
    finishSave(out.text);
  }catch(err){ if(err.name!=='AbortError') status('Uložení selhalo: '+(err.message==='Failed to fetch'?'spouštěč neběží – spusť znovu „KiCad Symbol Fields Editor.cmd“':err.message),'err'); }
}
function download(text,name){
  const a=document.createElement('a');
  a.href=URL.createObjectURL(new Blob([text],{type:'text/plain'})); a.download=name; a.click();
  setTimeout(()=>URL.revokeObjectURL(a.href),2000);
}
function finishSave(text){
  const activeName=view[act.r]!=null?lib.syms[view[act.r]].name:null;
  const keep=columns.slice(); keep._extra=new Set();
  lib=buildLib(text);
  columns=collectColumns(keep);
  undoStack=[]; redoStack=[];
  renderTable();
  if(activeName){ const r=view.findIndex(i=>lib.syms[i].name===activeName); if(r>=0){act.r=anchor.r=r;} }
  paintSel(); updateButtons(); renderPreview();
  showFileName();
  status('Uloženo '+new Date().toLocaleTimeString('cs-CZ'),'ok');
}

/* ============================================================
   Loading
   ============================================================ */
function layoutOrder(){ const o=layout.order.slice(); o._extra=new Set(); return o; }
function loadText(text,name,handle,keep){
  let newLib; try{ newLib=buildLib(text); }catch(err){ status('Nelze načíst: '+err.message,'err'); return false; }
  const prev=keep&&lib?{name:view[act.r]!=null?lib.syms[view[act.r]].name:null,col:visCols[act.c],
    aname:view[anchor.r]!=null?lib.syms[view[anchor.r]].name:null,acol:visCols[anchor.c],st:wrap.scrollTop,sl:wrap.scrollLeft}:null;
  lib=newLib;
  fileHandle=handle||null; fileName=name; changedOnDisk=false;
  columns=collectColumns(layoutOrder()); hiddenCols=new Set(layout.hidden); undoStack=[]; redoStack=[];
  if(!prev){ sortState={col:null,dir:1}; filterText=''; document.getElementById('search').value=''; }
  document.getElementById('search').disabled=false;
  act={r:0,c:1}; anchor={r:0,c:1};
  document.getElementById('empty').style.display='none';
  showFileName();
  renderTable();
  if(prev){
    const find=(n,c)=>({r:Math.max(0,view.findIndex(i=>lib.syms[i].name===n)),c:Math.max(0,visCols.indexOf(c))});
    if(prev.name){ act=find(prev.name,prev.col); anchor=prev.aname?find(prev.aname,prev.acol):{...act}; }
    paintSel(); wrap.scrollTop=prev.st; wrap.scrollLeft=prev.sl;
  }
  updateButtons(); renderPreview();
  wrap.focus({preventScroll:true});
  status(prev?'Znovu načteno z disku '+new Date().toLocaleTimeString('cs-CZ')+' · '+liveSyms().length+' symbolů':lib.syms.length+' symbolů · formát '+lib.version,prev?'ok':'');
  refreshLibList();
  return true;
}
function showFileName(){
  const el=document.getElementById('fileName');
  if(serverMode){ el.innerHTML='<bdi>'+esc(serverPath)+'</bdi>'; el.title=serverPath; }
  else { el.textContent=fileName+(fileHandle?'':' (jen čtení – ulož přes „Uložit jako“)');
    el.title='Prohlížeč nezná celou cestu k souboru – pro zobrazení cesty spouštěj aplikaci přes „KiCad Symbol Fields Editor.cmd“'; }
}
async function openFile(){
  if(isDirty() && !confirm('Neuložené změny budou ztraceny. Pokračovat?')) return;
  if(serverAvailable){
    try{
      const r=await api('api/browse?dir='+encodeURIComponent(serverPath?dirName(serverPath):''));
      const path=(await r.json()).path; if(path) await serverLoad(path);
      return;
    }catch(err){ status('Systémový dialog nešel otevřít ('+err.message+') – používám dialog prohlížeče','err'); }
  }
  if(window.showOpenFilePicker){
    try{
      const [h]=await window.showOpenFilePicker();
      const f=await h.getFile(); serverMode=false; loadText(await f.text(),f.name,h);
    }catch(err){ if(err.name!=='AbortError') status(err.message,'err'); }
  } else document.getElementById('fileInput').click();
}
document.getElementById('fileInput').onchange=async e=>{ const f=e.target.files[0]; serverMode=false; if(f) loadText(await f.text(),f.name,null); e.target.value=''; };

/* drag & drop */
let dragDepth=0; const dropEl=document.getElementById('drop');
addEventListener('dragenter',e=>{ e.preventDefault(); dragDepth++; dropEl.style.display='flex'; });
addEventListener('dragleave',e=>{ if(--dragDepth<=0){ dragDepth=0; dropEl.style.display='none'; } });
addEventListener('dragover',e=>e.preventDefault());
addEventListener('drop',async e=>{
  e.preventDefault(); dragDepth=0; dropEl.style.display='none';
  if(isDirty() && !confirm('Neuložené změny budou ztraceny. Pokračovat?')) return;
  const it=e.dataTransfer.items&&e.dataTransfer.items[0];
  let handle=null;
  if(it && it.getAsFileSystemHandle){ try{ handle=await it.getAsFileSystemHandle(); }catch(_){} }
  const f=handle&&handle.kind==='file'?await handle.getFile():e.dataTransfer.files[0];
  if(!f) return;
  serverMode=false;
  loadText(await f.text(),f.name,handle&&handle.kind==='file'?handle:null);
});
addEventListener('beforeunload',e=>{ if(isDirty()){ e.preventDefault(); e.returnValue=''; } });

/* ============================================================
   Table
   ============================================================ */
const grid=document.getElementById('grid'), wrap=document.getElementById('tableWrap');
let cellEls=[]; // [r][c] -> td  (c index into visCols)
let visCols=[];
function computeView(){
  const f=filterText.toLowerCase();
  view=lib.syms.map((_,i)=>i).filter(i=>{
    const s=lib.syms[i]; if(s.deleted) return false;
    if(!f) return true;
    if(s.name.toLowerCase().includes(f)) return true;
    return s.entries.some(e=>!e.deleted && e.value.toLowerCase().includes(f));
  });
  if(sortState.col){
    const c=sortState.col, d=sortState.dir;
    view.sort((a,b)=>{ const va=getVal(lib.syms[a],c)??'', vb=getVal(lib.syms[b],c)??'';
      return d*va.localeCompare(vb,'cs',{numeric:true,sensitivity:'base'}); });
  }
}
function colLabel(c){ return c==='__name'?'Název symbolu':(LABELS[c]||c); }
function renderTable(){
  if(!lib){ grid.innerHTML=''; return; }
  computeView();
  visCols=columns.filter(c=>!hiddenCols.has(c));
  const parts=['<colgroup><col style="width:44px">'];
  for(const c of visCols) parts.push(`<col style="width:${colWidths[c]||(c==='__name'?230:c==='Datasheet'||c==='Description'||c==='ki_fp_filters'?220:c==='Footprint'?240:130)}px">`);
  parts.push('</colgroup><thead><tr><th class="rownum">#</th>');
  visCols.forEach((c,ci)=>{
    const sort=sortState.col===c?`<span class="sort">${sortState.dir>0?'▲':'▼'}</span>`:'';
    const key=LABELS[c]?`<span class="key">${esc(c)}</span>`:'';
    parts.push(`<th data-ci="${ci}" class="${c==='__name'?'namecol':''}" title="${esc(c==='__name'?'Název symbolu v knihovně':c)}">${esc(colLabel(c))}${key}${sort}<span class="rs" data-ci="${ci}"></span></th>`);
  });
  parts.push('</tr></thead><tbody></tbody>');
  grid.innerHTML=parts.join('');
  const tb=grid.tBodies[0]; const frag=document.createDocumentFragment();
  cellEls=[];
  view.forEach((si,r)=>{
    const s=lib.syms[si]; const tr=document.createElement('tr');
    const tdn=document.createElement('td'); tdn.className='rownum'; tdn.textContent=s.isNew?'+':si+1; if(s.isNew) tdn.title='nový, zatím neuložený'; tr.appendChild(tdn);
    const row=[];
    visCols.forEach((c,ci)=>{ const td=document.createElement('td'); td.dataset.r=r; td.dataset.c=ci; fillCell(td,s,c); tr.appendChild(td); row.push(td); });
    if(symDirty(s)) tr.classList.add('rowdirty');
    cellEls.push(row); frag.appendChild(tr);
  });
  tb.appendChild(frag);
  grid.style.width=[...grid.querySelectorAll('col')].reduce((a,c)=>a+parseInt(c.style.width),0)+'px';
  clampSel(); paintSel(); saveLayout();
}
function esc(s){ return String(s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c])); }
function fillCell(td,s,c){
  const v=getVal(s,c);
  td.className=(c==='__name'?'namecol ':'')+(v===null?'absent ':'')+(cellDirty(s,c)?'dirty':'');
  if(c==='__name'){
    td.textContent=v;
    if(s.ext){ const b=document.createElement('span'); b.className='badge'; b.textContent='← '+(parentOf(s)?.name||s.ext); td.appendChild(b); }
    if(s.power){ const b=document.createElement('span'); b.className='badge'; b.textContent='power'; td.appendChild(b); }
    td.title=v;
  } else { td.textContent=v??''; td.title=v??'(pole neexistuje)'; }
}
function refreshCells(){
  // cheap refresh of all cells without rebuilding structure
  view.forEach((si,r)=>{ const s=lib.syms[si]; visCols.forEach((c,ci)=>fillCell(cellEls[r][ci],s,c));
    cellEls[r][0].parentElement.classList.toggle('rowdirty',symDirty(s)); });
  paintSel();
}
function clampSel(){
  const R=view.length-1, C=visCols.length-1;
  for(const p of [act,anchor]){ p.r=Math.max(0,Math.min(R,p.r)); p.c=Math.max(0,Math.min(C,p.c)); }
}
let painted=[];
function selRect(){ return {r0:Math.min(act.r,anchor.r),r1:Math.max(act.r,anchor.r),c0:Math.min(act.c,anchor.c),c1:Math.max(act.c,anchor.c)}; }
function paintSel(){
  for(const td of painted) td.classList.remove('sel','active');
  grid.querySelectorAll('tr.activeRow').forEach(t=>t.classList.remove('activeRow'));
  painted=[]; if(!view.length) return;
  const q=selRect();
  for(let r=q.r0;r<=q.r1;r++) for(let c=q.c0;c<=q.c1;c++){ const td=cellEls[r]?.[c]; if(td){ td.classList.add('sel'); painted.push(td);} }
  const a=cellEls[act.r]?.[act.c]; if(a){ a.classList.add('active'); painted.push(a); a.parentElement.classList.add('activeRow'); }
}
function scrollToActive(){
  const td=cellEls[act.r]?.[act.c]; if(!td) return;
  const W=wrap.getBoundingClientRect(), T=td.getBoundingClientRect();
  const stickyL=44+(visCols[0]==='__name'&&act.c>0?(colWidths.__name||230):0), headH=28;
  if(T.top<W.top+headH) wrap.scrollTop-=W.top+headH-T.top;
  else if(T.bottom>W.bottom-14) wrap.scrollTop+=T.bottom-W.bottom+14;
  if(T.left<W.left+stickyL) wrap.scrollLeft-=W.left+stickyL-T.left;
  else if(T.right>W.right-14) wrap.scrollLeft+=T.right-W.right+14;
}
function moveTo(r,c,extend){
  act.r=r; act.c=c; clampSel(); if(!extend){ anchor.r=act.r; anchor.c=act.c; }
  paintSel(); scrollToActive(); renderPreview();
}

/* mouse selection */
let dragSel=false;
grid.addEventListener('mousedown',e=>{
  const rs=e.target.closest('.rs'); if(rs){ startResize(e,+rs.dataset.ci); return; }
  const th=e.target.closest('th[data-ci]'); if(th){ if(e.button===0) startColDrag(e,+th.dataset.ci,th); return; }
  if(e.target.closest('th')) return;
  const td=e.target.closest('td[data-r]'); if(!td || td.classList.contains('editing')) return;
  if(e.button!==0) return;
  commitEdit();
  const r=+td.dataset.r, c=+td.dataset.c;
  if(e.shiftKey){ act.r=r; act.c=c; } else { act.r=anchor.r=r; act.c=anchor.c=c; }
  dragSel=true; paintSel(); renderPreview(); wrap.focus({preventScroll:true}); e.preventDefault();
});
grid.addEventListener('mouseover',e=>{
  if(!dragSel) return; const td=e.target.closest('td[data-r]'); if(!td) return;
  act.r=+td.dataset.r; act.c=+td.dataset.c; paintSel();
});
addEventListener('mouseup',()=>{ if(dragSel){ dragSel=false; renderPreview(); } });
grid.addEventListener('dblclick',e=>{ const td=e.target.closest('td[data-r]'); if(td) startEdit(); });
let suppressClick=false;
function startColDrag(e,ci,th){
  const key=visCols[ci]; if(key==='__name') return;
  e.preventDefault(); commitEdit();
  const x0=e.clientX, mark=document.getElementById('dropMark'), ghost=document.getElementById('dragGhost');
  let dragging=false, target=-1;
  const minIdx=visCols[0]==='__name'?1:0;
  const mm=ev=>{
    if(!dragging){ if(Math.abs(ev.clientX-x0)<6) return; dragging=true; th.classList.add('dragging'); ghost.textContent=colLabel(key); ghost.style.display='block'; }
    ghost.style.left=(ev.clientX+12)+'px'; ghost.style.top=(ev.clientY+8)+'px';
    const ths=[...grid.querySelectorAll('thead th[data-ci]')];
    target=visCols.length;
    for(let i=minIdx;i<ths.length;i++){ const r=ths[i].getBoundingClientRect(); if(ev.clientX<r.left+r.width/2){ target=i; break; } }
    const W=wrap.getBoundingClientRect();
    const ref=target<ths.length?ths[target].getBoundingClientRect().left:ths[ths.length-1].getBoundingClientRect().right;
    mark.style.left=(ref-W.left+wrap.scrollLeft-1)+'px'; mark.style.top=wrap.scrollTop+'px'; mark.style.height=wrap.clientHeight+'px';
    mark.style.display=(target===ci||target===ci+1)?'none':'block';
    // auto-scroll near edges
    if(ev.clientX>W.right-30) wrap.scrollLeft+=20; else if(ev.clientX<W.left+60) wrap.scrollLeft-=20;
  };
  const mu=()=>{
    removeEventListener('mousemove',mm); removeEventListener('mouseup',mu);
    mark.style.display='none'; ghost.style.display='none'; th.classList.remove('dragging');
    if(!dragging) return;
    suppressClick=true; setTimeout(()=>suppressClick=false,0);
    if(target<0||target===ci||target===ci+1) return;
    const actKey=visCols[act.c], ancKey=visCols[anchor.c];
    const before=target<visCols.length?visCols[target]:null;
    columns.splice(columns.indexOf(key),1);
    if(before) columns.splice(columns.indexOf(before),0,key); else columns.push(key);
    renderTable(); act.c=visCols.indexOf(actKey); anchor.c=visCols.indexOf(ancKey); paintSel();
  };
  addEventListener('mousemove',mm); addEventListener('mouseup',mu);
}
grid.addEventListener('click',e=>{
  if(suppressClick) return;
  const th=e.target.closest('th[data-ci]'); if(!th||e.target.closest('.rs')) return;
  const c=visCols[+th.dataset.ci];
  if(sortState.col===c){ if(sortState.dir>0) sortState.dir=-1; else sortState.col=null; } else sortState={col:c,dir:1};
  const cur=view[act.r]; renderTable(); const r=view.indexOf(cur); if(r>=0) moveTo(r,act.c);
});
grid.addEventListener('contextmenu',e=>{
  const th=e.target.closest('th[data-ci]'); if(!th) return; e.preventDefault();
  colMenu(visCols[+th.dataset.ci],e.clientX,e.clientY);
});

/* column resize */
function startResize(e,ci){
  e.preventDefault(); e.stopPropagation();
  const col=grid.querySelectorAll('col')[ci+1], c=visCols[ci], x0=e.clientX, w0=parseInt(col.style.width);
  const mm=ev=>{ const w=Math.max(50,w0+ev.clientX-x0); col.style.width=w+'px'; colWidths[c]=w;
    grid.style.width=[...grid.querySelectorAll('col')].reduce((a,c)=>a+parseInt(c.style.width),0)+'px'; };
  const mu=()=>{ removeEventListener('mousemove',mm); removeEventListener('mouseup',mu); saveLayout(); };
  addEventListener('mousemove',mm); addEventListener('mouseup',mu);
}

/* editing */
function startEdit(initial){
  if(!view.length) return;
  commitEdit();
  const td=cellEls[act.r][act.c]; const s=lib.syms[view[act.r]], c=visCols[act.c];
  const inp=document.createElement('input');
  inp.value=initial!=null?initial:(getVal(s,c)??'');
  td.textContent=''; td.classList.add('editing'); td.appendChild(inp);
  inp.focus(); if(initial==null) inp.select(); else inp.setSelectionRange(inp.value.length,inp.value.length);
  editing={td,inp,s,c,r:act.r,ci:act.c};
  inp.addEventListener('keydown',ev=>{
    if(ev.key==='Enter'){ ev.preventDefault(); commitEdit(); moveTo(act.r+(ev.shiftKey?-1:1),act.c); wrap.focus(); }
    else if(ev.key==='Tab'){ ev.preventDefault(); commitEdit(); moveTo(act.r,act.c+(ev.shiftKey?-1:1)); wrap.focus(); }
    else if(ev.key==='Escape'){ ev.preventDefault(); cancelEdit(); wrap.focus(); }
    ev.stopPropagation();
  });
  inp.addEventListener('blur',()=>setTimeout(()=>{ if(editing&&editing.inp===inp) commitEdit(); },0));
}
function commitEdit(){
  if(!editing) return; const ed=editing; editing=null;
  ed.td.classList.remove('editing');
  const v=ed.inp.value;
  if(v!==(getVal(ed.s,ed.c)??'')) change(()=>setCell(ed.s,ed.c,v));
  fillCell(ed.td,ed.s,ed.c); paintSel();
}
function cancelEdit(){ if(!editing) return; const ed=editing; editing=null; ed.td.classList.remove('editing'); fillCell(ed.td,ed.s,ed.c); paintSel(); }

/* keyboard */
wrap.addEventListener('keydown',e=>{
  if(!lib||editing) return;
  const k=e.key, ctrl=e.ctrlKey||e.metaKey;
  const pageRows=Math.max(1,Math.floor(wrap.clientHeight/25)-2);
  if(k==='ArrowDown'){ e.preventDefault(); moveTo(ctrl?view.length-1:act.r+1,act.c,e.shiftKey); }
  else if(k==='ArrowUp'){ e.preventDefault(); moveTo(ctrl?0:act.r-1,act.c,e.shiftKey); }
  else if(k==='ArrowRight'){ e.preventDefault(); moveTo(act.r,ctrl?visCols.length-1:act.c+1,e.shiftKey); }
  else if(k==='ArrowLeft'){ e.preventDefault(); moveTo(act.r,ctrl?0:act.c-1,e.shiftKey); }
  else if(k==='PageDown'){ e.preventDefault(); moveTo(act.r+pageRows,act.c,e.shiftKey); }
  else if(k==='PageUp'){ e.preventDefault(); moveTo(act.r-pageRows,act.c,e.shiftKey); }
  else if(k==='Home'){ e.preventDefault(); moveTo(ctrl?0:act.r,0,e.shiftKey); }
  else if(k==='End'){ e.preventDefault(); moveTo(ctrl?view.length-1:act.r,visCols.length-1,e.shiftKey); }
  else if(k==='Tab'){ e.preventDefault(); moveTo(act.r,act.c+(e.shiftKey?-1:1)); }
  else if(k==='Enter'||k==='F2'){ e.preventDefault(); startEdit(); }
  else if(k==='Delete'||k==='Backspace'){ e.preventDefault(); clearSel(); }
  else if(ctrl && (k==='a'||k==='A')){ e.preventDefault(); anchor={r:0,c:0}; act={r:view.length-1,c:visCols.length-1}; paintSel(); }
  else if(ctrl && (k==='d'||k==='D')){ e.preventDefault(); fillDown(); }
  else if(!ctrl && !e.altKey && k.length===1){ e.preventDefault(); startEdit(k); }
});
addEventListener('keydown',e=>{
  const ctrl=e.ctrlKey||e.metaKey;
  if(ctrl && (e.key==='s'||e.key==='S')){ e.preventDefault(); save(false); }
  else if(ctrl && (e.key==='o'||e.key==='O')){ e.preventDefault(); openFile(); }
  else if(e.key==='F5'||(ctrl && !e.shiftKey && (e.key==='r'||e.key==='R'))){ e.preventDefault(); reloadLib(); }
  else if(ctrl && (e.key==='f'||e.key==='F') && lib){ e.preventDefault(); document.getElementById('search').focus(); }
  else if(ctrl && !editing && !/^(INPUT|TEXTAREA)$/.test(document.activeElement?.tagName||'') && (e.key==='z'||e.key==='Z')){ e.preventDefault(); e.shiftKey?redo():undo(); }
  else if(ctrl && !editing && !/^(INPUT|TEXTAREA)$/.test(document.activeElement?.tagName||'') && (e.key==='y'||e.key==='Y')){ e.preventDefault(); redo(); }
  else if(e.key==='Escape'){ hideMenus(); }
});
function selCells(){ const q=selRect(), out=[]; for(let r=q.r0;r<=q.r1;r++) for(let c=q.c0;c<=q.c1;c++) out.push([r,c]); return out; }
function clearSel(){
  let skipped=0;
  change(()=>{ let any=false;
    for(const [r,c] of selCells()){ const col=visCols[c]; if(col==='__name'){skipped++;continue;}
      const s=lib.syms[view[r]]; if((getVal(s,col)??'')!==''){ setCell(s,col,''); any=true; } }
    return any; });
  if(skipped) status('Názvy symbolů nelze vymazat','err');
}
function fillDown(){
  const q=selRect(); if(q.r1===q.r0) return;
  change(()=>{ for(let c=q.c0;c<=q.c1;c++){ const col=visCols[c]; if(col==='__name') continue;
    const v=getVal(lib.syms[view[q.r0]],col)??''; for(let r=q.r0+1;r<=q.r1;r++) setCell(lib.syms[view[r]],col,v); } });
}
document.addEventListener('copy',e=>{
  if(!lib||editing||document.activeElement!==wrap) return;
  const q=selRect(), rows=[];
  for(let r=q.r0;r<=q.r1;r++){ const row=[]; for(let c=q.c0;c<=q.c1;c++) row.push(getVal(lib.syms[view[r]],visCols[c])??''); rows.push(row.join('\t')); }
  e.clipboardData.setData('text/plain',rows.join('\n')); e.preventDefault();
  status('Zkopírováno '+(q.r1-q.r0+1)+'×'+(q.c1-q.c0+1));
});
document.addEventListener('paste',e=>{
  if(!lib||editing||document.activeElement!==wrap) return;
  e.preventDefault();
  let txt=e.clipboardData.getData('text/plain'); if(txt==null) return;
  txt=txt.replace(/\r\n?/g,'\n'); if(txt.endsWith('\n')) txt=txt.slice(0,-1);
  const data=txt.split('\n').map(l=>l.split('\t'));
  const q=selRect(); let errs=0;
  change(()=>{
    if(data.length===1&&data[0].length===1){
      for(const [r,c] of selCells()) if(setCell(lib.syms[view[r]],visCols[c],data[0][0])===false) errs++;
    } else {
      data.forEach((row,dr)=>row.forEach((v,dc)=>{ const r=q.r0+dr,c=q.c0+dc;
        if(r<view.length&&c<visCols.length) if(setCell(lib.syms[view[r]],visCols[c],v)===false) errs++; }));
      act.r=Math.min(view.length-1,q.r0+data.length-1); act.c=Math.min(visCols.length-1,q.c0+Math.max(...data.map(r=>r.length))-1);
      anchor.r=q.r0; anchor.c=q.c0;
    }
  });
  if(errs) status(errs+' buněk nešlo vložit (neplatný/duplicitní název)','err');
});

/* ---------- column menu / management ---------- */
const menu=document.getElementById('menu'), colsPanel=document.getElementById('colsPanel');
function hideMenus(){ menu.style.display='none'; colsPanel.style.display='none'; }
addEventListener('mousedown',e=>{ if(!menu.contains(e.target)) menu.style.display='none'; if(!colsPanel.contains(e.target)&&e.target.id!=='btnCols') colsPanel.style.display='none'; });
function colMenu(c,x,y){
  const mand=c==='__name'||MANDATORY.includes(c);
  const items=[
    ['Seřadit A→Z',()=>{sortState={col:c,dir:1};renderTable();}],
    ['Seřadit Z→A',()=>{sortState={col:c,dir:-1};renderTable();}],
    ['-'],
    ['Přejmenovat pole…',()=>renameField(c),mand],
    ['Smazat pole ze všech symbolů…',()=>deleteField(c),mand],
    ['Skrýt sloupec',()=>{hiddenCols.add(c);renderTable();},c==='__name'],
    ['-'],
    ['Přidat nové pole…',addField],
  ];
  menu.innerHTML='';
  for(const [t,fn,dis] of items){
    if(t==='-'){ menu.appendChild(document.createElement('hr')); continue; }
    const d=document.createElement('div'); d.textContent=t; if(dis) d.className='dis';
    d.onclick=()=>{ hideMenus(); fn(); }; menu.appendChild(d);
  }
  menu.style.display='block';
  menu.style.left=Math.min(x,innerWidth-210)+'px'; menu.style.top=Math.min(y,innerHeight-menu.offsetHeight-8)+'px';
}
function validFieldName(n){
  if(!n) return 'Prázdný název'; if(n==='__name') return 'Neplatný název';
  if(columns.includes(n)) return 'Pole „'+n+'“ už existuje';
  return null;
}
function addField(){
  const n=(prompt('Název nového pole (např. "Manufacturer", "MPN", "LCSC Part #"):')||'').trim();
  if(!n) return; const err=validFieldName(n); if(err){ status(err,'err'); return; }
  change(()=>{ columns.push(n); });
  renderTable(); moveTo(act.r,visCols.indexOf(n));
  status('Pole „'+n+'“ přidáno – vyplň hodnoty (prázdné se do souboru nezapíšou)','ok');
}
function renameField(c){
  const n=(prompt('Nový název pole „'+c+'“:',c)||'').trim();
  if(!n||n===c) return; const err=validFieldName(n); if(err){ status(err,'err'); return; }
  change(()=>{ for(const s of lib.syms) for(const e of s.entries) if(!e.deleted&&e.key===c) e.key=n;
    columns[columns.indexOf(c)]=n; });
  if(colWidths[c]) colWidths[n]=colWidths[c];
  renderTable();
}
function deleteField(c){
  const cnt=lib.syms.filter(s=>liveEntry(s,c)).length;
  if(!confirm('Smazat pole „'+c+'“ z '+cnt+' symbolů?')) return;
  change(()=>{ for(const s of lib.syms){ for(let i=s.entries.length-1;i>=0;i--){ const e=s.entries[i];
      if(!e.deleted&&e.key===c){ if(e.ni<0) s.entries.splice(i,1); else e.deleted=true; } } }
    columns=columns.filter(x=>x!==c); });
  renderTable();
}
document.getElementById('btnCols').onclick=e=>{
  if(colsPanel.style.display==='block'){ colsPanel.style.display='none'; return; }
  colsPanel.innerHTML='';
  for(const c of columns){ if(c==='__name') continue;
    const l=document.createElement('label'); const cb=document.createElement('input'); cb.type='checkbox'; cb.checked=!hiddenCols.has(c);
    cb.onchange=()=>{ cb.checked?hiddenCols.delete(c):hiddenCols.add(c); renderTable(); };
    const cnt=lib.syms.filter(s=>liveEntry(s,c)).length;
    l.append(cb,document.createTextNode(colLabel(c)+'  '),Object.assign(document.createElement('span'),{textContent:'('+cnt+')',style:'color:var(--muted)'}));
    colsPanel.appendChild(l); }
  const r=e.target.getBoundingClientRect(); colsPanel.style.left=r.left+'px'; colsPanel.style.top=(r.bottom+4)+'px'; colsPanel.style.display='block';
};

/* ---------- toolbar ---------- */
document.getElementById('btnOpen').onclick=openFile;
document.getElementById('btnSave').onclick=()=>save(false);
document.getElementById('btnSaveAs').onclick=()=>save(true);
document.getElementById('btnReload').onclick=()=>reloadLib();
document.getElementById('btnUndo').onclick=undo;
document.getElementById('btnRedo').onclick=redo;
document.getElementById('btnAddField').onclick=addField;
document.getElementById('btnDelSym').onclick=deleteSymbols;
document.getElementById('btnDerive').onclick=deriveDialog;
function deriveDialog(){
  if(!lib||!view.length) return; commitEdit();
  const root=rootOf(lib.syms[view[act.r]]);
  if(root.isNew) return;
  const dlg=document.getElementById('dlg');
  document.getElementById('dlgTitle').textContent='Nové odvozené symboly z „'+root.name+'“';
  const ta=document.getElementById('dlgNames'); ta.value='';
  ta.placeholder=root.name+'_10k\n'+root.name+'_4k7\n'+root.name+'_100R';
  document.getElementById('dlgSync').checked=document.getElementById('syncValue').checked;
  document.getElementById('dlgErr').textContent='';
  dlg.showModal(); ta.focus();
  document.getElementById('dlgOk').onclick=()=>{
    const names=ta.value.split(/\r?\n/).map(x=>x.trim()).filter(Boolean);
    if(!names.length){ dlg.close(); return; }
    const err=names.find((n,i)=>!n||NAME_BAD.test(n)||names.indexOf(n)!==i||lib.syms.some(o=>!o.deleted&&o.name===n));
    if(err!==undefined){ document.getElementById('dlgErr').textContent='Neplatný nebo duplicitní název: „'+err+'“'; return; }
    const sync=document.getElementById('dlgSync').checked;
    const made=names.map(n=>makeDerived(root,n,sync));
    change(()=>{
      let idx=lib.syms.indexOf(root);
      for(let i=idx+1;i<lib.syms.length;i++) if(rootOf(lib.syms[i])===root) idx=i;
      lib.syms.splice(idx+1,0,...made);
    });
    dlg.close();
    if(sortState.col||filterText){ sortState={col:null,dir:1}; filterText=''; document.getElementById('search').value=''; }
    renderTable();
    const r0=view.indexOf(lib.syms.indexOf(made[0]));
    act={r:r0+made.length-1,c:visCols.indexOf('Value')>=0?visCols.indexOf('Value'):0}; anchor={r:r0,c:act.c};
    paintSel(); scrollToActive(); renderPreview(); wrap.focus();
    status('Vytvořeno '+made.length+' odvozených symbolů – uprav hodnoty a ulož','ok');
  };
  document.getElementById('dlgCancel').onclick=()=>dlg.close();
}
document.getElementById('search').addEventListener('input',e=>{ filterText=e.target.value; renderTable(); renderPreview(); });
document.getElementById('search').addEventListener('keydown',e=>{ if(e.key==='Enter'||e.key==='Escape'){ if(e.key==='Escape'){e.target.value='';filterText='';renderTable();} wrap.focus(); } });
function updateButtons(){
  const d=isDirty();
  document.getElementById('btnSave').disabled=!lib||!d;
  document.getElementById('btnSaveAs').disabled=!lib;
  document.getElementById('btnReload').disabled=!lib||(!serverMode&&!fileHandle);
  document.getElementById('btnUndo').disabled=!undoStack.length;
  document.getElementById('btnRedo').disabled=!redoStack.length;
  document.getElementById('btnAddField').disabled=!lib;
  document.getElementById('btnDerive').disabled=!lib||!view.length;
  document.getElementById('btnDelSym').disabled=!lib||!view.length;
  document.getElementById('btnCols').disabled=!lib;
  document.title=(d?'● ':'')+(fileName?fileName+' – ':'')+'KiCad Symbol Fields Editor';
  if(lib){ const n=lib.syms.filter(symDirty).length; if(n) status(n+' upravených symbolů – neuloženo'); }
}
let stT=null;
function status(msg,cls){ const el=document.getElementById('status'); el.textContent=msg; el.className=cls||''; clearTimeout(stT);
  if(cls==='err') stT=setTimeout(()=>{ el.className=''; updateButtons(); },5000); }

/* splitter */
document.getElementById('splitter').addEventListener('mousedown',e=>{
  e.preventDefault(); const side=document.getElementById('side'); const x0=e.clientX, w0=side.offsetWidth;
  const mm=ev=>{ side.style.width=Math.max(260,Math.min(innerWidth-300,w0-(ev.clientX-x0)))+'px'; };
  const mu=()=>{ removeEventListener('mousemove',mm); removeEventListener('mouseup',mu); fitView(); saveLayout(); };
  addEventListener('mousemove',mm); addEventListener('mouseup',mu);
});

/* ============================================================
   Symbol preview (SVG)
   ============================================================ */
const svg=document.getElementById('svg');
const COL={body:'#840000',fillBg:'#ffffc2',pin:'#840000',pinName:'#006464',pinNum:'#a90000',field:'#006464',text:'#006464',hidden:'#a9a9a9'};
const DEF_W=0.1524, FONT_K=1.4;
let vb=null, bbox=null;

function renderPreview(){
  const nm=document.getElementById('pvName'), ctl=document.getElementById('pvCtl'), info=document.getElementById('info');
  if(!lib||!view.length){ nm.textContent='—'; ctl.innerHTML=''; info.innerHTML=''; svg.innerHTML=''; return; }
  const s=lib.syms[view[act.r]];
  if(pvSymName!==s.origName){ pvSymName=s.origName; pvUnit=1; pvStyle=1; }
  // graphics come from the root parent for derived symbols
  const g=rootOf(s);
  const units=Math.max(1,...g.subs.map(x=>x.unit));
  const styles=Math.max(1,...g.subs.map(x=>x.style));
  if(pvUnit>units) pvUnit=1; if(pvStyle>styles) pvStyle=1;
  nm.textContent=s.name;
  ctl.innerHTML='';
  if(units>1){
    const sel=document.createElement('select');
    for(let u=1;u<=units;u++){ const sub=g.subs.find(x=>x.unit===u); const un=sub&&kid(sub.node,'unit_name');
      sel.add(new Option('Jednotka '+String.fromCharCode(64+u)+(un?' – '+un.c[1].v:''),u)); }
    sel.value=pvUnit; sel.onchange=()=>{ pvUnit=+sel.value; draw(s,g); fitView(); };
    ctl.appendChild(sel);
  }
  if(styles>1){
    const sel=document.createElement('select'); sel.add(new Option('Standard',1)); sel.add(new Option('De Morgan',2));
    sel.value=pvStyle; sel.onchange=()=>{ pvStyle=+sel.value; draw(s,g); fitView(); }; ctl.appendChild(sel);
  }
  const fb=document.createElement('button'); fb.textContent='Celý'; fb.onclick=fitView; ctl.appendChild(fb);
  const tags=[]; if(s.ext) tags.push('odvozen z '+(parentOf(s)?.name||s.ext)); if(s.power) tags.push('napájecí symbol');
  if(tags.length) ctl.appendChild(Object.assign(document.createElement('span'),{textContent:tags.join(' · ')}));
  const pinCount=g.subs.reduce((a,x)=>a+kids(x.node,'pin').length,0);
  const derived=lib.syms.filter(x=>!x.deleted&&parentOf(x)===s).map(x=>x.name);
  const rows=[['Jednotek',units],['Pinů',pinCount]];
  if(derived.length) rows.push(['Odvozené symboly',derived.join(', ')]);
  const flags=['in_bom','on_board','exclude_from_sim'].map(f=>{ const n=kid((s.node||g.node),f); return n?f+': '+n.c[1].v:null; }).filter(Boolean);
  if(flags.length) rows.push(['Příznaky',flags.join(' · ')]);
  for(const e of s.entries) if(!e.deleted && !['Reference','Value'].includes(e.key) && e.value) rows.push([colLabel(e.key),e.value]);
  info.innerHTML='<dl>'+rows.map(([a,b])=>{
    const v=/^https?:\/\//.test(String(b))?`<a href="${esc(b)}" target="_blank" rel="noopener">${esc(b)}</a>`:esc(b);
    return `<dt>${esc(a)}</dt><dd>${v}</dd>`; }).join('')+'</dl>';
  const keep=vb&&svg.dataset.sym===s.origName+'|'+pvUnit+'|'+pvStyle;
  draw(s,g);
  if(!keep) fitView(); else applyVB();
}

function draw(s,g){
  svg.dataset.sym=s.origName+'|'+pvUnit+'|'+pvStyle;
  const out=[]; const bb={x0:Infinity,y0:Infinity,x1:-Infinity,y1:-Infinity};
  const ext=(x,y)=>{ if(x<bb.x0)bb.x0=x; if(x>bb.x1)bb.x1=x; if(y<bb.y0)bb.y0=y; if(y>bb.y1)bb.y1=y; };
  const P=(n)=>[num(n,1),-num(n,2)]; // lib y-up → svg y-down
  const strokeOf=n=>{ const st=kid(n,'stroke'); const w=st&&kid(st,'width')?num(kid(st,'width'),1):0;
    let col=COL.body; const cc=st&&kid(st,'color'); if(cc&&(+cc.c[4].v)>0&&(+cc.c[1].v+ +cc.c[2].v+ +cc.c[3].v)>0) col=`rgba(${cc.c[1].v},${cc.c[2].v},${cc.c[3].v},${cc.c[4].v})`;
    const tp=st&&kid(st,'type'); const dash=tp?({dash:'0.6 0.3',dot:'0.1 0.3',dash_dot:'0.6 0.3 0.1 0.3'}[tp.c[1].v]||''):'';
    return `stroke="${col}" stroke-width="${w>0?w:DEF_W}"${dash?` stroke-dasharray="${dash}"`:''}`; };
  const fillOf=n=>{ const f=kid(n,'fill'); const t=f&&kid(f,'type')?kid(f,'type').c[1].v:'none';
    if(t==='outline') return `fill="${COL.body}"`; if(t==='background') return `fill="${COL.fillBg}"`;
    if(t==='color'){ const c=kid(f,'color'); if(c) return `fill="rgba(${c.c[1].v},${c.c[2].v},${c.c[3].v},${c.c[4].v})"`; }
    return 'fill="none"'; };
  const subs=g.subs.filter(x=>(x.unit===0||x.unit===pvUnit)&&(x.style===0||x.style===pvStyle));
  // filled shapes first (background), then the rest – like KiCad
  const items=[]; for(const sub of subs) for(const it of sub.node.c) if(it.t==='l') items.push(it);
  const order=it=>{ const f=kid(it,'fill'); const t=f&&kid(f,'type')?kid(f,'type').c[1].v:''; return t==='background'?0:1; };
  items.sort((a,b)=>order(a)-order(b));
  const pinNamesN=s.pinNames||g.pinNames, pinNumbersN=s.pinNumbers||g.pinNumbers;
  const nameOffset=pinNamesN&&kid(pinNamesN,'offset')?num(kid(pinNamesN,'offset'),1):0.508;
  const namesHidden=hasFlag(pinNamesN,'hide'), numbersHidden=hasFlag(pinNumbersN,'hide');
  const pins=[];
  for(const it of items){
    const h=head(it);
    if(h==='rectangle'){ const [x0,y0]=P(kid(it,'start')),[x1,y1]=P(kid(it,'end'));
      out.push(`<rect x="${Math.min(x0,x1)}" y="${Math.min(y0,y1)}" width="${Math.abs(x1-x0)}" height="${Math.abs(y1-y0)}" ${strokeOf(it)} ${fillOf(it)} stroke-linejoin="round"/>`); ext(x0,y0); ext(x1,y1); }
    else if(h==='polyline'||h==='bezier'){ const pts=kids(kid(it,'pts'),'xy').map(P); pts.forEach(p=>ext(...p));
      if(h==='bezier'&&pts.length===4) out.push(`<path d="M${pts[0]} C${pts[1]} ${pts[2]} ${pts[3]}" ${strokeOf(it)} ${fillOf(it)}/>`);
      else out.push(`<polyline points="${pts.map(p=>p.join(',')).join(' ')}" ${strokeOf(it)} ${fillOf(it)} stroke-linejoin="round" stroke-linecap="round"/>`); }
    else if(h==='circle'){ const [cx,cy]=P(kid(it,'center')), r=num(kid(it,'radius'),1); ext(cx-r,cy-r); ext(cx+r,cy+r);
      out.push(`<circle cx="${cx}" cy="${cy}" r="${r}" ${strokeOf(it)} ${fillOf(it)}/>`); }
    else if(h==='arc' && kid(it,'mid')){ const a=P(kid(it,'start')),m=P(kid(it,'mid')),b=P(kid(it,'end'));
      const d=arcPath(a,m,b); [a,m,b].forEach(p=>ext(...p)); out.push(`<path d="${d}" ${strokeOf(it)} ${fillOf(it)}/>`); }
    else if(h==='text'){ const at=kid(it,'at'); const [x,y]=P(at); const ang=(at.c[3]?num(at,3):0)/10;
      if(!hasFlag(kid(it,'effects'),'hide')) out.push(textSvg(it.c[1].v,x,y,ang,kid(it,'effects'),COL.text,ext)); }
    else if(h==='text_box'){ const st=kid(it,'start'), en=kid(it,'end');
      if(st&&en){ const [x0,y0]=P(st),[x1,y1]=P(en); out.push(`<rect x="${Math.min(x0,x1)}" y="${Math.min(y0,y1)}" width="${Math.abs(x1-x0)}" height="${Math.abs(y1-y0)}" ${strokeOf(it)} ${fillOf(it)}/>`);
        out.push(textSvg(it.c[1].v,(x0+x1)/2,(y0+y1)/2,0,kid(it,'effects'),COL.text,ext)); } }
    else if(h==='pin') pins.push(it);
  }
  for(const p of pins) out.push(pinSvg(p,nameOffset,namesHidden,numbersHidden,ext));
  // visible fields with current (edited) values
  for(const e of s.entries){
    if(e.deleted) continue; const pn=e.ni>=0?s.propNodes[e.ni]:e.src; if(!pn) continue;
    const eff=kid(pn,'effects'); if(hasFlag(pn,'hide')||hasFlag(eff,'hide')) continue;
    const at=kid(pn,'at'); if(!at) continue; const [x,y]=P(at);
    let txt=e.value; if(e.key==='Reference') txt+='?';
    if(hasFlag(pn,'show_name')) txt=e.key+': '+txt;
    out.push(textSvg(txt,x,y,at.c[3]?num(at,3):0,eff,COL.field,ext));
  }
  if(!isFinite(bb.x0)){ bb.x0=-5;bb.y0=-5;bb.x1=5;bb.y1=5; }
  bbox=bb;
  const grid=`<defs><pattern id="gp" width="2.54" height="2.54" patternUnits="userSpaceOnUse"><circle cx="0" cy="0" r="0.09" fill="#c9c4b5"/></pattern></defs><rect x="-500" y="-500" width="1000" height="1000" fill="url(#gp)"/>`;
  const cross=`<path d="M-0.8 0H0.8M0 -0.8V0.8" stroke="#b5ae9c" stroke-width="0.08"/>`;
  svg.innerHTML=grid+cross+out.join('');
}

function arcPath(a,m,b){
  const [ax,ay]=a,[bx,by]=m,[cx,cy]=b;
  const d=2*(ax*(by-cy)+bx*(cy-ay)+cx*(ay-by));
  if(Math.abs(d)<1e-9) return `M${a}L${b}`;
  const ux=((ax*ax+ay*ay)*(by-cy)+(bx*bx+by*by)*(cy-ay)+(cx*cx+cy*cy)*(ay-by))/d;
  const uy=((ax*ax+ay*ay)*(cx-bx)+(bx*bx+by*by)*(ax-cx)+(cx*cx+cy*cy)*(bx-ax))/d;
  const r=Math.hypot(ax-ux,ay-uy);
  const ang=(x,y)=>Math.atan2(y-uy,x-ux); const norm=v=>{ v%=2*Math.PI; return v<0?v+2*Math.PI:v; };
  const a0=ang(ax,ay), am=ang(bx,by), a1=ang(cx,cy);
  const dm=norm(am-a0), d1=norm(a1-a0);
  const sweep=dm<d1?1:0; const span=sweep?d1:2*Math.PI-d1;
  return `M${ax},${ay}A${r},${r} 0 ${span>Math.PI?1:0} ${sweep} ${cx},${cy}`;
}

function fontOf(eff){
  const f=eff&&kid(eff,'font'); const sz=f&&kid(f,'size')?num(kid(f,'size'),1):1.27;
  return {size:sz,bold:hasFlag(f,'bold'),italic:hasFlag(f,'italic'),color:(()=>{ const c=f&&kid(f,'color'); return c&&+c.c[4].v>0&&(+c.c[1].v+ +c.c[2].v+ +c.c[3].v)>0?`rgb(${c.c[1].v},${c.c[2].v},${c.c[3].v})`:null; })()};
}
function markup(str){
  // KiCad markup: ~{overbar}, _{sub}, ^{sup}
  let out='', i=0;
  while(i<str.length){
    const m=/^([~_^])\{/.exec(str.slice(i));
    if(m){ let depth=1,j=i+2; while(j<str.length&&depth){ if(str[j]==='{')depth++; else if(str[j]==='}')depth--; j++; }
      const inner=esc(str.slice(i+2,j-1));
      out+= m[1]==='~'?`<tspan text-decoration="overline">${inner}</tspan>`: m[1]==='_'?`<tspan baseline-shift="sub" font-size="75%">${inner}</tspan>`:`<tspan baseline-shift="super" font-size="75%">${inner}</tspan>`;
      i=j; } else { out+=esc(str[i]); i++; }
  }
  return out;
}
function textSvg(str,x,y,angDeg,eff,col,ext,opts={}){
  const f=fontOf(eff); const j=eff&&kid(eff,'justify'); const js=j?j.c.slice(1).map(a=>a.v):[];
  let anchor=opts.anchor||(js.includes('left')?'start':js.includes('right')?'end':'middle');
  let base=opts.base||(js.includes('top')?'hanging':js.includes('bottom')?'text-after-edge':'central');
  let a=((angDeg%360)+360)%360;
  // KiCad keeps text readable: 180→0, 270→90 with flipped justification
  if(a>90&&a<=270){ a=(a+180)%360; anchor=anchor==='start'?'end':anchor==='end'?'start':anchor;
    base=base==='hanging'?'text-after-edge':base==='text-after-edge'?'hanging':base; }
  const fs=f.size*FONT_K; const w=str.length*f.size*0.85;
  // extend bbox approx
  const dx=anchor==='start'?[0,w]:anchor==='end'?[-w,0]:[-w/2,w/2];
  if(Math.abs(a-90)<1){ ext(x-f.size,y-dx[1]); ext(x+f.size,y-dx[0]); } else { ext(x+dx[0],y-f.size); ext(x+dx[1],y+f.size); }
  const rot=a?` transform="rotate(${-a} ${x} ${y})"`:'';
  return `<text x="${x}" y="${y}" font-size="${fs}" fill="${opts.color||f.color||col}" text-anchor="${anchor}" dominant-baseline="${base}"${f.bold?' font-weight="bold"':''}${f.italic?' font-style="italic"':''}${rot}${opts.op?` opacity="${opts.op}"`:''}>${markup(str)}</text>`;
}

function pinSvg(p,nameOffset,namesHidden,numbersHidden,ext){
  const at=kid(p,'at'); const x=num(at,1), y=-num(at,2), ang=at.c[3]?num(at,3):0;
  const L=kid(p,'length')?num(kid(p,'length'),1):2.54;
  const hidden=hasFlag(p,'hide');
  const rad=ang*Math.PI/180, dx=Math.round(Math.cos(rad)*1e6)/1e6, dy=-Math.round(Math.sin(rad)*1e6)/1e6;
  const ex=x+dx*L, ey=y+dy*L;
  ext(x,y); ext(ex,ey);
  const col=hidden?COL.hidden:COL.pin, op=hidden?0.6:1;
  const style=p.c[2]?p.c[2].v:'line';
  let o=`<g opacity="${op}">`;
  const R=0.635;
  let lx=x, ly=y;
  if(style.includes('inverted')){ const cx=ex-dx*R, cy=ey-dy*R; o+=`<circle cx="${cx}" cy="${cy}" r="${R}" fill="none" stroke="${col}" stroke-width="${DEF_W}"/>`; o+=`<line x1="${x}" y1="${y}" x2="${ex-dx*2*R}" y2="${ey-dy*2*R}" stroke="${col}" stroke-width="${DEF_W}"/>`; }
  else if(L>0) o+=`<line x1="${x}" y1="${y}" x2="${ex}" y2="${ey}" stroke="${col}" stroke-width="${DEF_W}"/>`;
  if(style.includes('clock')){ const px=-dy, py=dx, c=R; // triangle inside body
    o+=`<polyline points="${ex+px*c},${ey+py*c} ${ex+dx*c},${ey+dy*c} ${ex-px*c},${ey-py*c}" fill="none" stroke="${col}" stroke-width="${DEF_W}"/>`; }
  if(style==='input_low'||style==='clock_low'||style==='output_low'){ const px=-dy,py=dx;
    o+=`<polyline points="${ex},${ey} ${ex-dx*R*2},${ey-dy*R*2+(dx?-R*2:0)} ${ex-dx*R*2},${ey-dy*R*2}" fill="none" stroke="${col}" stroke-width="${DEF_W}"/>`; }
  o+=`<circle cx="${x}" cy="${y}" r="0.25" fill="none" stroke="${col}" stroke-width="0.05"/>`;
  const nameN=kid(p,'name'), numN=kid(p,'number');
  const name=nameN?nameN.c[1].v:'', number=numN?numN.c[1].v:'';
  const vertical=Math.abs(dx)<0.5;
  const gap=0.25;
  const showName=!namesHidden && name && name!=='~' && !hasFlag(kid(nameN,'effects'),'hide');
  const showNum=!numbersHidden && number && !hasFlag(kid(numN,'effects'),'hide');
  const mx=(x+ex)/2, my=(y+ey)/2;
  const T=(s,px,py,eff,c,anchor,base)=>textSvg(s,px,py,vertical?90:0,eff,c,ext,{anchor,base,op:1});
  if(nameOffset>0){
    if(showName){ const nx=ex+dx*nameOffset, ny=ey+dy*nameOffset;
      // direction along pin away from connection point
      const anc=vertical?(dy<0?'start':'end'):(dx>0?'start':'end');
      o+=T(name,nx,ny,kid(nameN,'effects'),COL.pinName,anc,'central'); }
    if(showNum){ o+=T(number,vertical?mx-gap:mx,vertical?my:my-gap,kid(numN,'effects'),COL.pinNum,'middle','text-after-edge'); }
  } else {
    if(showName) o+=T(name,vertical?mx-gap:mx,vertical?my:my-gap,kid(nameN,'effects'),COL.pinName,'middle','text-after-edge');
    if(showNum) o+=T(number,vertical?mx+gap:mx,vertical?my:my+gap,kid(numN,'effects'),COL.pinNum,'middle','hanging');
  }
  return o+'</g>';
}

/* pan / zoom */
function applyVB(){ if(vb) svg.setAttribute('viewBox',`${vb.x} ${vb.y} ${vb.w} ${vb.h}`); }
function fitView(){
  if(!bbox) return; const r=svg.getBoundingClientRect(); const W=r.width||400,H=r.height||300;
  let w=bbox.x1-bbox.x0, h=bbox.y1-bbox.y0; const m=Math.max(2.54,0.08*Math.max(w,h)); w+=2*m; h+=2*m;
  const k=Math.max(w/W,h/H); const vw=W*k, vh=H*k;
  vb={x:(bbox.x0+bbox.x1)/2-vw/2,y:(bbox.y0+bbox.y1)/2-vh/2,w:vw,h:vh}; applyVB();
}
svg.addEventListener('wheel',e=>{
  if(!vb) return; e.preventDefault(); const r=svg.getBoundingClientRect();
  const k=e.deltaY>0?1.15:1/1.15; const px=vb.x+(e.clientX-r.left)/r.width*vb.w, py=vb.y+(e.clientY-r.top)/r.height*vb.h;
  vb={x:px-(px-vb.x)*k,y:py-(py-vb.y)*k,w:vb.w*k,h:vb.h*k}; applyVB();
},{passive:false});
svg.addEventListener('mousedown',e=>{
  if(!vb) return; e.preventDefault(); svg.classList.add('pan'); const r=svg.getBoundingClientRect(); const x0=e.clientX,y0=e.clientY,v0={...vb};
  const mm=ev=>{ vb.x=v0.x-(ev.clientX-x0)/r.width*v0.w; vb.y=v0.y-(ev.clientY-y0)/r.height*v0.h; applyVB(); };
  const mu=()=>{ svg.classList.remove('pan'); removeEventListener('mousemove',mm); removeEventListener('mouseup',mu); };
  addEventListener('mousemove',mm); addEventListener('mouseup',mu);
});
svg.addEventListener('dblclick',fitView);
new ResizeObserver(()=>{ if(bbox && vb){ fitView(); } }).observe(document.getElementById('svgWrap'));

/* ============================================================
   Server mode – started by "KiCad Symbol Fields Editor.cmd":
   automatically opens the .kicad_sym next to the app and saves to it
   ============================================================ */
let serverMode=false, serverAvailable=false, serverPath='', serverMtime='';
const baseName=p=>p.split(/[\\/]/).pop();
const dirName=p=>p.slice(0,Math.max(p.lastIndexOf('\\'),p.lastIndexOf('/')));
async function api(url,opt){
  let r; try{ r=await fetch(url,Object.assign({cache:'no-store'},opt||{})); }
  catch(_){ throw new Error('spouštěč neběží – spusť znovu „KiCad Symbol Fields Editor.cmd“'); }
  if(!r.ok) throw new Error(await r.text()); return r;
}
async function serverLoad(path,keep){
  const r=await api('api/file?path='+encodeURIComponent(path));
  const text=await r.text();
  const wasMode=serverMode, wasPath=serverPath;
  serverMode=true; serverPath=path;
  if(loadText(text,baseName(path),null,keep)===false){ serverMode=wasMode; serverPath=wasPath; return; }
  serverMtime=r.headers.get('X-Mtime')||'';
}
let changedOnDisk=false, saving=false;
async function reloadLib(){
  if(!lib||(!serverMode&&!fileHandle)) return;
  commitEdit();
  if(isDirty() && !confirm('Zahodit neuložené změny a načíst knihovnu znovu z disku?')) return;
  try{
    if(serverMode) await serverLoad(serverPath,true);
    else { const f=await fileHandle.getFile(); loadText(await f.text(),f.name,fileHandle,true); }
  }catch(err){ status('Nelze znovu načíst: '+err.message,'err'); }
  markChanged(false);
}
function markChanged(on){
  changedOnDisk=on; const b=document.getElementById('btnReload'); b.classList.toggle('alert',on);
  if(on) status('Soubor byl změněn mimo aplikaci (např. v KiCadu) – „Znovu načíst“ (F5)','err');
}
setInterval(async()=>{
  if(!serverMode||!serverPath||saving||changedOnDisk||document.hidden) return;
  try{ const m=await (await fetch('api/mtime?path='+encodeURIComponent(serverPath),{cache:'no-store'})).text();
    if(!saving && m && serverMtime && m!==serverMtime) markChanged(true); }catch(_){}
},2000);

let recent=[];
async function refreshLibList(){
  if(!serverAvailable) return;
  try{ recent=(await (await api('api/state')).json()).recent||[]; }catch(_){ return; }
  let sel=document.getElementById('libSelect');
  if(!sel){
    sel=document.createElement('select'); sel.id='libSelect'; sel.title='Naposledy otevřené knihovny';
    sel.style.cssText='font:inherit;padding:3px 4px;border:1px solid var(--line);border-radius:5px;max-width:130px';
    sel.onchange=async()=>{ const target=sel.value; sel.selectedIndex=0; if(!target) return;
      if(isDirty() && !confirm('Neuložené změny budou ztraceny. Pokračovat?')) return;
      try{ await serverLoad(target); }catch(err){ status(err.message,'err'); } };
    document.getElementById('btnOpen').after(sel);
  }
  sel.innerHTML=''; sel.add(new Option('Nedávné…',''));
  for(const f of recent){ if(f.path===serverPath) continue;
    const o=new Option(baseName(f.path)+'  —  '+dirName(f.path)+(f.exists?'':'  (chybí)'),f.path); o.disabled=!f.exists; sel.add(o); }
  sel.style.display=sel.options.length>1?'':'none';
}
let layoutT=null;
function saveLayout(){
  if(!serverAvailable||!lib) return;
  clearTimeout(layoutT);
  layoutT=setTimeout(()=>{
    const merged=columns.slice(); for(const k of layout.order) if(!merged.includes(k)) merged.push(k);
    layout.order=merged; layout.hidden=[...new Set([...layout.hidden.filter(k=>!columns.includes(k)),...hiddenCols])];
    layout.side=document.getElementById('side').offsetWidth;
    fetch('api/layout',{method:'PUT',body:JSON.stringify(layout)}).catch(()=>{});
  },600);
}
const clientId=Math.random().toString(36).slice(2);
const ping=()=>fetch('api/ping?id='+clientId,{cache:'no-store'}).catch(()=>{});
async function serverInit(){
  if(!/^https?:/.test(location.protocol)) return false;
  let st;
  try{ st=await (await api('api/state')).json(); }catch(_){ return false; }
  serverAvailable=true;
  const bs=document.getElementById('btnShortcut'); bs.style.display='';
  bs.onclick=()=>{ const d=document.getElementById('dlgSc'); d.showModal();
    document.getElementById('scCancel').onclick=()=>d.close();
    document.getElementById('scOk').onclick=async()=>{
      const desk=document.getElementById('scDesk').checked, start=document.getElementById('scStart').checked;
      d.close(); if(!desk&&!start) return;
      try{ const r=await (await api('api/shortcut?desktop='+(desk?1:0)+'&start='+(start?1:0))).json();
        status('Zástupce vytvořen: '+r.made.map(x=>dirName(x).split(/[\\/]/).pop()).join(', '),'ok');
      }catch(err){ status('Zástupce nešlo vytvořit: '+err.message,'err'); } }; };
  try{ const L=await (await api('api/layout')).json();
    if(L&&typeof L==='object'){ layout.order=Array.isArray(L.order)?L.order:[]; layout.hidden=Array.isArray(L.hidden)?L.hidden:[];
      Object.assign(layout.widths,L.widths||{}); layout.side=+L.side||0;
      if(layout.side) document.getElementById('side').style.width=Math.max(260,Math.min(innerWidth-300,layout.side))+'px'; } }catch(_){}
  refreshLibList();
  ping(); setInterval(ping,5000);
  document.addEventListener('visibilitychange',()=>{ if(!document.hidden) ping(); });
  addEventListener('pagehide',()=>navigator.sendBeacon('api/bye?id='+clientId));
  if(st.lastFile){
    if(st.exists){ try{ await serverLoad(st.lastFile); }catch(err){ status('Nelze načíst: '+err.message,'err'); } }
    else status('Naposledy použitá knihovna už neexistuje: '+st.lastFile,'err');
  }
  return true;
}
serverInit().then(ok=>{ if(!ok && !window.showOpenFilePicker) status('Tip: v Chrome/Edge lze ukládat přímo do souboru; tady jen stažením','err'); });
</script>
</body>
</html>
