#requires -Version 5.1
<#
  Antigravity for Windows | 内置简体中文
  默认只检查。Install 启用当前版本的中文，Restore 还原同一版本的原始文件。
  此脚本不下载资源，也不创建计划任务或常驻进程。
#>
[CmdletBinding()]
param(
    [ValidateSet('Check','Install','Restore')][string]$Action = 'Check',
    [string]$AppPath
)
$ErrorActionPreference = 'Stop'
$utf8 = [Text.UTF8Encoding]::new($false, $true)
$critical = @('index.html','main.js','i18n/zh-CN.json','compiled_tailwind.css','jetbox.css','prism_bundle.js')
$legacyOriginal = 'bbf8e02cfd449ce29ea0f3276dfc536150321ea5c385bf1d95a436a464961d05'
$legacyInstalled = 'b09d097d8b00453196b07fdb87b7f9ea675349f30124ad580a7e5eb73e2deb3e'
$legacyWeb = '506c3af74e38dd5c018550b7dc09d999de5b026cf744802640821a44b85810e8'
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem

function Get-FileDigest([string]$Path) {
    if (![IO.File]::Exists($Path)) { throw "找不到文件 $Path" }
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}
function Get-BytesDigest([byte[]]$Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash($Bytes)).Replace('-','').ToLowerInvariant() }
    finally { $sha.Dispose() }
}
function Get-UniqueMatch([string]$Text,[string]$Pattern,[string]$Label) {
    $rx = [regex]::new($Pattern,[Text.RegularExpressions.RegexOptions]::CultureInvariant,[TimeSpan]::FromSeconds(15))
    $m = $rx.Match($Text)
    if (!$m.Success -or $m.NextMatch().Success) { throw "$Label 无法唯一识别。当前结构暂不支持。" }
    $m
}
function Resolve-Desktop([string]$Requested) {
    $active = @(Get-Process -Name Antigravity -ErrorAction SilentlyContinue | ForEach-Object { $_.Path } | Where-Object { $_ } | Sort-Object -Unique)
    if ($Requested) {
        $file = Get-Item -LiteralPath $Requested
        if ($file.PSIsContainer) { $list = @(Join-Path $file.FullName 'Antigravity.exe') }
        else { $list = @($file.FullName) }
    } elseif ($active.Count) {
        $list = $active
    } else {
        $list = @()
        $cmd = Join-Path $env:APPDATA 'Antigravity\bin\agy-node.cmd'
        if ([IO.File]::Exists($cmd)) { $list += [IO.File]::ReadAllText($cmd).Split([char]34) }
        $list += "$env:LOCALAPPDATA\Programs\Antigravity\Antigravity.exe"
        $list += "$env:ProgramFiles\Antigravity\Antigravity.exe"
        foreach ($drive in [IO.DriveInfo]::GetDrives()) {
            if ($drive.DriveType -eq 'Fixed') { $list += $drive.Name + 'Antigravity\App\Antigravity.exe' }
        }
    }
    $paths = @(foreach ($candidate in $list) {
        if (!$candidate -or !$candidate.EndsWith('Antigravity.exe',[StringComparison]::OrdinalIgnoreCase) -or ![IO.File]::Exists($candidate)) { continue }
        $file = Get-Item -LiteralPath $candidate
        if ($file.Name -eq 'Antigravity.exe' -and [IO.File]::Exists((Join-Path $file.DirectoryName 'resources\app.asar'))) { $file.FullName }
    })
    $paths = @($paths | Sort-Object -Unique)
    if (!$paths.Count) { throw '未找到 Antigravity 桌面版。请先启动目标版本，再执行命令。' }
    if ($paths.Count -ne 1) { throw '发现多份安装。请只启动目标版本，或用 -AppPath 指定程序路径。' }
    Get-Item -LiteralPath $paths[0]
}
function Get-DesktopVersion($Exe) {
    $vi = $Exe.VersionInfo
    if ($vi.ProductName -ne 'Antigravity' -or $vi.CompanyName -notmatch '^Google(?: LLC| Inc\.?)?$') {
        throw '无法确认 Antigravity 桌面版的产品信息。'
    }
    if ($vi.FileVersion -notmatch '^(\d{1,5}\.\d{1,5}\.\d{1,5})(?:\.0)?$') { throw '无法识别桌面版版本号。' }
    $Matches[1]
}
function Test-DesktopRunning {
    [bool](Get-Process -Name Antigravity -ErrorAction SilentlyContinue)
}
function Assert-OrdinaryPath([string]$Path) {
    if (Test-Path -LiteralPath $Path) {
        if ((Get-Item -LiteralPath $Path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "路径为链接，已停止 $Path"
        }
    }
}

# 扫描 ZIP 的中央目录结束记录，按目录中列出的文件识别界面包。
function Find-WebBundle([IO.FileStream]$Stream) {
    $sig = 'PK' + [char]5 + [char]6
    $buf = [byte[]]::new(4MB)
    $bins = [Collections.Generic.List[object]]::new()
    $hasOption = $false
    [long]$at = 0
    while ($at + 22 -le $Stream.Length) {
        $Stream.Position = $at
        $n = $Stream.Read($buf,0,$buf.Length)
        if ($n -lt 22) { break }
        $text = [Text.Encoding]::ASCII.GetString($buf,0,$n)
        if ($text.Contains('web_bundle_path')) { $hasOption = $true }
        $i = -1
        while (($i = $text.IndexOf($sig,$i+1,[StringComparison]::Ordinal)) -ge 0 -and $i+22 -le $n) {
            $count = [BitConverter]::ToUInt16($buf,$i+10)
            $cdSize = [long][BitConverter]::ToUInt32($buf,$i+12)
            $cdOffset = [long][BitConverter]::ToUInt32($buf,$i+16)
            $length = $cdSize + $cdOffset + 22 + [BitConverter]::ToUInt16($buf,$i+20)
            $start = $at + $i - $cdSize - $cdOffset
            if ($count -lt 8 -or $count -gt 10000 -or $cdSize -lt 46*$count -or $cdOffset -le 0 -or
                $start -lt 0 -or $length -gt 160MB -or $start+$length -gt $Stream.Length) { continue }
            $marker = [byte[]]::new(4)
            $Stream.Position = $start
            if ($Stream.Read($marker,0,4) -ne 4 -or [BitConverter]::ToUInt32($marker,0) -ne 0x04034b50) { continue }
            $Stream.Position = $start+$cdOffset
            if ($Stream.Read($marker,0,4) -ne 4 -or [BitConverter]::ToUInt32($marker,0) -ne 0x02014b50) { continue }
            $bins.Add(@($start,[int]$length,$count))
            if ($bins.Count -gt 100) { throw '资源包数量异常。' }
        }
        $at += $n - 21
    }
    if (!$hasOption) { throw '当前服务未识别到界面目录参数。' }
    $found = $null
    foreach ($b in $bins) {
        $Stream.Position = $b[0]
        $data = [byte[]]::new($b[1])
        $read = 0
        while ($read -lt $data.Length) {
            $step = $Stream.Read($data,$read,$data.Length-$read)
            if ($step -eq 0) { throw '资源包读取不完整。' }
            $read += $step
        }
        $z = [IO.Compression.ZipArchive]::new([IO.MemoryStream]::new($data,$false))
        try {
            if ($z.Entries.Count -ne $b[2]) { throw '资源包目录计数异常。' }
            if (!$z.GetEntry('index.html') -or !$z.GetEntry('main.js') -or !$z.GetEntry('i18n/zh-CN.json')) { continue }
            if ($null -ne $found) { throw '发现多个界面资源包，无法安全选择。' }
            $found = $data
        } finally { $z.Dispose() }
    }
    if ($null -eq $found) { throw '无法找到带简体中文的内置界面包。' }
    return ,$found
}

function Test-ArchivePaths($Zip) {
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    [long]$total = 0
    foreach ($e in $Zip.Entries) {
        $path = $e.FullName.TrimEnd('/')
        $total += $e.Length
        if (!$path -or $path -match '(^/|\\|[:*?"<>|\x00-\x1f]|//|(^|/)\.{1,2}(/|$)|[. ](/|$))' -or
            $path -match '(^|/)(con|prn|aux|nul|com[0-9]|lpt[0-9])([./]|$)' -or !$seen.Add($path) -or
            $e.Length -gt 64MB -or $total -gt 320MB) { throw "不支持的资源包条目 $path" }
    }
    foreach ($name in ($critical + 'i18n/en.json')) {
        $entry = $Zip.GetEntry($name)
        if (!$entry -or !$entry.Length) { throw "缺少关键界面资源 $name" }
    }
}
function Read-WebText($Zip,[string]$Name) {
    $reader = [IO.StreamReader]::new($Zip.GetEntry($Name).Open(),$utf8,$true)
    try { $reader.ReadToEnd() } finally { $reader.Dispose() }
}
function Get-WebDigest($Zip,[byte[]]$Main,[string]$Folder) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $buf = [byte[]]::new(128KB)
    try {
        foreach ($name in $critical) {
            if ($Folder) { $inputFile = [IO.File]::OpenRead((Join-Path $Folder $name)) }
            elseif ($name -eq 'main.js') { $inputFile = [IO.MemoryStream]::new($Main,$false) }
            else { $inputFile = $Zip.GetEntry($name).Open() }
            try {
                while (($n = $inputFile.Read($buf,0,$buf.Length)) -gt 0) { [void]$sha.TransformBlock($buf,0,$n,$buf,0) }
            } finally { $inputFile.Dispose() }
        }
        [void]$sha.TransformFinalBlock([byte[]]::new(0),0,0)
        [BitConverter]::ToString($sha.Hash).Replace('-','').ToLowerInvariant()
    } finally { $sha.Dispose() }
}
function Get-LocalizedMain($Zip) {
    Test-ArchivePaths $Zip
    $catalog = ConvertFrom-Json -InputObject (Read-WebText $Zip 'i18n/zh-CN.json')
    $labels = @($catalog.PSObject.Properties | Where-Object { $_.Value.message -is [string] })
    if (!$labels.Count -or !($labels | Where-Object { $_.Value.message -match '[\u3400-\u9fff]' } | Select-Object -First 1)) {
        throw '内置简体中文词条为空或格式变更。'
    }
    Write-Host "内置简体中文词条 $($labels.Count)"
    $js = Read-WebText $Zip 'main.js'
    foreach ($part in @('zh-CN','/i18n/','locationSearch','initialEnabled','appConfigLocale')) {
        if (!$js.Contains($part)) { throw "不支持的语言加载结构，未找到 $part" }
    }
    $pattern = 'enabled\s*:\s*(?<fn>[a-zA-Z_$][\w$]*)\(\s*[\w$]+\s*,\s*[\w$]+\s*\)\s*,(?=\s*storageService\s*:\s*[\w$]+\(\)\s*,\s*appConfigLocale\s*:\s*window\.__APP_CONFIG__\?\.locale)'
    $init = Get-UniqueMatch $js $pattern '语言初始化'
    $fn = [regex]::Escape($init.Groups['fn'].Value)
    $flag = Get-UniqueMatch $js ('async\s+function\s+' + $fn + '\s*\([^)]{1,96}\)\s*\{') '语言功能检测'
    $probe = $js.Substring($flag.Index,[Math]::Min(1200,$js.Length-$flag.Index))
    if (!$probe.Contains('"enable-i18n"')) { throw '语言初始化函数未关联 enable-i18n。' }
    $gate = Get-UniqueMatch $js 'i18n\s*:\s*\{\s*feature\s*:\s*\{\s*enabled\s*:\s*!1\s*\}(?=\s*,\s*applyFirst\s*:)' '语言功能定义'
    $edits = @(
        @{ Spot = $init; Value = 'enabled:true,locationSearch:"?locale=zh-CN",' }
        @{ Spot = $gate; Value = 'i18n:{feature:{enabled:!0}' }
    )
    foreach ($edit in ($edits | Sort-Object { $_.Spot.Index } -Descending)) {
        $hit = $edit.Spot
        $js = $js.Remove($hit.Index,$hit.Length).Insert($hit.Index,$edit.Value)
    }
    return ,$utf8.GetBytes($js)
}

