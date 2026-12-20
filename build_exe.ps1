param([string] $Python, [string] $DistPath = 'dist', [switch] $Installer)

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
        if (!(Test-Path -LiteralPath "bin\$binary" -PathType Leaf)) {
            throw "Missing bin\$binary. Prepare the FFmpeg runtime before packaging."
        }
        if (!$Installer) {
            $addBin += '--add-binary', "bin\$binary;bin"
        }
    }

    $contactData = @()
    $contactFile = 'build\contact.bundled.json'
    if (Test-Path -LiteralPath $contactFile -PathType Leaf) {
        $contactData = @('--add-data', "$contactFile;.")
    }

    & $Python @pythonArgs -X utf8 -m PyInstaller --noconfirm --clean --onefile --noconsole `
        --name $appName --distpath $DistPath --icon 'assets\app-icon.ico' `
        --add-data 'VERSION;.' --add-data 'yidaobujian_v4_ui_final.html;.' --add-data 'assets;assets' @addBin @contactData desktop_app.py
    if ($LASTEXITCODE -ne 0) { throw "PyInstaller exited with code $LASTEXITCODE" }

    $executable = Get-Item -LiteralPath (Join-Path $DistPath "$appName.exe")
    & $Python @pythonArgs -X utf8 -c 'import sys; from pathlib import Path; from PyInstaller.archive.readers import CArchiveReader; assert CArchiveReader(sys.argv[1]).extract("VERSION").strip() == Path("VERSION").read_bytes().strip()' $executable.FullName
    if ($LASTEXITCODE -ne 0) { throw 'Bundled version verification failed.' }
    if ($contactData.Count) {
        & $Python @pythonArgs -X utf8 -c 'import sys; from pathlib import Path; from PyInstaller.archive.readers import CArchiveReader; assert CArchiveReader(sys.argv[1]).extract("contact.bundled.json") == Path(sys.argv[2]).read_bytes()' $executable.FullName $contactFile
        if ($LASTEXITCODE -ne 0) { throw 'Bundled contact verification failed' }
        Write-Output 'Verified the bundled VX contact.'
    }
    $executable | Select-Object FullName, Length
} finally {
    Pop-Location
}
