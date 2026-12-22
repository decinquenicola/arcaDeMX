# Esporta l'exe e prepara lo zip per una Release di GitHub, in build/.
# powershell -ExecutionPolicy Bypass -File tools/make_release.ps1 [-Godot percorso\godot.exe]
param([string]$Godot = 'godot')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$version = [regex]::Match([IO.File]::ReadAllText("$root\project.godot"), 'config/version="([^"]+)"').Groups[1].Value
$name = "arcaDeMX-$version-windows-x64"
$build = "$root\build"; $dir = "$build\$name"; $zip = "$dir.zip"
New-Item -ItemType Directory -Force $dir | Out-Null

function Invoke-Godot([string]$Arguments) {
  $p = Start-Process $Godot -ArgumentList "--headless --path `"$root`" $Arguments" -PassThru -Wait -NoNewWindow
  if ($p.ExitCode -ne 0) { throw "Godot ha dato errore: $Arguments" }
}
Invoke-Godot "--export-release Windows `"$build\arcaDeMX.exe`""
Invoke-Godot "-s tools/make_licenses.gd -- `"$dir\THIRD_PARTY_LICENSES.txt`""
Copy-Item "$build\arcaDeMX.exe" $dir -Force
Copy-Item "$root\LICENSE" "$dir\LICENSE.txt" -Force
Copy-Item "$root\tools\release_readme.txt" "$dir\LEGGIMI - README.txt" -Force
if (Test-Path $zip) { Remove-Item $zip -Force }
# Compress-Archive scrive i percorsi con la barra rovesciata e alcuni programmi
# estraggono male lo zip: le voci si creano a mano, con la barra giusta.
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::Open($zip, 'Create')
try {
  foreach ($f in Get-ChildItem $dir -File) {
    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $f.FullName, "$name/$($f.Name)", 'Optimal')
  }
} finally { $archive.Dispose() }
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
"$hash  $name.zip" | Out-File "$zip.sha256" -Encoding ascii
Remove-Item $dir -Recurse -Force
"{0}  {1:N1} MB  sha256 {2}" -f $zip, ((Get-Item $zip).Length / 1MB), $hash