# 仅接受有完整元数据、单数据块的目标文件。所有偏移都来自本机 ASAR 目录。
function Read-ArchiveText([byte[]]$Bytes,$Entry,[int]$Base) {
    if ($null -eq $Entry -or $Entry.unpacked -or $Entry.link -or $Entry.offset -notmatch '^\d+$' -or
        $Entry.size -le 0 -or $Entry.size -gt 2MB) { throw '不支持的桌面程序文件布局。' }
    $pos = $Base + [int]$Entry.offset
    $length = [int]$Entry.size
    if ($pos -lt $Base -or $pos+$length -gt $Bytes.Length) { throw '桌面程序文件长度异常。' }
    $item = $utf8.GetString($Bytes,$pos,$length)
    $meta = $Entry.integrity
    if ($meta.algorithm -cne 'SHA256' -or $meta.blockSize -lt $length -or $meta.blocks.Count -ne 1 -or
        $meta.hash -cne $meta.blocks[0] -or $meta.hash -cne (Get-BytesDigest $utf8.GetBytes($item))) {
        throw '桌面程序文件校验不一致或格式不支持。'
    }
    $item
}
function New-LocalizedArchive([byte[]]$Original,[string]$Version,[string]$UiName,[string]$UiHash) {
    if ($Version -notmatch '^\d+\.\d+\.\d+$' -or $UiName -notmatch '^agy-zh-[\d.]+$' -or $UiHash -cnotmatch '^[a-f0-9]{64}$') { throw '本地化参数错误。' }
    $bytes = [byte[]]$Original.Clone()
    $base = 8 + [BitConverter]::ToInt32($bytes,4)
    $len = [BitConverter]::ToInt32($bytes,12)
    if ([BitConverter]::ToInt32($bytes,0) -ne 4 -or [BitConverter]::ToInt32($bytes,8) -ne $base-12 -or
        $len -le 0 -or $len -gt 8MB -or $base -gt $bytes.Length -or $base -lt 16+$len -or $base -gt 19+$len) {
        throw '无法读取 ASAR 目录。'
    }
    $json = $utf8.GetString($bytes,16,$len)
    $tree = (ConvertFrom-Json -InputObject $json).files
    $pkg = ConvertFrom-Json -InputObject (Read-ArchiveText $bytes $tree.'package.json' $base)
    if ($pkg.name -ne 'antigravity' -or $pkg.version -ne $Version -or $pkg.main -ne 'dist/main.js') {
        throw '程序和资源版本不一致，或不是受支持的桌面版。'
    }
    $entry = $tree.dist.files.'languageServer.js'
    $launcher = Read-ArchiveText $bytes $entry $base
    foreach ($mark in @('exports.LS_BINARY','const fs =','if (wsl)','let spawnArgs = args;','--enable_sidecars')) {
        if (!$launcher.Contains($mark)) { throw "不支持的桌面启动结构，未找到 $mark" }
    }
    if ($launcher -match '--web_bundle_path|--locale[=\x27"]|agy-zh-') { throw '发现已有的界面配置，未叠加安装。' }

    # 只使用参数数组两侧的注释空间，保留全部原始参数及后续的启动逻辑。
    $region = Get-UniqueMatch $launcher '(?m)^[ \t]*(?<area>(?://[^\r\n]*\r?\n[ \t]*){1,12}(?<args>const args = \[[^\]]{1,3000}\];\s*)(?://[^\r\n]*\r?\n[ \t]*){1,12})(?=const hasHostBridgeToken = )' '服务参数数组'
    $area = $region.Groups['area']
    $originalArgs = $region.Groups['args'].Value
    if (!$originalArgs.Contains('.baseLsArgs') -or !$originalArgs.Contains('--enable_sidecars') -or
        $launcher.IndexOf('let spawnArgs = args;',[StringComparison]::Ordinal) -lt $area.Index) { throw '启动参数顺序变化。' }
    $files = ($critical | ForEach-Object { '"/' + $_ + '"' }) -join ','
    $add = 'try{let p=process.resourcesPath+"/' + $UiName + '",h=require("crypto").createHash("sha256");for(let n of [' + $files +
        '])h.update(fs.readFileSync(p+n));if(!wsl&&h.digest("hex")==="' + $UiHash + '")args.push("--web_bundle_path",p,"--locale=zh-CN")}catch{}'
    $replacement = $originalArgs + $add
    $room = $utf8.GetByteCount($area.Value) - $utf8.GetByteCount($replacement)
    if ($room -lt 0) { throw '启动参数区域发生变化，未修改程序。' }
    $patched = $launcher.Remove($area.Index,$area.Length).Insert($area.Index,($replacement + (' ' * $room)))
    $packed = $utf8.GetBytes($patched)
    if ($packed.Length -ne $entry.size) { throw '启动文件尺寸异常。' }

    # 保持文件布局不变，随重打包写入此文件的 SHA-256 和单块 SHA-256。
    $old = $entry.integrity.hash
    $new = Get-BytesDigest $packed
    if ([regex]::Matches($json,$old).Count -ne 2) { throw 'ASAR 文件记录不唯一。' }
    $directory = $utf8.GetBytes($json.Replace($old,$new))
    if ($directory.Length -ne $len) { throw 'ASAR 目录长度发生变化。' }
    $directory.CopyTo($bytes,16)
    $packed.CopyTo($bytes,($base+[int]$entry.offset))
    $updated = (ConvertFrom-Json -InputObject $utf8.GetString($bytes,16,$len)).files.dist.files.'languageServer.js'
    if ((Read-ArchiveText $bytes $updated $base) -cne $patched) { throw '桌面程序重新打包失败。' }
    return ,$bytes
}

