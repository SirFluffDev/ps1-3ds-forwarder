$ErrorActionPreference='Stop'
$Root=(Resolve-Path $PSScriptRoot).Path
[Console]::OutputEncoding=New-Object System.Text.UTF8Encoding($false)
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;

public class ConsoleWindowHandle {
    [DllImport("kernel32.dll")]
    public static extern IntPtr GetConsoleWindow();
}
'@
$Host.UI.RawUI.WindowTitle='Windows PlayStation Forwarder'

function Write-TitleRow {
    param([string]$Line)
    $buffer=''
    $activeForeground=''
    foreach ($character in $Line.ToCharArray()) {
        $foreground='White'
        if ($character -eq '░' -or $character -eq '▒' -or $character -eq '▓') {
            $foreground='Cyan'
        }
        elseif ($character -eq '█' -or $character -eq '▀' -or $character -eq '▄') {
            $foreground='Blue'
        }
        elseif ([char]::IsWhiteSpace($character)) {
            $foreground='DarkGray'
        }
        if ($activeForeground -and $foreground -ne $activeForeground) {
            Write-Host -NoNewline $buffer -ForegroundColor $activeForeground
            $buffer=''
        }
        $buffer+=$character
        $activeForeground=$foreground
    }
    if ($buffer) { Write-Host -NoNewline $buffer -ForegroundColor $activeForeground }
    Write-Host ''
}
function Show-Title {
    Clear-Host
    $title=@(
'▄▄▄  ▓█     ▄▄▄▄ ▄▄ ▄▄  ▄▄▄▄ ▓█▄    ▄▄▄▄ ▓█▄   ▄▄  ▄▄▄  ▄▄▄▄       ▄▄ ▄▄▄▄     ▓█  ▄▄▄   ▄▄▄  ▓█▄    ▄▄▄  ▄▄▄▄',
'░█ ░█ ░█    ░█ ░█ ░█ ░█ ░█ ▀▀ ░█ ▄▄ ░█ ░█ ░█ ▄▄ ▄▄ ░█ ░█ ░█ ░█      ▄▄ ░█ ░█    ░█ ░█ ░█ ░█ ░█ ░█ ▄▄ ░█ ░█ ░█ ░█',
'▒█ ░█ ▒█    ▒█ ░█ ▒█ ░█  ▀▀░▄ ▒█ ░█ ▒█ ░█ ▒█ ░█ ▒█ ▒█ ░█ ▒█ ░█      ▒█ ▒█ ░█    ▒█ ▒█▀▀▀ ▒█ ▀▀ ▒█ ░█ ▒█ ░█ ▒█ ▀▀',
'▓▓ ▓░ ▓▓ ░█ ▓▓ ▓░ ▀▀▀░█ ░█ ▓░ ▓▓ ▓░ ▓▓ ▓░ ▓▓ ▓░ ▓▓ ▓▓ ▓░ ▓▓ ▓░      ▓▓ ▓▓ ▓░ ░█ ▓▓ ▓▓ ░█ ▓▓ ░█ ▓▓ ▓░ ▓▓ ▓░ ▓▓',
'▒█▀▀  ▀▀▀▀▀  ▀▀▀▀ ░█ ▓░ ▀▀▀▀  ▀▀▀▀   ▀▀▀▀ ▀▀▀▀  ▀▀  ▀▀▀  ▀▀ ▀▀      ▀▀ ▀▀ ▀▀ ▀▀▀▀▀  ▀▀▀▀  ▀▀▀  ▀▀▀▀   ▀▀▀  ▀▀',
'▀▀                 ▀▀▀▀'
    )

    $width = 160
    try { $width = $Host.UI.RawUI.WindowSize.Width } catch { }

    $maxLen = ($title | ForEach-Object { $_.Length } | Measure-Object -Maximum).Maximum
    $leftPadding = [Math]::Max(0, [int](($width - $maxLen) / 2))

    foreach ($line in $title) {
        Write-Host -NoNewline (' ' * $leftPadding)
        Write-TitleRow ($line.PadRight($maxLen))
    }

    Write-Host ''
}
function Write-UiSection {
    param([string]$Text)
    Write-Host ''
    Write-Host ("  ────────//  {0}  //────────" -f $Text) -ForegroundColor DarkCyan
}
function Write-UiMessage {
    param([string]$Icon,[string]$Title,[string]$Message,[ConsoleColor]$Color=[ConsoleColor]::Gray)
    Write-Host ''
    Write-Host ("  [ {0} ] :: {1}" -f $Icon,$Title) -ForegroundColor $Color
    Write-Host ("  └─ {0}" -f $Message) -ForegroundColor Gray
}
function Show-GameMetadata {
    param([string]$ShortName,[string]$LongName,[string]$Publisher,[string]$TitleId,[string]$ProductCode)
    Write-Host ''
    Write-Host '       〢 作品情報  ──────── 影' -ForegroundColor DarkCyan
    Write-Host ''
    Write-Host ("       ├─ 01  TITLE              :: {0}" -f $ShortName) -ForegroundColor Gray
    Write-Host ("       ├─ 02  FULL NAME          :: {0}" -f $LongName) -ForegroundColor Gray
    Write-Host ("       └─ 03  DEVELOPER          :: {0}" -f $Publisher) -ForegroundColor Gray
    Write-Host ''
    Write-Host '       ────────── ◈ ──────────' -ForegroundColor DarkCyan
    Write-Host ''
    Write-Host '  ────────//  AUTO-GENERATED IDENTIFIERS  //────────' -ForegroundColor DarkCyan
    Write-Host ''
    Write-Host ("  ◇ TITLE ID       :: {0}" -f $TitleId) -ForegroundColor Gray
    Write-Host ("  ◇ PRODUCT CODE   :: {0}" -f $ProductCode) -ForegroundColor Gray
}
function Pause-Menu {
    Write-Host ''
    Write-Host '  [ ENTER ] :: Return to menu' -ForegroundColor DarkGray
    while ($true) {
        $key=[Console]::ReadKey($true)
        if ($key.Key -eq [ConsoleKey]::Enter) { break }
    }
}
function Require-Path {
    param([string[]]$Candidates,[string]$Label)
    foreach ($item in $Candidates) {
        if (Test-Path -LiteralPath $item) { return (Resolve-Path -LiteralPath $item).Path }
    }
    throw "Could not find $Label."
}
function Get-RelativeLabel {
    param([string]$Path)
    $prefix=$Root
    if ($prefix[-1] -ne [IO.Path]::DirectorySeparatorChar) { $prefix += [IO.Path]::DirectorySeparatorChar }
    if ($Path.StartsWith($prefix,[System.StringComparison]::OrdinalIgnoreCase)) { return $Path.Substring($prefix.Length) }
    return $Path
}
function Get-VersionText {
    $header=Join-Path $Root 'apps\breadbox\version.h'
    $text=[System.IO.File]::ReadAllText($header)
    $match=[regex]::Match($text,'#define\s+BB_VERSION\s+"([^"]+)"')
    if (-not $match.Success) { throw 'Could not read BB_VERSION.' }
    return $match.Groups[1].Value
}
function Get-VersionCode {
    $parts=(Get-VersionText).Split('.')
    if ($parts.Count -ne 3) { throw 'Invalid BB_VERSION format.' }
    $major=[int]$parts[0]
    $minor=[int]$parts[1]
    $patch=[int]$parts[2]
    if ($minor -gt 15 -or $patch -gt 63) { throw 'BB_VERSION is outside the supported range.' }
    return ((16 + 16 * $major + $minor) * 1024 + $patch * 16 + 15)
}
function Align64 {
    param([uint32]$Value)
    return [uint32](([uint64]$Value + 63) / 64 * 64)
}
function Read-U32BE {
    param([byte[]]$Data,[int]$Offset)
    $slice=New-Object byte[] 4
    [Array]::Copy($Data,$Offset,$slice,0,4)
    [array]::Reverse($slice)
    return [BitConverter]::ToUInt32($slice,0)
}
function Read-U16BE {
    param([byte[]]$Data,[int]$Offset)
    $slice=New-Object byte[] 2
    [Array]::Copy($Data,$Offset,$slice,0,2)
    [array]::Reverse($slice)
    return [BitConverter]::ToUInt16($slice,0)
}
function Test-CiaFile {
    param([string]$Path)
    $stream=[System.IO.File]::OpenRead($Path)
    try {
        if ($stream.Length -lt 0x2040) { throw 'The CIA file is too small or incomplete.' }
        $reader=New-Object System.IO.BinaryReader($stream)
        $headerSize=$reader.ReadUInt32()
        $contentType=$reader.ReadUInt16()
        $version=$reader.ReadUInt16()
        $certSize=$reader.ReadUInt32()
        $ticketSize=$reader.ReadUInt32()
        $tmdSize=$reader.ReadUInt32()
        $metaSize=$reader.ReadUInt32()
        $contentSize=$reader.ReadUInt64()
        if ($headerSize -lt 0x2020 -or $headerSize -gt 0x10000) { throw 'Invalid CIA header size.' }
        if ($contentType -ne 0 -or $version -ne 0) { throw 'Unsupported CIA header.' }
        if ($tmdSize -eq 0) { throw 'The CIA does not contain a TMD.' }
        if ($metaSize -gt $stream.Length) { throw 'The CIA meta section size is invalid.' }
        $tmdOffset=[long]([Math]::Ceiling($headerSize/64.0)*64)+[long]([Math]::Ceiling($certSize/64.0)*64)+[long]([Math]::Ceiling($ticketSize/64.0)*64)
        if (($tmdOffset+$tmdSize) -gt $stream.Length) { throw 'The TMD extends beyond the CIA file.' }
        if ($contentSize -eq 0) { throw 'The CIA contentSize field is zero. Makerom did not package the executable. Check the Makerom log and the RSF RomFs RootPath.' }
        return $true
    } finally {
        $stream.Dispose()
    }
}
function Get-DefaultBrowseDirectory {
    $downloads=Join-Path $env:USERPROFILE 'Downloads'
    if (Test-Path -LiteralPath $downloads -PathType Container) { return $downloads }
    return $Root
}
function Select-File {
    param([string]$Title,[string]$Filter,[string]$InitialDirectory)
    $dialog=New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Title=$Title
    $dialog.Filter=$Filter
    $dialog.Multiselect=$false
    $dialog.CheckFileExists=$true
    $dialog.RestoreDirectory=$true
    if (-not (Test-Path -LiteralPath $InitialDirectory -PathType Container)) { $InitialDirectory=Get-DefaultBrowseDirectory }
    if (Test-Path -LiteralPath $InitialDirectory -PathType Container) { $dialog.InitialDirectory=$InitialDirectory }
    $consoleHandle=[ConsoleWindowHandle]::GetConsoleWindow()
    if ($consoleHandle -ne [IntPtr]::Zero) {
      $owner=New-Object System.Windows.Forms.NativeWindow
      $owner.AssignHandle($consoleHandle)
       try {
        $result=$dialog.ShowDialog($owner)
        } finally {
         $owner.ReleaseHandle()
        }
      } else {
     $result=$dialog.ShowDialog()
    }
    if ($result -ne [System.Windows.Forms.DialogResult]::OK) { throw 'Selection cancelled. No CIA was created.' }
    return $dialog.FileName
}
function Read-NonEmpty {
    param([string]$Prompt,[string]$DefaultValue,[int]$MaxLength)
    while ($true) {
        Write-Host ''
        $symbol='◇'
        if ($Prompt -eq 'Full application name') { $symbol='◆' }
        elseif ($Prompt -eq 'Developer or publisher') { $symbol='✦' }
        $value=Read-Host ("  {0} {1} [{2}]" -f $symbol,$Prompt,$DefaultValue)
        if ([string]::IsNullOrWhiteSpace($value)) { $value=$DefaultValue }
        $value=$value.Trim()
        if ($Prompt -eq 'Full application name') {
        $value=$value.Replace('\n',"`n").Replace('\r','')
        }
        if ($value.Length -gt 0 -and $value.Length -le $MaxLength) { return $value }
        Write-UiMessage '!' 'WARNING' ("Enter between 1 and {0} characters." -f $MaxLength) Yellow
    }
}
function Convert-Base36ToHex {
    param([string]$Code)
    $alphabet='0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ'
    [long]$value=0
    foreach ($character in $Code.ToUpperInvariant().ToCharArray()) {
        $digit=$alphabet.IndexOf([string]$character)
        if ($digit -lt 0) { throw 'The ID can contain letters and numbers only.' }
        $value=($value*36)+$digit
    }
    $value=$value % 0xFFFFF
    if ($value -eq 0) { $value=1 }
    return $value.ToString('X5')
}

