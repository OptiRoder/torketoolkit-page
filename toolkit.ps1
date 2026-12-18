# =============================================================================
#  TorkeToolkit - Official PowerShell Bootstrapper
#  Usage: irm https://torketoolkit.com/toolkit.ps1 | iex
#  Source: https://torketoolkit.com
# =============================================================================

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor 3072
} catch {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}

try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
} catch {}

# --- Unicode & Accent Helpers (Pure ASCII source to prevent PS 5.1 irm mojibake) ---
$cDot   = [char]0x25CF   # solid circle
$cMid   = [char]0x00B7   # middle dot
$cFull  = [char]0x2588   # solid block
$cEmpty = [char]0x2591   # light shade block
$cTL    = [char]0x250C   # top-left corner
$cTR    = [char]0x2510   # top-right corner
$cBL    = [char]0x2514   # bottom-left corner
$cBR    = [char]0x2518   # bottom-right corner
$cH     = [char]0x2500   # horizontal line
$cV     = [char]0x2502   # vertical line
$cOk    = [char]0x221A   # check mark (safe in Consolas/Cascadia/conhost)

$a_ac = [char]0x00E1     # a acute
$e_ac = [char]0x00E9     # e acute
$i_ac = [char]0x00ED     # i acute
$o_ac = [char]0x00F3     # o acute
$u_ac = [char]0x00FA     # u acute

$origTitle = $null
try { $origTitle = $Host.UI.RawUI.WindowTitle } catch {}

function Write-TorkeBanner {
    $w = 64
    $bar = ([string]$cH) * $w
    Write-Host ""
    Write-Host ("  " + $cTL + $bar + $cTR) -ForegroundColor DarkCyan
    Write-Host ("  " + $cV + "  ") -NoNewline -ForegroundColor DarkCyan
    Write-Host ($cDot + " ") -NoNewline -ForegroundColor Cyan
    Write-Host ("TORKE PRECISION STUDIO  " + $cMid + "  OFFICIAL BOOTSTRAPPER") -NoNewline -ForegroundColor Gray
    Write-Host ("            " + $cV) -ForegroundColor DarkCyan
    Write-Host ("  " + $cV + (" " * $w) + $cV) -ForegroundColor DarkCyan
    Write-Host ("  " + $cV + "    ") -NoNewline -ForegroundColor DarkCyan
    Write-Host "Torke" -NoNewline -ForegroundColor White
    Write-Host "Toolkit" -NoNewline -ForegroundColor Cyan
    Write-Host "  -  Windows Optimization & Telemetry Suite" -NoNewline -ForegroundColor Gray
    Write-Host ("     " + $cV) -ForegroundColor DarkCyan
    Write-Host ("  " + $cV + "    ") -NoNewline -ForegroundColor DarkCyan
    Write-Host ("torketoolkit.com " + $cMid + " Zero Telemetry " + $cMid + " Native x64") -NoNewline -ForegroundColor DarkGray
    Write-Host ("              " + $cV) -ForegroundColor DarkCyan
    Write-Host ("  " + $cBL + $bar + $cBR) -ForegroundColor DarkCyan
    Write-Host ""
}

function Write-Phase {
    param([int]$Step, [int]$Total, [string]$Text)
    Write-Host ("  [" + $Step + "/" + $Total + "] ") -NoNewline -ForegroundColor Cyan
    Write-Host $Text -ForegroundColor White
}

function Write-OkLine {
    param([string]$Text)
    Write-Host ("        " + $cOk + " ") -NoNewline -ForegroundColor Green
    Write-Host $Text -ForegroundColor Gray
}

function Write-WarnLine {
    param([string]$Text)
    Write-Host "        ! " -NoNewline -ForegroundColor Yellow
    Write-Host $Text -ForegroundColor Yellow
}

function Format-BytesMB {
    param([long]$Bytes)
    return ("{0:N1}" -f ($Bytes / 1MB))
}

function Format-Eta {
    param([double]$Seconds)
    if ($Seconds -lt 0 -or [double]::IsInfinity($Seconds) -or [double]::IsNaN($Seconds)) {
        return "--:--"
    }
    if ($Seconds -gt 3599) { return "59:59+" }
    $ts = [TimeSpan]::FromSeconds([Math]::Ceiling($Seconds))
    return ("{0:00}:{1:00}" -f [int]$ts.TotalMinutes, $ts.Seconds)
}

