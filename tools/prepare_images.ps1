# Converts heavy PNG screenshots from tests/shots into web-optimized JPGs for GitHub Pages.
# Output: assets/web/shots/*.jpg  (+ tools/make_og.ps1 turns the rendered OG card into assets/web/og-image.jpg)
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$srcDir = Join-Path $root 'tests\shots'
$dstDir = Join-Path $root 'assets\web\shots'
New-Item -ItemType Directory -Force -Path $dstDir | Out-Null

$names = @('world_pinewood','ru_menu','ru_journal','ru_travel','ru_shop','world_mistcove','world_emberpier','fish_koi')

$codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ep = New-Object System.Drawing.Imaging.EncoderParameters(1)
$ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]84)

foreach ($n in $names) {
  $in = Join-Path $srcDir ($n + '.png')
  $out = Join-Path $dstDir ($n + '.jpg')
  $img = [System.Drawing.Image]::FromFile($in)
  $w = [Math]::Min(1600, $img.Width)
  $h = [int][Math]::Round($img.Height * $w / $img.Width)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $g.DrawImage($img, 0, 0, $w, $h)
  $g.Dispose(); $img.Dispose()
  $bmp.Save($out, $codec, $ep)
  $bmp.Dispose()
  Write-Output ("{0}.jpg  {1}x{2}  {3} KB" -f $n, $w, $h, [Math]::Round((Get-Item $out).Length / 1KB))
}

# Optional: OG card (1200x630 PNG rendered by Chrome from site_src/og.html)
$ogPng = Join-Path $root 'site_src\og-render.png'
if (Test-Path $ogPng) {
  $out = Join-Path $root 'assets\web\og-image.jpg'
  $img = [System.Drawing.Image]::FromFile($ogPng)
  $bmp = New-Object System.Drawing.Bitmap(1200, 630)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.DrawImage($img, 0, 0, 1200, 630)
  $g.Dispose(); $img.Dispose()
  $bmp.Save($out, $codec, $ep)
  $bmp.Dispose()
  Write-Output ("og-image.jpg  {0} KB" -f [Math]::Round((Get-Item $out).Length / 1KB))
}
