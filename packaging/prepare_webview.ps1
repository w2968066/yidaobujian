$ErrorActionPreference = 'Stop'
$runtime = Join-Path (New-Item -ItemType Directory -Force build).FullName 'WebView2-x64.exe'
if (!(Test-Path -LiteralPath $runtime -PathType Leaf)) {
    Invoke-WebRequest 'https://go.microsoft.com/fwlink/?linkid=2124701' -OutFile $runtime
}
$signature = Get-AuthenticodeSignature -LiteralPath $runtime
if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'CN=Microsoft Corporation(?:,|$)') {
    throw "Microsoft WebView2 signature verification failed: $($signature.Status)"
}
