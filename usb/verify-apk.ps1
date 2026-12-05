# ============================================================
#  APK 校验工具 —— 对着官方 SHA-256 验货
#  用法1: 直接运行(自动在 下载/桌面/D盘/U盘 里找)
#  用法2: .\verify-apk.ps1 -Path "C:\某个\xxx.apk" -Expect "官方sha256"
# ============================================================
param(
    [string]$Path,
    [string]$Expect
)

# 已知的官方指纹表: 文件名关键字 -> 官方 sha256 + 期望大小(MB)
$known = @(
    [pscustomobject]@{
        Match = 'leanback-arm64_v8a'
        Label = 'FongMi 5.9.1 leanback TV/64位'
        Sha   = 'd2ed8bf98ce2c937a476b3477262999fa568f87b3cf0ac7ae548c9ed215e94d3'
        MB    = 58.0
    },
    [pscustomobject]@{
        Match = 'leanback-armeabi_v7a'
        Label = 'FongMi 5.9.1 leanback TV/32位'
        Sha   = '42d3a4f414640d701ac3559239e92a5cc5aeb473c7843a0d6cd63e8892332765'
        MB    = 49.6
    },
    [pscustomobject]@{
        Match = 'mobile-arm64_v8a'
        Label = 'FongMi 5.9.1 mobile 手机/64位'
        Sha   = 'c6a0f1fe16701d6ea9a7ebe60ded1b9457d5d336d4061f5c8ec4eccd4ff00d1c'
        MB    = 57.9
    },
    [pscustomobject]@{
        Match = 'mobile-armeabi_v7a'
        Label = 'FongMi 5.9.1 mobile 手机/32位'
        Sha   = '25e0aba84e808b564b7442bc9a304111332b173c660e70942cda6b303286328b'
        MB    = 49.5
    },
    [pscustomobject]@{
        Match = 'java64'
        Label = 'TVBoxOSC 20261111-1518 java/64位'
        Sha   = 'c3aee40419fe9cef88dbac99aa7aff6e26503f8fb5e3dd1dd07e46e8e28b3c02'
        MB    = 19.8
    },
    [pscustomobject]@{
        Match = 'java32'
        Label = 'TVBoxOSC 20261111-1518 java/32位'
        Sha   = '505f7f7dfb3530c07e6983a702c08e2172c0ecf4a68a0ff9ef24e7071118ee8f'
        MB    = 18.9
    },
    [pscustomobject]@{
        Match = 'TVBox_q215613905_20261111-1518-java.apk'
        Label = 'TVBoxOSC 20261111-1518 java/通用'
        Sha   = '07bf47dff8e23312876eb02b0ca112ee66664bd0c9fb7f2a7313d5ec03e634be'
        MB    = 31.8
    },
    [pscustomobject]@{
        Match = 'python64'
        Label = 'TVBoxOSC 20261111-1518 python/64位'
        Sha   = '2272e34a3ae290f8e85df252d4838917a5e1b26b242e619112d4ed8042e5a3e8'
        MB    = 31.5
    }
)

function Test-OneFile {
    param([string]$file, [string]$sha, [string]$label, [double]$expectMB)

    $item = Get-Item $file
    $mb   = [math]::Round($item.Length / 1MB, 1)

    Write-Host ''
    Write-Host ('-' * 66) -ForegroundColor DarkGray
    Write-Host "  $label" -ForegroundColor Cyan
    Write-Host ('-' * 66) -ForegroundColor DarkGray
    Write-Host "  文件 : $($item.FullName)"
    Write-Host "  大小 : $mb MB"

    if ($expectMB -gt 0) {
        $diff = [math]::Abs($mb - $expectMB)
        if ($diff -gt 3) {
            Write-Host "  警告 : 官方是 $expectMB MB，差了 $([math]::Round($diff,1)) MB，这文件可疑" -ForegroundColor Red
        } else {
            Write-Host "  大小 : 与官方 $expectMB MB 相符" -ForegroundColor Green
        }
    }

    Write-Host '  计算 SHA-256 ...' -NoNewline
    $got = (Get-FileHash $item.FullName -Algorithm SHA256).Hash
    Write-Host "`r  实际 : $got"
    Write-Host "  官方 : $($sha.ToUpper())"

    if ($got -eq $sha.ToUpper()) {
        Write-Host '  >>> PASS  校验通过，可以拷到 U 盘安装' -ForegroundColor Green
        return $true
    } else {
        Write-Host '  >>> FAIL  哈希不一致，删掉重新下载，不要安装' -ForegroundColor Red
        return $false
    }
}