function Resolve-LatestRelease {
    $result = @{ Url = $null; ExpectedSize = [long]0 }

    # 1) Primary: GitHub Releases API
    try {
        $apiUrl = "https://api.github.com/repos/OptiRoder/TorkeToolkit-Suite/releases/latest"
        $rel = Invoke-RestMethod -Uri $apiUrl -Headers @{
            "User-Agent" = "TorkeToolkit-Bootstrap"
            "Accept"     = "application/vnd.github+json"
        } -TimeoutSec 12
        $asset = $rel.assets | Where-Object { $_.name -match 'portable.*\.exe$' } | Select-Object -First 1
        if ($asset -and $asset.browser_download_url) {
            $result.Url = $asset.browser_download_url
            if ($asset.size) { $result.ExpectedSize = [long]$asset.size }
            return $result
        }
    } catch {}

    # 2) Rate-limit-free fallback: resolve /releases/latest HTTP redirect -> tag
    try {
        $req = [System.Net.HttpWebRequest]::Create("https://github.com/OptiRoder/TorkeToolkit-Suite/releases/latest")
        $req.Method = "HEAD"
        $req.UserAgent = "TorkeToolkit-Bootstrap"
        $req.AllowAutoRedirect = $true
        $req.Timeout = 12000
        $resp = $req.GetResponse()
        $finalUri = $resp.ResponseUri.AbsoluteUri
        $resp.Close()
        if ($finalUri -match '/releases/tag/([^/?#]+)') {
            $tag = $Matches[1]
            $result.Url = "https://github.com/OptiRoder/TorkeToolkit-Suite/releases/download/$tag/TorkeToolkit-Portable-$tag.exe"
            return $result
        }
    } catch {}

    throw ("No se pudo conectar con el servidor oficial de lanzamientos. Verifica tu conexi" + $o_ac + "n a Internet.")
}