function Assert-Ready([string]$Expected) {
    if (Test-DesktopRunning) { throw 'Antigravity 正在运行，请完全退出后重试。' }
    if ((Get-DesktopVersion (Get-Item -LiteralPath $exe.FullName)) -ne $version -or (Get-FileDigest $app) -ne $Expected) {
        throw '软件在操作期间发生变化，已停止。'
    }
}
function Save-Once([string]$Source,[string]$Destination,[string]$Digest) {
    if (![IO.File]::Exists($Destination)) { [IO.File]::Move($Source,$Destination) }
    if ((Get-FileDigest $Destination) -ne $Digest) { throw "已有文件与当前内容不一致，保留原文件 $Destination" }
}
function New-StagingFolder {
    $folder = Join-Path $resources ('.agy-zh-stage-' + [guid]::NewGuid().ToString('N'))
    if (Test-Path -LiteralPath $folder) { throw '临时目录已存在。' }
    [void][IO.Directory]::CreateDirectory($folder)
    $folder
}
function Clear-StagingFolder([string]$Folder) {
    $target = [IO.Path]::GetFullPath($Folder)
    if ([IO.Path]::GetDirectoryName($target) -ne [IO.Path]::GetFullPath($resources) -or
        [IO.Path]::GetFileName($target) -notmatch '^\.agy-zh-stage-[0-9a-f]{32}$') { throw '临时目录路径异常。' }
    if ([IO.Directory]::Exists($target)) {
        Assert-OrdinaryPath $target
        Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction Continue
    }
}
function Restore-Original {
    if (!$record -or $now -ne $record.installed) { throw '没有匹配的安装记录，未替换任何文件。' }
    if ((Get-FileDigest $backup) -ne $record.original) { throw '原始备份校验失败，未还原。' }
    $original = [IO.File]::ReadAllBytes($backup)
    $verify = New-LocalizedArchive $original $version $uiName $record.web
    if ((Get-BytesDigest $verify) -ne $now) { throw '备份与当前安装不匹配，未还原。' }
    Assert-Ready $now
    $stage = New-StagingFolder
    try {
        $temp = Join-Path $stage 'original.asar'
        [IO.File]::WriteAllBytes($temp,$original)
        if ((Get-FileDigest $temp) -ne $record.original) { throw '还原文件校验失败。' }
        Assert-Ready $now
        [IO.File]::Replace($temp,$app,[NullString]::Value)
        if ((Get-FileDigest $app) -ne $record.original) { throw '还原结果校验失败，请检查备份。' }
        if ([IO.Directory]::Exists($uiDir)) {
            try { [IO.Directory]::Move($uiDir,($uiDir+'.disabled-'+[guid]::NewGuid().ToString('N'))) }
            catch { Write-Warning "已还原，但停用目录未能改名，请保留 $uiDir" }
        }
        Write-Host "已还原原版 $version。可关闭 PowerShell，用原图标启动。"
    } finally { Clear-StagingFolder $stage }
}

