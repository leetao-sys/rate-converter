# 生成 iOS 应用的 1024x1024 图标（蓝色渐变 + 白色 ¥），与桌面版图标同一套设计
Add-Type -AssemblyName System.Drawing

$out = Join-Path $PSScriptRoot '..\ios\RateConverter\Assets.xcassets\AppIcon.appiconset\AppIcon-1024.png'
$size = 1024

# iOS 会自行裁圆角，所以这里画满整个方块，且不保留透明通道
$bmp = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'
$g.TextRenderingHint = 'AntiAliasGridFit'

$rect = New-Object System.Drawing.RectangleF 0, 0, $size, $size
$brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, ([System.Drawing.Color]::FromArgb(0x4F, 0x86, 0xF7)), ([System.Drawing.Color]::FromArgb(0x2F, 0x5B, 0xD3)), 45
$g.FillRectangle($brush, $rect)

$font = New-Object System.Drawing.Font 'Segoe UI', ([single]($size * 0.58)), ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$fmt = New-Object System.Drawing.StringFormat
$fmt.Alignment = 'Center'
$fmt.LineAlignment = 'Center'
$g.DrawString([string][char]0x00A5, $font, [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF 0, ([single]($size * 0.03)), $size, $size), $fmt)

$g.Dispose()
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $out"
