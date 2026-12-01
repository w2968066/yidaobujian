param([string] $Python, [string] $DistPath = 'dist')

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$appName = '一刀不剪_v4'

Push-Location -LiteralPath $PSScriptRoot
try {
    $pythonArgs = @()
    if (-not $Python) {
        if (Test-Path -LiteralPath '.build-venv\Scripts\python.exe' -PathType Leaf) {
            $Python = '.\.build-venv\Scripts\python.exe'
        } else {
            $Python = 'py'
            $pythonArgs = @('-3')
        }
    }

    & $Python @pythonArgs -X utf8 -m pip install -r requirements-build.txt
    if ($LASTEXITCODE -ne 0) { throw "pip exited with code $LASTEXITCODE" }

    $addBin = @()
    foreach ($binary in 'ffmpeg.exe', 'ffprobe.exe') {
        if (Test-Path -LiteralPath "bin\$binary" -PathType Leaf) {
            $addBin += '--add-binary', "bin\$binary;bin"
        }
    }

    & $Python @pythonArgs -X utf8 -m PyInstaller --noconfirm --clean --onefile --noconsole `
        --name $appName --distpath $DistPath --icon 'assets\app-icon.ico' `
        --add-data 'yidaobujian_v4_ui_final.html;.' --add-data 'assets;assets' @addBin desktop_app.py
    if ($LASTEXITCODE -ne 0) { throw "PyInstaller exited with code $LASTEXITCODE" }

    Get-Item -LiteralPath (Join-Path $DistPath "$appName.exe") | Select-Object FullName, Length
} finally {
    Pop-Location
}