function Install-CurrentBuild($Zip,[byte[]]$Main,[byte[]]$Output,$Plan) {
    Assert-Ready $now
    $stage = New-StagingFolder
    try {
        $folder = Join-Path $stage 'ui'
        $temp = Join-Path $stage 'localized.asar'
        $saved = Join-Path $stage 'original.asar'
        $meta = Join-Path $stage 'receipt.json'
        [IO.Compression.ZipFileExtensions]::ExtractToDirectory($Zip,$folder)
        [IO.File]::WriteAllBytes((Join-Path $folder 'main.js'),$Main)
        if ((Get-WebDigest -Folder $folder) -ne $Plan.web) { throw '解压后的界面资源校验失败。' }
        [IO.File]::WriteAllBytes($temp,$Output)
        if ((Get-FileDigest $temp) -ne $Plan.installed) { throw '启动文件校验失败。' }
        [IO.File]::Copy($app,$saved)
        if ((Get-FileDigest $saved) -ne $now) { throw '备份校验失败。' }
        [IO.File]::WriteAllText($meta,(ConvertTo-Json -InputObject $Plan -Compress),$utf8)
        Assert-Ready $now
        Save-Once $saved $backup $now
        if (!$record) { Save-Once $meta $receipt (Get-FileDigest $meta) }
        if (Test-Path -LiteralPath $uiDir) { throw '中文目录已存在，未覆盖。' }
        [IO.Directory]::Move($folder,$uiDir)
        try {
            Assert-Ready $now
            [IO.File]::Replace($temp,$app,[NullString]::Value)
        } catch {
            if ((Get-FileDigest $app) -eq $now) {
                [IO.Directory]::Move($uiDir,($uiDir+'.disabled-'+[guid]::NewGuid().ToString('N')))
            }
            throw
        }
        if ((Get-FileDigest $app) -ne $Plan.installed) { throw '安装结果校验异常，请检查原始备份。' }
        Write-Host "中文已安装 $version。可关闭 PowerShell，用原图标启动。"
    } finally { Clear-StagingFolder $stage }
}

