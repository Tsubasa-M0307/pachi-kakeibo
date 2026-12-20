# Windows 版をビルドして、決まった場所にコピーし、デスクトップにショートカットを作るスクリプト。
# アプリを更新するときも、このスクリプトをもう一度実行するだけでよい(記録データは消えない)。
#
# 使い方(pachi_kakeibo フォルダで):
#   powershell -ExecutionPolicy Bypass -File tools\install_windows.ps1
# ビルドを省略して、ビルド済みのものをコピーだけする場合:
#   powershell -ExecutionPolicy Bypass -File tools\install_windows.ps1 -SkipBuild

param(
    [switch]$SkipBuild,
    [string]$InstallDir = (Join-Path $env:USERPROFILE 'Apps\PachiKakeibo')
)

$ErrorActionPreference = 'Stop'
$projectDir = Split-Path -Parent $PSScriptRoot
$releaseDir = Join-Path $projectDir 'build\windows\x64\runner\Release'
$appName = 'パチ・スロ収支表'

if (-not $SkipBuild) {
    Write-Host 'ビルドしています(数分かかることがあります)...'
    Push-Location $projectDir
    try {
        flutter build windows --release
        if ($LASTEXITCODE -ne 0) { throw 'ビルドに失敗しました' }
    } finally {
        Pop-Location
    }
}

if (-not (Test-Path (Join-Path $releaseDir 'pachi_kakeibo.exe'))) {
    throw "ビルド済みのアプリが見つかりません: $releaseDir"
}

# 起動中だとファイルを上書きできないので、先に終了してもらう
if (Get-Process -Name 'pachi_kakeibo' -ErrorAction SilentlyContinue) {
    throw 'アプリが起動中です。終了してからもう一度実行してください'
}

Write-Host "コピーしています: $InstallDir"
if (Test-Path $InstallDir) {
    Remove-Item -Recurse -Force $InstallDir
}
New-Item -ItemType Directory -Force $InstallDir | Out-Null
Copy-Item -Recurse -Force (Join-Path $releaseDir '*') $InstallDir

# デスクトップ(OneDrive に移動している場合も含む)にショートカットを作る
$desktop = [Environment]::GetFolderPath('Desktop')
$shortcutPath = Join-Path $desktop "$appName.lnk"
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
$shortcut.TargetPath = Join-Path $InstallDir 'pachi_kakeibo.exe'
$shortcut.WorkingDirectory = $InstallDir
$shortcut.IconLocation = (Join-Path $InstallDir 'pachi_kakeibo.exe') + ',0'
$shortcut.Description = 'パチンコ・スロットの収支表'
$shortcut.Save()

Write-Host "完了しました。デスクトップの「$appName」から起動できます。"