function Invoke-LiveDownload {
    param(
        [string]$Url,
        [string]$OutFile,
        [long]$HintTotalBytes = 0
    )

    $maxAttempts = 3
    $attempt = 0
    $lastError = $null

    while ($attempt -lt $maxAttempts) {
        $attempt++
        $resp = $null
        $inStream = $null
        $outStream = $null

        try {
            if ($attempt -gt 1) {
                Write-WarnLine ("Reintentando descarga (intento $attempt de $maxAttempts)...")
                Start-Sleep -Seconds 2
            }

            $req = [System.Net.HttpWebRequest]::Create($Url)
            $req.Method = "GET"
            $req.UserAgent = "TorkeToolkit-Bootstrap"
            $req.AllowAutoRedirect = $true
            $req.Timeout = 20000
            $req.ReadWriteTimeout = 30000

            $resp = $req.GetResponse()
            $totalBytes = [long]$resp.ContentLength
            if ($totalBytes -le 0 -and $HintTotalBytes -gt 0) {
                $totalBytes = $HintTotalBytes
            }

            $inStream = $resp.GetResponseStream()
            $outStream = [System.IO.File]::Create($OutFile)

            $buffer = New-Object byte[] 131072 # 128 KB chunks
            $downloaded = [long]0
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            $lastUiMs = [long]-500
            $spinChars = @('|', '/', '-', '\')
            $spinIdx = 0
            $barWidth = 28

            # Rolling speed sample for smooth MB/s
            $speedWindowStartMs = [long]0
            $speedWindowBytes = [long]0
            $currentSpeedBps = [double]0

            while ($true) {
                $read = $inStream.Read($buffer, 0, $buffer.Length)
                if ($read -le 0) { break }

                $outStream.Write($buffer, 0, $read)
                $downloaded += $read
                $speedWindowBytes += $read

                $nowMs = $sw.ElapsedMilliseconds
                $windowDeltaMs = $nowMs - $speedWindowStartMs
                if ($windowDeltaMs -ge 400) {
                    $instantBps = ($speedWindowBytes * 1000.0) / $windowDeltaMs
                    if ($currentSpeedBps -le 0) {
                        $currentSpeedBps = $instantBps
                    } else {
                        $currentSpeedBps = ($currentSpeedBps * 0.65) + ($instantBps * 0.35)
                    }
                    $speedWindowStartMs = $nowMs
                    $speedWindowBytes = 0
                }

                if (($nowMs - $lastUiMs) -ge 110) {
                    $lastUiMs = $nowMs
                    $spin = $spinChars[$spinIdx % $spinChars.Length]
                    $spinIdx++

                    $avgBps = if ($currentSpeedBps -gt 0) {
                        $currentSpeedBps
                    } elseif ($nowMs -gt 0) {
                        ($downloaded * 1000.0) / $nowMs
                    } else { 0 }

                    $speedMBs = "{0:N1}" -f ($avgBps / 1MB)
                    $dlMB = Format-BytesMB $downloaded

                    if ($totalBytes -gt 0) {
                        $pct = [Math]::Min(100.0, ($downloaded * 100.0) / $totalBytes)
                        $filled = [int][Math]::Floor(($pct / 100.0) * $barWidth)
                        if ($filled -gt $barWidth) { $filled = $barWidth }
                        $bar = (([string]$cFull) * $filled) + (([string]$cEmpty) * ($barWidth - $filled))
                        $totMB = Format-BytesMB $totalBytes
                        $etaSec = if ($avgBps -gt 0) { ($totalBytes - $downloaded) / $avgBps } else { -1 }
                        $etaStr = Format-Eta $etaSec

                        $line = "`r        $spin [$bar] {0,5:N1}%  |  $dlMB / $totMB MB  |  $speedMBs MB/s  |  ETA $etaStr   " -f $pct
                        Write-Host $line -NoNewline -ForegroundColor Cyan
                        try {
                            $Host.UI.RawUI.WindowTitle = ("TorkeToolkit - Descargando {0:N0}% ({1} MB/s)" -f $pct, $speedMBs)
                        } catch {}
                    } else {
                        $line = "`r        $spin Descargando...  $dlMB MB  |  $speedMBs MB/s   "
                        Write-Host $line -NoNewline -ForegroundColor Cyan
                        try {
                            $Host.UI.RawUI.WindowTitle = "TorkeToolkit - Descargando $dlMB MB ($speedMBs MB/s)"
                        } catch {}
                    }
                }
            }

            $outStream.Flush()
            $outStream.Close(); $outStream = $null
            $inStream.Close(); $inStream = $null
            $resp.Close(); $resp = $null
            $sw.Stop()

            $elapsedSec = [Math]::Max(0.1, $sw.Elapsed.TotalSeconds)
            $finalSpeed = "{0:N1}" -f (($downloaded / 1MB) / $elapsedSec)
            $finalMB = Format-BytesMB $downloaded
            $fullBar = ([string]$cFull) * $barWidth

            Write-Host ("`r        " + $cOk + " [$fullBar] 100.0%  |  $finalMB / $finalMB MB  |  $finalSpeed MB/s  |  {0:N1}s        " -f $elapsedSec) -ForegroundColor Green
            try { $Host.UI.RawUI.WindowTitle = "TorkeToolkit - Descarga completada" } catch {}

            return @{ Bytes = $downloaded; ExpectedBytes = $totalBytes }
        } catch {
            $lastError = $_
            Write-Host ""
            if ($outStream) { try { $outStream.Close() } catch {} }
            if ($inStream)  { try { $inStream.Close() } catch {} }
            if ($resp)      { try { $resp.Close() } catch {} }
            if (Test-Path $OutFile) { try { Remove-Item -Force $OutFile -ErrorAction SilentlyContinue } catch {} }
        }
    }

    throw ("Error durante la descarga tras $maxAttempts intentos: " + $lastError.Exception.Message)
}

function Test-ValidPeExecutable {
    param([string]$FilePath)
    if (-not (Test-Path $FilePath)) { return $false }
    $info = Get-Item $FilePath
    if ($info.Length -lt 1MB) { return $false }
    $fs = [System.IO.File]::OpenRead($FilePath)
    try {
        $b0 = $fs.ReadByte()
        $b1 = $fs.ReadByte()
        return ($b0 -eq 0x4D -and $b1 -eq 0x5A) # 'MZ'
    } finally {
        $fs.Close()
    }
}

# =============================================================================
#  Main Execution Flow
# =============================================================================
$partFile = $null

try {
    Write-TorkeBanner

    # Phase 1: Environment check
    Write-Phase 1 4 "Preparando entorno..."
    if (-not [Environment]::Is64BitOperatingSystem) {
        throw "TorkeToolkit requiere Windows 10/11 de 64 bits (x64)."
    }

    $destDir = Join-Path $env:TEMP "TorkeToolkit"
    if (-not (Test-Path $destDir)) {
        New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    }

    $targetExe = Join-Path $destDir "TorkeToolkit.exe"
    if (Test-Path $targetExe) {
        try {
            $fsTest = [System.IO.File]::Open($targetExe, 'Open', 'ReadWrite', 'None')
            $fsTest.Close()
        } catch {
            # If an instance is already running from this exact path, use a clean sibling name
            $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
            $targetExe = Join-Path $destDir ("TorkeToolkit-$stamp.exe")
        }
    }
    $partFile = "$targetExe.part"
    Write-OkLine "Sistema x64 verificado y directorio temporal listo."

    # Phase 2: Resolve official release
    Write-Phase 2 4 "Conectando con el servidor oficial..."
    $release = Resolve-LatestRelease
    if ($release.ExpectedSize -gt 0) {
        $sizeText = Format-BytesMB $release.ExpectedSize
        Write-OkLine ("Paquete oficial localizado ($sizeText MB).")
    } else {
        Write-OkLine "Paquete oficial localizado."
    }

    # Phase 3: Download with live progress
    Write-Phase 3 4 ("Descargando " + $u_ac + "ltima edici" + $o_ac + "n portable (no cierres esta ventana)...")
    $dlStats = Invoke-LiveDownload -Url $release.Url -OutFile $partFile -HintTotalBytes $release.ExpectedSize

    # Phase 4: Verify integrity & launch
    Write-Phase 4 4 "Verificando integridad e iniciando TorkeToolkit..."
    if ($dlStats.ExpectedBytes -gt 0 -and $dlStats.Bytes -ne $dlStats.ExpectedBytes) {
        throw ("La descarga qued" + $o_ac + " incompleta ($($dlStats.Bytes) de $($dlStats.ExpectedBytes) bytes).")
    }
    if (-not (Test-ValidPeExecutable -FilePath $partFile)) {
        throw ("El archivo descargado no es un ejecutable v" + $a_ac + "lido de Windows.")
    }

    if (Test-Path $targetExe) {
        Remove-Item -Force $targetExe -ErrorAction SilentlyContinue
    }
    Move-Item -Force -Path $partFile -Destination $targetExe
    $partFile = $null
    Write-OkLine "Integridad PE/x64 verificada correctamente."

    try {
        Start-Process -FilePath $targetExe
        Write-Host ""
        Write-Host ("  " + $cOk + " TorkeToolkit se est" + $a_ac + " iniciando. Acepta el aviso de Administrador si aparece.") -ForegroundColor Green
        Write-Host "    Puedes cerrar esta ventana cuando quieras." -ForegroundColor DarkGray
        Write-Host ""
    } catch {
        if ($_.Exception.NativeErrorCode -eq 1223 -or $_.Exception.Message -match 'canceled by the user|cancelada por el usuario') {
            Write-WarnLine "Inicio cancelado en el aviso de Administrador (UAC)."
            Write-Host ("        Ejecutable guardado en: $targetExe") -ForegroundColor DarkGray
            Write-Host ""
        } else {
            throw
        }
    }
} catch {
    Write-Host ""
    Write-Host "  [ERROR] No se pudo completar la instalaci$($o_ac)n." -ForegroundColor Red
    Write-Host ("          " + $_.Exception.Message) -ForegroundColor DarkRed
    Write-Host "          Descarga directa disponible en: https://torketoolkit.com" -ForegroundColor Yellow
    Write-Host ""
    if ($partFile -and (Test-Path $partFile)) {
        Remove-Item -Force $partFile -ErrorAction SilentlyContinue
    }
} finally {
    if ($null -ne $origTitle) {
        try { $Host.UI.RawUI.WindowTitle = $origTitle } catch {}
    }
}
