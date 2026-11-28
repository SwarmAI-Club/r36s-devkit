# install-starblaster.ps1 - install the Star Blaster core on the OLD (MIPS) R36S SD card
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = $null
foreach ($d in Get-PSDrive -PSProvider FileSystem) {
    if ($d.Root -and (Test-Path (Join-Path $d.Root 'cubegm\cores\config.xml'))) { $root = $d.Root; break }
}
if (-not $root) {
    Write-Host "Card not found (looked for cubegm\cores\config.xml)." -ForegroundColor Yellow
    Write-Host "Insert the OLD R36S SD card and run this again."
    Read-Host; exit 1
}
Write-Host "Card: $root"
$cores = Join-Path $root 'cubegm\cores'

Copy-Item (Join-Path $here 'libemu_starblaster.so') (Join-Path $cores 'libemu_starblaster.so') -Force
New-Item -ItemType Directory -Force -Path (Join-Path $root 'MYG\images') | Out-Null
[IO.File]::WriteAllText((Join-Path $root 'MYG\mygame.myg'), 'SB01')
if (Test-Path (Join-Path $here 'cover.png')) {
    Copy-Item (Join-Path $here 'cover.png') (Join-Path $root 'MYG\images\mygame.png') -Force
}

$conf = Join-Path $cores 'config.xml'
if (-not (Test-Path "$conf.bak")) { Copy-Item $conf "$conf.bak" }
if (-not (Select-String -Path $conf -Pattern 'libemu_starblaster' -Quiet)) {
    $block = "`r`n<core>`r`n<emucore name=`"libemu_starblaster`" file=`"libemu_starblaster.so`" />`r`n<supported_extensions>MYG</supported_extensions>`r`n</core>`r`n"
    Add-Content -Path $conf -Value $block -Encoding ascii
    Write-Host "config.xml updated"
} else { Write-Host "config.xml already patched" }

$list = Join-Path $cores 'filelist.xml'
if (-not (Test-Path "$list.bak")) { Copy-Item $list "$list.bak" }
if (-not (Select-String -Path $list -Pattern 'MYG/mygame.myg' -Quiet)) {
    Add-Content -Path $list -Value '<file name="MYG/mygame.myg" core="libemu_starblaster.so" />' -Encoding ascii
    Write-Host "filelist.xml updated"
} else { Write-Host "filelist.xml already patched" }

Write-Host ""
Write-Host "Done. Put the card back in the old handheld and open the MYG entry." -ForegroundColor Green
Read-Host