function New-RandomTitleHex {
    $bytes=New-Object byte[] 4
    $rng=[System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    $value=[BitConverter]::ToUInt32($bytes,0) -band 0xFFFFF
    if ($value -eq 0) { $value=1 }
    return $value.ToString('X5')
}
function New-RandomProductSuffix {
    $alphabet='0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ'
    $bytes=New-Object byte[] 4
    $rng=[System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    $value=''
    foreach ($byte in $bytes) { $value += $alphabet[([int]$byte % $alphabet.Length)] }
    return $value
}
function Get-SafeFileName {
    param([string]$Value)
    $invalid=[IO.Path]::GetInvalidFileNameChars()
    $result=$Value
    $result=$result.Replace(':','')
    foreach ($character in $invalid) { $result=$result.Replace([string]$character,'_') }
    $result=$result.Trim().TrimEnd('.')
    if ([string]::IsNullOrWhiteSpace($result)) { return 'BreadBox' }
    return $result
}
function Prepare-Png {
    param([string]$Source,[string]$Destination,[int]$Width,[int]$Height,[string]$Label)
    $image=[System.Drawing.Image]::FromFile($Source)
    try {
        Write-UiMessage '影' 'INFORMATION' ("{0} selected: {1} ({2} x {3})" -f $Label,[IO.Path]::GetFileName($Source),$image.Width,$image.Height) Cyan
        Write-Host ("  └─ Required size: {0} x {1} px." -f $Width,$Height) -ForegroundColor DarkGray
        $bitmap=New-Object System.Drawing.Bitmap($Width,$Height,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            $graphics=[System.Drawing.Graphics]::FromImage($bitmap)
            try {
                $graphics.Clear([System.Drawing.Color]::Transparent)
                $graphics.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $graphics.SmoothingMode=[System.Drawing.Drawing2D.SmoothingMode]::HighQuality
                $graphics.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $targetRatio=$Width/$Height
                $sourceRatio=$image.Width/$image.Height
                if ($sourceRatio -gt $targetRatio) {
                    $cropWidth=[int][Math]::Round($image.Height*$targetRatio)
                    $sourceRect=New-Object System.Drawing.Rectangle([int](($image.Width-$cropWidth)/2),0,$cropWidth,$image.Height)
                } else {
                    $cropHeight=[int][Math]::Round($image.Width/$targetRatio)
                    $sourceRect=New-Object System.Drawing.Rectangle(0,[int](($image.Height-$cropHeight)/2),$image.Width,$cropHeight)
                }
                $destinationRect=New-Object System.Drawing.Rectangle(0,0,$Width,$Height)
                $graphics.DrawImage($image,$destinationRect,$sourceRect,[System.Drawing.GraphicsUnit]::Pixel)
            } finally {
                $graphics.Dispose()
            }
            $bitmap.Save($Destination,[System.Drawing.Imaging.ImageFormat]::Png)
        } finally {
            $bitmap.Dispose()
        }
    } finally {
        $image.Dispose()
    }
    Write-UiMessage '+' 'OPERATION COMPLETE' ("{0} prepared: {1} x {2} px." -f $Label,$Width,$Height) Green
}
function Get-WavDuration {
    param([string]$Path)
    $stream=[System.IO.File]::OpenRead($Path)
    try {
        $reader=New-Object System.IO.BinaryReader($stream)
        if ([Text.Encoding]::ASCII.GetString($reader.ReadBytes(4)) -ne 'RIFF') { throw 'The selected file is not a valid WAV RIFF file.' }
        $null=$reader.ReadUInt32()
        if ([Text.Encoding]::ASCII.GetString($reader.ReadBytes(4)) -ne 'WAVE') { throw 'The selected file does not contain WAV audio.' }
        [long]$byteRate=0
        [long]$dataSize=0
        while ($stream.Position+8 -le $stream.Length) {
            $chunkId=[Text.Encoding]::ASCII.GetString($reader.ReadBytes(4))
            $chunkSize=$reader.ReadUInt32()
            $chunkStart=$stream.Position
            if ($chunkId -eq 'fmt ') {
                if ($chunkSize -lt 16) { throw 'Incomplete WAV header.' }
                $null=$reader.ReadUInt16()
                $null=$reader.ReadUInt16()
                $null=$reader.ReadUInt32()
                $byteRate=$reader.ReadUInt32()
            } elseif ($chunkId -eq 'data') {
                $dataSize=$chunkSize
            }
            $next=$chunkStart+[long]$chunkSize+($chunkSize%2)
            if ($next -gt $stream.Length) { break }
            $stream.Position=$next
        }
        if ($byteRate -le 0 -or $dataSize -le 0) { throw 'Could not calculate WAV duration.' }
        return ($dataSize/[double]$byteRate)
    } finally {
        $stream.Dispose()
    }
}
function Invoke-Tool {
    param([string]$File,[string[]]$Arguments,[string]$LogFile)
    $toolOutput=& $File @Arguments 2>&1
    $exitCode=$LASTEXITCODE
    foreach ($entry in $toolOutput) {
        $line=[string]$entry
        Add-Content -LiteralPath $LogFile -Value $line
        if ($line -match '^Created (SMDH|banner) "(.+)"\.?$') {
            Write-UiMessage '+' 'OPERATION COMPLETE' $line Green
        }
        else {
            Write-Host $line
        }
    }
    if ($exitCode -ne 0) { throw "$([System.IO.Path]::GetFileName($File)) exited with code $exitCode." }
}
function New-CustomRsf {
    param([string]$Source,[string]$Destination,[string]$LongName,[string]$ProductCode,[string]$UniqueHex,[string]$RomFsRoot)
    if ($UniqueHex -notmatch '^[0-9A-Fa-f]{5}$') { throw 'RSF UniqueId must contain exactly five hexadecimal characters.' }
    if ($ProductCode -notmatch '^PS1-P-[A-Z0-9]{4}$') { throw 'ProductCode must use [PS1]-P- followed by four alphanumeric characters.' }
    $content=[System.IO.File]::ReadAllText($Source)
    $lines=New-Object 'System.Collections.Generic.List[string]'
    $rootFound=$false
    foreach ($line in ($content -split "`r?`n")) {
        if ($line -match '^(\s*Title\s*:\s*).*$') {
            $yamlTitle=$LongName.Replace('\','\\').Replace('"','\"').Replace("`r",'').Replace("`n",'\n')
            $line=$Matches[1]+'"' + $yamlTitle + '"'
        } elseif ($line -match '^(\s*ProductCode\s*:\s*).*$') {
            $line=$Matches[1]+$ProductCode
        } elseif ($line -match '^(\s*UniqueId\s*:\s*).*$') {
            $line=$Matches[1]+'0x'+$UniqueHex
        } elseif ($line -match '^(\s*RootPath\s*:\s*).*$') {
            $line=$Matches[1]+($RomFsRoot -replace '\\','/')
            $rootFound=$true
        }
        $lines.Add($line)
    }
    if (-not $rootFound) { throw 'The RSF file has no RomFs RootPath entry.' }
    $result=[string]::Join("`n",$lines)
    [System.IO.File]::WriteAllText($Destination,$result,(New-Object System.Text.UTF8Encoding($false)))
    $check=[System.IO.File]::ReadAllText($Destination)
    if ($check -notmatch [regex]::Escape(($RomFsRoot -replace '\\','/'))) { throw 'The generated RSF does not point to the staged ROMFS.' }
    if ($check -notmatch ('(?m)^\s*UniqueId\s*:\s*0x' + [regex]::Escape($UniqueHex) + '\s*$')) { throw 'The generated RSF UniqueId is invalid.' }
    if ($check -notmatch ('(?m)^\s*ProductCode\s*:\s*' + [regex]::Escape($ProductCode) + '\s*$')) { throw 'The generated RSF ProductCode is invalid.' }
}
function Get-GameDestinationName {
    param([string]$Source,[string]$StageDirectory,[hashtable]$SourceMap)
    $full=[IO.Path]::GetFullPath($Source)
    if ($SourceMap.ContainsKey($full)) { return $SourceMap[$full] }
    $base=[IO.Path]::GetFileName($full)
    $stem=[IO.Path]::GetFileNameWithoutExtension($base)
    $ext=[IO.Path]::GetExtension($base)
    $candidate=$base
    $index=2
    while ((Test-Path -LiteralPath (Join-Path $StageDirectory $candidate)) -or ($SourceMap.Values -contains $candidate)) {
        $candidate="$stem ($index)$ext"
        $index++
    }
    $SourceMap[$full]=$candidate
    return $candidate
}
function Add-GameFile {
    param([string]$Source,[string]$StageDirectory,[hashtable]$SourceMap,[hashtable]$Visiting)
    $full=[IO.Path]::GetFullPath($Source)
    if ($Visiting.ContainsKey($full)) { throw "A circular playlist or cue reference was found: $full" }
    if ($SourceMap.ContainsKey($full)) { return $SourceMap[$full] }
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { throw "A referenced game file was not found: $full" }
    $Visiting[$full]=$true
    $destinationName=Get-GameDestinationName $full $StageDirectory $SourceMap
    $destination=Join-Path $StageDirectory $destinationName
    $extension=[IO.Path]::GetExtension($full).ToLowerInvariant()
    if ($extension -eq '.m3u') {
        $lines=[IO.File]::ReadAllLines($full)
        $outputLines=New-Object 'System.Collections.Generic.List[string]'
        foreach ($line in $lines) {
            $trimmed=$line.Trim()
            if (-not $trimmed -or $trimmed.StartsWith('#')) {
                $outputLines.Add($line)
                continue
            }
            $bar=$trimmed.IndexOf('|')
            $label=''
            $entry=$trimmed
            if ($bar -ge 0) {
                $entry=$trimmed.Substring(0,$bar).Trim()
                $label=$trimmed.Substring($bar)
            }
            $entry=$entry.Replace('/',[IO.Path]::DirectorySeparatorChar).Replace('\',[IO.Path]::DirectorySeparatorChar)
            $referenced=Join-Path (Split-Path -Parent $full) $entry
            $stagedName=Add-GameFile $referenced $StageDirectory $SourceMap $Visiting
            $outputLines.Add($stagedName+$label)
        }
        [IO.File]::WriteAllLines($destination,$outputLines.ToArray(),(New-Object System.Text.UTF8Encoding($false)))
    } elseif ($extension -eq '.cue') {
        $lines=[IO.File]::ReadAllLines($full)
        for ($i=0;$i -lt $lines.Length;$i++) {
            if ($lines[$i] -match '^\s*FILE\s+(?:"([^"]+)"|(\S+))(.*)$') {
                $entry=$Matches[1]
                if (-not $entry) { $entry=$Matches[2] }
                $tail=$Matches[3]
                $entry=$entry.Replace('/',[IO.Path]::DirectorySeparatorChar).Replace('\',[IO.Path]::DirectorySeparatorChar)
                $referenced=Join-Path (Split-Path -Parent $full) $entry
                $stagedName=Add-GameFile $referenced $StageDirectory $SourceMap $Visiting
                $lines[$i]='FILE "'+$stagedName+'"'+$tail
            }
        }
        [IO.File]::WriteAllLines($destination,$lines,(New-Object System.Text.UTF8Encoding($false)))
    } else {
        Copy-Item -LiteralPath $full -Destination $destination -Force
    }
    $Visiting.Remove($full)
    return $destinationName
}
function Prepare-GameRomFs {
    param([string]$GameSource,[string]$TemporaryDirectory)
    $sourceRomFs=Join-Path $Root 'assets\romfs'
    if (-not (Test-Path -LiteralPath $sourceRomFs -PathType Container)) { throw 'The BreadBox ROMFS source directory is missing.' }
    $stagedRomFs=Join-Path $TemporaryDirectory 'romfs'
    New-Item -ItemType Directory -Path $stagedRomFs -Force | Out-Null
    Copy-Item -Path (Join-Path $sourceRomFs '*') -Destination $stagedRomFs -Recurse -Force
    $gameDirectory=Join-Path $stagedRomFs 'ps1\games'
    New-Item -ItemType Directory -Path $gameDirectory -Force | Out-Null
    $sourceMap=@{}
    $visiting=@{}
    $mainName=Add-GameFile $GameSource $gameDirectory $sourceMap $visiting
    $manifest=Join-Path $stagedRomFs 'ps1\startup.txt'
    [IO.File]::WriteAllText($manifest,("games/"+$mainName),(New-Object System.Text.UTF8Encoding($false)))
    $gameFiles=@(Get-ChildItem -LiteralPath $gameDirectory -File -Recurse)
    $totalBytes=($gameFiles | Measure-Object -Property Length -Sum).Sum
    if (-not $totalBytes) { throw 'No game data was staged into the ROMFS.' }
    Write-Host ("Game staged: {0} file(s), {1:N2} MB" -f $gameFiles.Count,($totalBytes/1MB)) -ForegroundColor Green
    return ($stagedRomFs -replace '\\','/')
}
function Check-Environment {
    $paths=@(
        (Join-Path $Root 'resources\makerom.exe'),
        (Join-Path $Root 'resources\bannertool.exe'),
        (Join-Path $Root 'apps\breadbox\app.rsf'),
        (Join-Path $Root 'assets\romfs'),
        (Join-Path $Root 'build\3ds\BreadBox.elf'),
        (Join-Path $Root 'apps\breadbox\icon.png'),
        (Join-Path $Root 'apps\breadbox\banner.png'),
        (Join-Path $Root 'apps\breadbox\banner.wav')
    )
    Write-UiSection 'ENVIRONMENT CHECK'
    foreach ($path in $paths) {
        if (Test-Path -LiteralPath $path) { Write-Host ("  ◇ OK            :: {0}" -f (Get-RelativeLabel $path)) -ForegroundColor Green }
        else { Write-Host ("  × MISSING       :: {0}" -f (Get-RelativeLabel $path)) -ForegroundColor Red }
    }
    Write-UiSection 'VERSION DETAILS'
    Write-Host ("  ◇ BreadBox version :: {0}" -f (Get-VersionText)) -ForegroundColor Gray
    Write-Host ("  ◇ Title version    :: {0}" -f (Get-VersionCode)) -ForegroundColor Gray
    Write-Host '  ◇ Required icon    :: 48 x 48 px PNG' -ForegroundColor Gray
    Write-Host '  ◇ Required banner  :: 256 x 128 px PNG' -ForegroundColor Gray
    Write-Host '  ◇ Required audio   :: WAV 2.9 seconds maximum' -ForegroundColor Gray
}
function Build-Package {
    $elf=Require-Path @((Join-Path $Root 'build\3ds\BreadBox.elf'),(Join-Path $Root 'artifacts\BreadBox.elf')) 'BreadBox.elf'
    $rsf=Require-Path @((Join-Path $Root 'apps\breadbox\app.rsf')) 'app.rsf'
    $makerom=Require-Path @((Join-Path $Root 'resources\makerom.exe')) 'makerom.exe'
    $bannertool=Require-Path @((Join-Path $Root 'resources\bannertool.exe')) 'bannertool.exe'
    $shortName=Read-NonEmpty 'Short title name' 'RESIDENT EVIL' 64
    $longName=Read-NonEmpty 'Full application name' 'RESIDENT EVIL: Director''s Cut' 128
    $publisher=Read-NonEmpty 'Developer or publisher' 'CAPCOM' 64
    $uniqueHex=New-RandomTitleHex
    if ($uniqueHex -notmatch '^[0-9A-F]{5}$') { throw 'Generated Title ID fragment is not exactly five hexadecimal characters.' }
    $productSuffix=New-RandomProductSuffix
    if ($productSuffix -notmatch '^[A-Z0-9]{4}$') { throw 'Generated Product Code suffix is invalid.' }
    $productCode="PS1-P-$productSuffix"
    $titleId="000400000" + $uniqueHex + "00"
    if ($titleId -notmatch '^000400000[0-9A-F]{5}00$') { throw 'Generated Title ID is not in the required 5-hex-digit format.' }
    Show-GameMetadata $shortName $longName $publisher $titleId $productCode
    Write-UiSection 'STEP 1 OF 4 :: SELECT PLAYSTATION GAME'
    Write-Host '  ◇ Supported      :: M3U, CHD, PBP, CUE, ISO, IMG, MDF and BIN' -ForegroundColor Gray
    Write-Host '  ◇ Playlist mode  :: M3U includes every referenced disc and track file' -ForegroundColor Gray
    $gameSource=Select-File 'Select your game file' 'PlayStation games (*.m3u;*.chd;*.pbp;*.cue;*.iso;*.img;*.mdf;*.bin)|*.m3u;*.chd;*.pbp;*.cue;*.iso;*.img;*.mdf;*.bin|All files (*.*)|*.*' (Get-DefaultBrowseDirectory)
    Write-UiSection 'STEP 2 OF 4 :: SELECT TITLE ARTWORK'
    Write-Host '  ◇ Images are center-cropped and resized automatically.' -ForegroundColor Gray
    $browse=Get-DefaultBrowseDirectory
    $iconSource=Select-File 'Select icon image' 'PNG image (*.png)|*.png' $browse
    $bannerSource=Select-File 'Select banner image' 'PNG image (*.png)|*.png' $browse
    Write-UiSection 'STEP 3 OF 4 :: SELECT BANNER AUDIO'
    $soundSource=Select-File 'Select banner sound | It must be shorter than 3 seconds (e.g. 2.9 seconds)' 'WAV audio (*.wav)|*.wav' $browse
    $duration=Get-WavDuration $soundSource
    if ($duration -gt 2.9) { throw ('The WAV is {0:N2} seconds long. Please trim it to 2.9 seconds or less, then select it again.' -f $duration) }
    Write-UiMessage '+' 'OPERATION COMPLETE' ("Audio validated: {0:N2} seconds." -f $duration) Green
    $version=Get-VersionCode
    $safeName=Get-SafeFileName $longName
    $output=Join-Path $Root 'output'
    $logs=Join-Path $Root 'logs'
    New-Item -ItemType Directory -Path $output -Force | Out-Null
    New-Item -ItemType Directory -Path $logs -Force | Out-Null
    $stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
    $log=Join-Path $logs "pack-$stamp.log"
    $temp=Join-Path $Root "_portable_tmp"
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
    New-Item -ItemType Directory -Path $temp | Out-Null
    $preparedIcon=Join-Path $temp 'icon.png'
    $preparedBanner=Join-Path $temp 'banner.png'
    $preparedSound=Join-Path $temp 'banner.wav'
    $iconIcn=Join-Path $temp 'icon.icn'
    $bannerBnr=Join-Path $temp 'banner.bnr'
    $customRsf=Join-Path $temp 'app-custom.rsf'
    $ciaOut=Join-Path $output "$safeName.cia"
    if (Test-Path -LiteralPath $ciaOut) { Remove-Item -LiteralPath $ciaOut -Force }
    "BreadBox Portable" | Set-Content -LiteralPath $log -Encoding UTF8
    "Short name: $shortName" | Add-Content -LiteralPath $log -Encoding UTF8
    "Long name: $longName" | Add-Content -LiteralPath $log -Encoding UTF8
    "Game source: $gameSource" | Add-Content -LiteralPath $log -Encoding UTF8
    "Publisher: $publisher" | Add-Content -LiteralPath $log -Encoding UTF8
    "RSF UniqueId: 0x$uniqueHex" | Add-Content -LiteralPath $log -Encoding UTF8
    "Product code: $productCode" | Add-Content -LiteralPath $log -Encoding UTF8
    "Version code: $version" | Add-Content -LiteralPath $log -Encoding UTF8
    try {
        Write-Host ''
        Prepare-Png $iconSource $preparedIcon 48 48 'Icon'
        Prepare-Png $bannerSource $preparedBanner 256 128 'Banner'
        Copy-Item -LiteralPath $soundSource -Destination $preparedSound -Force
        $romFsRoot=Prepare-GameRomFs $gameSource $temp
        $stagedRomFs=[System.IO.Path]::GetFullPath($romFsRoot.Replace('/','\'))
        if (-not (Test-Path -LiteralPath $stagedRomFs -PathType Container)) { throw 'The staged ROMFS directory was not created.' }
        $romFsFiles=@(Get-ChildItem -LiteralPath $stagedRomFs -File -Recurse)
        if ($romFsFiles.Count -eq 0) { throw 'The staged ROMFS contains no files.' }
        $romFsBytes=($romFsFiles | Measure-Object -Property Length -Sum).Sum
        if ($romFsBytes -le 0) { throw 'The staged ROMFS contains no data.' }
        New-CustomRsf $rsf $customRsf $longName $productCode $uniqueHex $stagedRomFs
        Add-Content -LiteralPath $log -Value ("ROMFS RootPath: " + $stagedRomFs)
        Add-Content -LiteralPath $log -Value ("ROMFS files: " + $romFsFiles.Count)
        Write-UiMessage '影' 'PROCESSING...' ("ROMFS RootPath: {0}" -f $stagedRomFs) DarkCyan
        Write-Host ("  └─ ROMFS ready: {0} files, {1:N2} MB" -f $romFsFiles.Count,($romFsBytes/1MB)) -ForegroundColor Green
        Write-Host ''
        Write-UiMessage '影' 'PROCESSING...' 'Generating SMDH icon...' DarkCyan
        Invoke-Tool $bannertool @('makesmdh','-s',$shortName,'-l',$longName,'-p',$publisher,'-i',$preparedIcon,'-o',$iconIcn) $log
        Write-UiMessage '影' 'PROCESSING...' 'Generating banner...' DarkCyan
        Invoke-Tool $bannertool @('makebanner','-i',$preparedBanner,'-a',$preparedSound,'-o',$bannerBnr) $log
        Push-Location $Root
        try {
            Write-UiMessage '影' 'PROCESSING...' 'Packaging CIA with the BreadBox ROMFS...' DarkCyan
            Invoke-Tool $makerom @('-f','cia','-o',$ciaOut,'-elf',$elf,'-rsf',$customRsf,'-icon',$iconIcn,'-banner',$bannerBnr,'-target','t','-ver',"$version") $log
        } finally {
            Pop-Location
        }
        if (-not (Test-Path -LiteralPath $ciaOut)) { throw 'The CIA was not created.' }
        $null=Test-CiaFile $ciaOut
        Write-UiMessage '+' 'OPERATION COMPLETE' 'CIA created and structurally verified.' Green
        Write-Host ("  ├─ Name         :: {0}" -f $longName) -ForegroundColor Gray
        Write-Host ("  ├─ Title ID     :: {0}" -f $titleId) -ForegroundColor Gray
        Write-Host ("  ├─ Product Code :: {0}" -f $productCode) -ForegroundColor Gray
        Write-Host ("  ├─ File         :: {0}" -f $ciaOut) -ForegroundColor Green
        Write-Host ("  └─ Log          :: {0}" -f $log) -ForegroundColor Green
        Start-Process explorer.exe $output | Out-Null
    } finally {
        if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
    }
}
function Open-Output {
    $path=Join-Path $Root 'output'
    New-Item -ItemType Directory -Path $path -Force | Out-Null
    Start-Process explorer.exe $path | Out-Null
}
function Clean-Output {
    foreach ($folder in 'output','logs','_portable_tmp') {
        $path=Join-Path $Root $folder
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
    }
    New-Item -ItemType Directory -Path (Join-Path $Root 'output') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $Root 'logs') -Force | Out-Null
    Write-UiMessage '+' 'OPERATION COMPLETE' 'Cleanup complete.' Green
}
while ($true) {
    Show-Title
    Write-Host '                〢        影        〢' -ForegroundColor DarkCyan
    Write-Host ''
    Write-Host '       ▸ 01    Build a game CIA' -ForegroundColor White
    Write-Host '       ▸ 02    Check build environment' -ForegroundColor Gray
    Write-Host ''
    Write-Host '       ────────//────────' -ForegroundColor DarkCyan
    Write-Host ''
    Write-Host '       ▸ 00    Exit' -ForegroundColor DarkGray
    Write-Host ''
    $option=Read-Host '       COMMAND >>'
    try {
        switch ($option) {
            '1' { Build-Package; Pause-Menu }
            '01' { Build-Package; Pause-Menu }
            '2' { Check-Environment; Pause-Menu }
            '02' { Check-Environment; Pause-Menu }
            '0' { exit 0 }
            '00' { exit 0 }
            default { Write-UiMessage '×' 'ERROR' 'Invalid option.' Red; Start-Sleep -Seconds 1 }
        }
    } catch {
        Write-UiMessage '×' 'ERROR' $_.Exception.Message Red
        Pause-Menu
    }
}