$exe = Resolve-Desktop $AppPath
$version = Get-DesktopVersion $exe
$resources = Join-Path $exe.DirectoryName 'resources'
$app = Join-Path $resources 'app.asar'
$server = Join-Path $resources 'bin\language_server.exe'
$backup = "$app.original-$version"
$receipt = "$backup.zh.json"
$uiName = if ($version -eq '2.42.0') { 'agy-zh-242' } else { "agy-zh-$version" }
$uiDir = Join-Path $resources $uiName
Write-Host "已定位 $($exe.FullName)  $version"
if ($Action -ne 'Check' -and (Test-DesktopRunning)) {
    Write-Host '请保存工作，从系统托盘退出 Antigravity，退出后自动继续。'
    $limit = (Get-Date).AddMinutes(3)
    while (Test-DesktopRunning) {
        if ((Get-Date) -ge $limit) { throw '软件仍在运行，未修改。' }
        Start-Sleep -Milliseconds 800
    }
}
foreach ($path in @($resources,$app,$backup,$receipt,$uiDir,$server)) { Assert-OrdinaryPath $path }
$now = Get-FileDigest $app
$record = $null
if ([IO.File]::Exists($receipt)) {
    $record = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($receipt,$utf8))
    if ($record.schema -ne 1 -or $record.version -ne $version -or
        $record.original -cnotmatch '^[a-f0-9]{64}$' -or $record.installed -cnotmatch '^[a-f0-9]{64}$' -or
        $record.web -cnotmatch '^[a-f0-9]{64}$' -or $record.original -eq $record.installed) { throw '安装记录异常，已停止。' }
} elseif ($version -eq '2.42.0' -and $now -in @($legacyInstalled,$legacyOriginal)) {
    # 兼容第一版安装和还原命令，不要求已有用户重装或生成新记录。
    $record = [pscustomobject]@{ version=$version; original=$legacyOriginal; installed=$legacyInstalled; web=$legacyWeb }
}
if ($record -and $now -ne $record.original -and $now -ne $record.installed) {
    throw '当前安装与已有记录不一致。可能是同版本重新打包，已停止。'
}
if ($record -and $now -eq $record.installed) {
    if ($Action -eq 'Restore') { Restore-Original; return }
    if ((Get-FileDigest $backup) -ne $record.original) { throw '原始备份校验异常，已停止。' }
    if (![IO.Directory]::Exists($uiDir) -or (Get-WebDigest -Folder $uiDir) -ne $record.web) {
        throw '中文资源不完整。请先还原，再执行安装。'
    }
    Write-Host "已安装 $version，备份和中文资源校验通过，无需重复执行。"
    return
}
if ($Action -eq 'Restore') {
    if (!$record) { throw '未找到对应当前版本的安装记录。请勿使用其他版本的备份。' }
    Write-Host "已经是原版 $version。"
    return
}
if ([IO.File]::Exists($backup) -and (Get-FileDigest $backup) -ne $now) { throw '原始备份与当前版本不一致，已停止。' }
if (Test-Path -LiteralPath $uiDir) { throw "已有同名目录，未覆盖 $uiDir" }
if ((Get-Item -LiteralPath $app).Length -gt 128MB) { throw '桌面程序包过大，需重新确认结构。' }

$stream = [IO.File]::Open($server,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
try {
    $bundle = Find-WebBundle $stream
    $zip = [IO.Compression.ZipArchive]::new([IO.MemoryStream]::new($bundle,$false))
    try {
        $main = Get-LocalizedMain $zip
        $web = Get-WebDigest -Zip $zip -Main $main
        $original = [IO.File]::ReadAllBytes($app)
        if ((Get-BytesDigest $original) -ne $now) { throw '原始文件已发生变化。' }
        $out = New-LocalizedArchive $original $version $uiName $web
        $installed = Get-BytesDigest $out
        if ($record -and ($record.installed -ne $installed -or $record.web -ne $web)) { throw '同版本的资源与已知记录不同，未修改。' }
        $plan = [ordered]@{ schema=1; version=$version; original=$now; installed=$installed; web=$web }
        if ($Action -eq 'Check') {
            Write-Host "结构检查通过 $version。未写入任何文件，未测试实际启动。"
            return
        }
        Install-CurrentBuild $zip $main $out $plan
    } finally { $zip.Dispose() }
} finally { $stream.Dispose() }