# ---------- 模式1: 手动指定 ----------
if ($Path) {
    if (-not (Test-Path $Path)) { Write-Host "文件不存在: $Path" -ForegroundColor Red; return }
    if (-not $Expect) {
        $hit = $known | Where-Object { (Split-Path $Path -Leaf) -like "*$($_.Match)*" } | Select-Object -First 1
        if ($hit) { $Expect = $hit.Sha; $label = $hit.Label; $mbx = $hit.MB }
        else { Write-Host '这个文件名不在指纹表里，请用 -Expect 指定官方 sha256' -ForegroundColor Yellow; return }
    } else { $label = '手动校验'; $mbx = 0 }
    Test-OneFile -file $Path -sha $Expect -label $label -expectMB $mbx | Out-Null
    return
}

# ---------- 模式2: 自动扫描 ----------
$dirs = @(
    "$env:USERPROFILE\Downloads"
    "$env:USERPROFILE\Desktop"
    "$env:USERPROFILE\Documents"
    'D:\learn\usb'
    'C:\Users\Public\Downloads'
)
# 加上所有盘符根目录
foreach ($d in (Get-PSDrive -PSProvider FileSystem)) { $dirs += $d.Root }

$files = @()
foreach ($d in ($dirs | Select-Object -Unique)) {
    if (-not (Test-Path $d)) { continue }
    $files += Get-ChildItem $d -Filter '*.apk' -File -ErrorAction SilentlyContinue
}
$files = $files | Sort-Object FullName -Unique

if (-not $files) {
    Write-Host '没找到任何 .apk 文件。' -ForegroundColor Yellow
    Write-Host '把路径贴进来这样跑：' -ForegroundColor Yellow
    Write-Host '  .\verify-apk.ps1 -Path "C:\你的\xxx.apk"' -ForegroundColor DarkGray
    return
}

Write-Host ''
Write-Host "共找到 $($files.Count) 个 apk，开始校验" -ForegroundColor White

$pass = 0; $fail = 0; $unknown = 0
foreach ($f in $files) {
    $hit = $known | Where-Object { $f.Name -like "*$($_.Match)*" } | Select-Object -First 1
    if ($hit) {
        if (Test-OneFile -file $f.FullName -sha $hit.Sha -label $hit.Label -expectMB $hit.MB) { $pass++ } else { $fail++ }
    } else {
        Write-Host ''
        Write-Host ('-' * 66) -ForegroundColor DarkGray
        Write-Host "  $($f.Name)" -ForegroundColor Yellow
        Write-Host '  不在已知指纹表里，只列出自身哈希，供你对照官网：' -ForegroundColor Yellow
        Write-Host "  SHA-256 : $((Get-FileHash $f.FullName -Algorithm SHA256).Hash)"
        Write-Host "  大小    : $([math]::Round($f.Length/1MB,1)) MB"
        $unknown++
    }
}

Write-Host ''
Write-Host ('=' * 66) -ForegroundColor DarkGray
Write-Host "  结果: 通过 $pass  |  失败 $fail  |  未知 $unknown" -ForegroundColor White
Write-Host ('=' * 66) -ForegroundColor DarkGray
if ($fail -gt 0) {
    Write-Host '  有文件校验失败，务必删掉重下。' -ForegroundColor Red
}