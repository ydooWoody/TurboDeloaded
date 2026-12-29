# Package the code-only Openplanet plugin from the checked-in source.
#Requires -Version 7.0
$ErrorActionPreference='Stop'
$files='info.toml','Catalog.as','Sources.as','Setup.as','Main.as','Practice.as','Routes.as','Collect.as','Bundle.as','Bridge.as'
$dir=Join-Path $PSScriptRoot 'dist'
[void][IO.Directory]::CreateDirectory($dir)
$dest=Join-Path $dir 'TurboDeloaded.op'
$stream=[IO.MemoryStream]::new()
$zip=[IO.Compression.ZipArchive]::new($stream,'Create',$true)
try {
    foreach ($name in $files) {
        $path=Join-Path $PSScriptRoot "src/$name"
        $text=[IO.File]::ReadAllText($path).Replace("`r`n","`n")
        if ($text -match '(?i)[a-z]:[\\/]Users[\\/]|TurboOnMP4-Control|IndependentBatch|Private-0\.') {throw "Private path in $name"}
        if ($name -eq 'info.toml' -and $text -notmatch '(?m)^module = "TurboDeloaded"$') {throw 'Unexpected module ID'}
        $entry=$zip.CreateEntry($name,[IO.Compression.CompressionLevel]::Optimal)
        $entry.LastWriteTime=[datetimeoffset]'2026-01-01T00:00:00Z'
        $file=$entry.Open()
        try { $file.Write([Text.Encoding]::UTF8.GetBytes($text)) } finally { $file.Dispose() }
    }
} finally { $zip.Dispose() }
[IO.File]::WriteAllBytes($dest,$stream.ToArray())
$stream.Dispose()
Get-FileHash -LiteralPath $dest
