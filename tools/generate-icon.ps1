param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot)
)

Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = 'Stop'

$assetsRoot = Join-Path $ProjectRoot 'PhotoLab48\Resources\Assets.xcassets'
$appIconDir = Join-Path $assetsRoot 'AppIcon.appiconset'
$launchDir = Join-Path $assetsRoot 'LaunchLogo.imageset'
New-Item -ItemType Directory -Force -Path $appIconDir | Out-Null
New-Item -ItemType Directory -Force -Path $launchDir | Out-Null

function New-Color {
    param([int]$R, [int]$G, [int]$B, [int]$A = 255)
    return [System.Drawing.Color]::FromArgb($A, $R, $G, $B)
}

function New-LinearBrush {
    param(
        [System.Drawing.RectangleF]$Rect,
        [System.Drawing.Color]$C1,
        [System.Drawing.Color]$C2,
        [single]$Angle = 45
    )
    return New-Object System.Drawing.Drawing2D.LinearGradientBrush($Rect, $C1, $C2, $Angle)
}

function New-PointF {
    param([double]$X, [double]$Y)
    return New-Object System.Drawing.PointF([single]$X, [single]$Y)
}

function New-RoundedPath {
    param([System.Drawing.RectangleF]$Rect, [single]$Radius)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $Radius * 2
    $path.AddArc($Rect.X, $Rect.Y, $d, $d, 180, 90)
    $path.AddArc($Rect.Right - $d, $Rect.Y, $d, $d, 270, 90)
    $path.AddArc($Rect.Right - $d, $Rect.Bottom - $d, $d, $d, 0, 90)
    $path.AddArc($Rect.X, $Rect.Bottom - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Draw-IconArt {
    param([int]$S = 1024)

    $bmp = New-Object System.Drawing.Bitmap($S, $S, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality

    $fullRect = New-Object System.Drawing.RectangleF(0, 0, $S, $S)
    $bg = New-LinearBrush -Rect $fullRect -C1 (New-Color 43 46 54) -C2 (New-Color 7 8 10) -Angle 135
    $g.FillRectangle($bg, $fullRect)

    $center = $S / 2.0
    $r = $S * 0.322

    # Внешний металлический обод.
    $outerRect = New-Object System.Drawing.RectangleF([single]($center - $r), [single]($center - $r), [single]($r * 2), [single]($r * 2))
    $metal = New-LinearBrush -Rect $outerRect -C1 (New-Color 236 239 244) -C2 (New-Color 41 44 52) -Angle 135
    $g.FillEllipse($metal, $outerRect)

    # Тёмная фаска.
    $r2 = $S * 0.282
    $bevelRect = New-Object System.Drawing.RectangleF([single]($center - $r2), [single]($center - $r2), [single]($r2 * 2), [single]($r2 * 2))
    $bevel = New-LinearBrush -Rect $bevelRect -C1 (New-Color 63 67 76) -C2 (New-Color 9 10 13) -Angle 135
    $g.FillEllipse($bevel, $bevelRect)

    # Стеклянная линза.
    $r3 = $S * 0.242
    $lensRect = New-Object System.Drawing.RectangleF([single]($center - $r3), [single]($center - $r3), [single]($r3 * 2), [single]($r3 * 2))
    $glass = New-LinearBrush -Rect $lensRect -C1 (New-Color 44 59 80) -C2 (New-Color 2 4 8) -Angle 135
    $g.FillEllipse($glass, $lensRect)

    # Апертурные лепестки.
    $bladeOuter = $S * 0.205
    $bladeInner = $S * 0.118
    $bladeColors = @(
        (New-Color 41 47 59),
        (New-Color 30 35 45),
        (New-Color 23 27 35),
        (New-Color 33 38 49),
        (New-Color 26 31 40),
        (New-Color 37 42 54)
    )
    for ($i = 0; $i -lt 6; $i++) {
        $a0 = ($i * 60 + 8) * [Math]::PI / 180.0
        $a1 = ($i * 60 + 68) * [Math]::PI / 180.0
        $a2 = ($i * 60 + 108) * [Math]::PI / 180.0
        $a3 = ($i * 60 + 48) * [Math]::PI / 180.0
        $p0 = New-PointF ($center + [Math]::Cos($a0) * $bladeInner) ($center + [Math]::Sin($a0) * $bladeInner)
        $p1 = New-PointF ($center + [Math]::Cos($a1) * $bladeInner) ($center + [Math]::Sin($a1) * $bladeInner)
        $p2 = New-PointF ($center + [Math]::Cos($a2) * $bladeOuter) ($center + [Math]::Sin($a2) * $bladeOuter)
        $p3 = New-PointF ($center + [Math]::Cos($a3) * $bladeOuter) ($center + [Math]::Sin($a3) * $bladeOuter)
        $brush = New-Object System.Drawing.SolidBrush($bladeColors[$i])
        $g.FillPolygon($brush, [System.Drawing.PointF[]]@($p0, $p1, $p2, $p3))
        $bladePen = New-Object System.Drawing.Pen((New-Color 91 102 122 90), [single]($S * 0.0022))
        $g.DrawPolygon($bladePen, [System.Drawing.PointF[]]@($p0, $p1, $p2, $p3))
        $bladePen.Dispose()
        $brush.Dispose()
    }

    # Центральное отверстие диафрагмы.
    $holeR = $S * 0.086
    $holeRect = New-Object System.Drawing.RectangleF([single]($center - $holeR), [single]($center - $holeR), [single]($holeR * 2), [single]($holeR * 2))
    $holeBrush = New-Object System.Drawing.SolidBrush((New-Color 2 3 5))
    $g.FillEllipse($holeBrush, $holeRect)

    # Лёгкий блик на стекле.
    $state = $g.Save()
    $g.TranslateTransform([single]($S * 0.39), [single]($S * 0.35))
    $g.RotateTransform(-28)
    $glossBrush = New-Object System.Drawing.SolidBrush((New-Color 255 255 255 18))
    $g.FillEllipse($glossBrush, [single](-140), [single](-42), [single]280, [single]84)
    $g.Restore($state)
    $glossBrush.Dispose()

    # Фирменный янтарный контур линзы.
    $accentRect = New-Object System.Drawing.RectangleF([single]($center - $r3 + $S * 0.006), [single]($center - $r3 + $S * 0.006), [single](($r3 - $S * 0.006) * 2), [single](($r3 - $S * 0.006) * 2))
    $accentPen = New-Object System.Drawing.Pen((New-Color 255 176 32 225), [single]($S * 0.008))
    $g.DrawEllipse($accentPen, $accentRect)

    # Тонкий блик по внешнему ободу.
    $rimPen = New-Object System.Drawing.Pen((New-Color 255 255 255 70), [single]($S * 0.004))
    $rimRect = New-Object System.Drawing.RectangleF([single]($center - $r + $S * 0.006), [single]($center - $r + $S * 0.006), [single](($r - $S * 0.006) * 2), [single](($r - $S * 0.006) * 2))
    $g.DrawArc($rimPen, $rimRect, 188, 115)

    $accentPen.Dispose()
    $rimPen.Dispose()
    $holeBrush.Dispose()
    $glass.Dispose()
    $bevel.Dispose()
    $metal.Dispose()
    $bg.Dispose()
    $g.Dispose()

    return $bmp
}

function Save-FlatPng {
    param([System.Drawing.Image]$Source, [int]$Size, [string]$Path)
    $target = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g = [System.Drawing.Graphics]::FromImage($target)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
    $g.Clear((New-Color 7 8 10))
    $g.DrawImage($Source, 0, 0, $Size, $Size)
    $g.Dispose()
    $target.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    $target.Dispose()
}

function Save-RoundedPng {
    param([System.Drawing.Image]$Source, [int]$Size, [string]$OutputPath)
    $resized = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $rg = [System.Drawing.Graphics]::FromImage($resized)
    $rg.Clear([System.Drawing.Color]::Transparent)
    $rg.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $rg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $rg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $rg.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
    $rg.DrawImage($Source, 0, 0, $Size, $Size)
    $rg.Dispose()

    $target = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($target)
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $rect = New-Object System.Drawing.RectangleF(0, 0, $Size, $Size)
    $roundedPath = New-RoundedPath -Rect $rect -Radius ([single]($Size * 0.2237))
    $brush = New-Object System.Drawing.TextureBrush($resized)
    $g.FillPath($brush, $roundedPath)
    $brush.Dispose()
    $roundedPath.Dispose()
    $g.Dispose()
    $resized.Dispose()
    $target.Save($OutputPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $target.Dispose()
}

$base = Draw-IconArt -S 1024

$iconSizes = @(
    @{ Name = 'AppIcon-20@2x.png'; Size = 40 },
    @{ Name = 'AppIcon-20@3x.png'; Size = 60 },
    @{ Name = 'AppIcon-29@2x.png'; Size = 58 },
    @{ Name = 'AppIcon-29@3x.png'; Size = 87 },
    @{ Name = 'AppIcon-40@2x.png'; Size = 80 },
    @{ Name = 'AppIcon-40@3x.png'; Size = 120 },
    @{ Name = 'AppIcon-60@2x.png'; Size = 120 },
    @{ Name = 'AppIcon-60@3x.png'; Size = 180 },
    @{ Name = 'AppIcon-1024.png'; Size = 1024 }
)

foreach ($item in $iconSizes) {
    Save-FlatPng -Source $base -Size $item.Size -Path (Join-Path $appIconDir $item.Name)
}

$launchSizes = @(
    @{ Name = 'LaunchLogo.png'; Size = 240 },
    @{ Name = 'LaunchLogo@2x.png'; Size = 480 },
    @{ Name = 'LaunchLogo@3x.png'; Size = 720 }
)

foreach ($item in $launchSizes) {
    Save-RoundedPng -Source $base -Size $item.Size -OutputPath (Join-Path $launchDir $item.Name)
}

$base.Dispose()
Write-Output "Icon and launch assets generated in $assetsRoot"
