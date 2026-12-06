[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$assetsDirectory = $PSScriptRoot
$repoRoot = Split-Path -Parent $assetsDirectory
$inkscapeCommand = Get-Command inkscape -ErrorAction SilentlyContinue
if (-not $inkscapeCommand) {
    $inkscapePath = Join-Path $env:ProgramFiles 'Inkscape\bin\inkscape.exe'
    if (-not (Test-Path $inkscapePath)) {
        throw 'Inkscape is required to render the SVG artwork.'
    }
}

function Export-SvgPng {
    param(
        [string]$Source,
        [string]$Destination,
        [int]$Width,
        [int]$Height,
        [switch]$ExportPage
    )

    $executable = if ($inkscapeCommand) { $inkscapeCommand.Source } else { $inkscapePath }
    Remove-Item $Destination -ErrorAction SilentlyContinue
    $arguments = @($Source, '--export-type=png', "--export-filename=$Destination", "--export-width=$Width", "--export-height=$Height")
    if ($ExportPage) {
        $arguments += '--export-area-page'
    }
    & $executable @arguments
    $exportExitCode = $LASTEXITCODE
    $imageReady = $false
    for ($attempt = 0; $attempt -lt 40 -and -not $imageReady; $attempt++) {
        if (Test-Path $Destination) {
            try {
                $image = [System.Drawing.Image]::FromFile($Destination)
                $image.Dispose()
                $imageReady = $true
            }
            catch {
                Start-Sleep -Milliseconds 250
            }
        }
        else {
            Start-Sleep -Milliseconds 250
        }
    }
    if ($exportExitCode -ne 0 -or -not $imageReady) {
        throw "Inkscape failed to render $Source."
    }
}

function Export-ResizedPng {
    param(
        [string]$Source,
        [string]$Destination,
        [int]$Size
    )

    $sourceImage = [System.Drawing.Image]::FromFile($Source)
    $bitmap = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.Clear([System.Drawing.Color]::FromArgb(9, 13, 34))
        $graphics.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $graphics.DrawImage($sourceImage, 0, 0, $Size, $Size)
        $bitmap.Save($Destination, [System.Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $graphics.Dispose()
        $bitmap.Dispose()
        $sourceImage.Dispose()
    }
}

function Export-RgbPng {
    param(
        [string]$Source,
        [string]$Destination,
        [int]$Width,
        [int]$Height
    )

    $sourceImage = [System.Drawing.Image]::FromFile($Source)
    $bitmap = New-Object System.Drawing.Bitmap($Width, $Height, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.Clear([System.Drawing.Color]::FromArgb(9, 13, 34))
        $graphics.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $graphics.DrawImage($sourceImage, 0, 0, $Width, $Height)
        $bitmap.Save($Destination, [System.Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $graphics.Dispose()
        $bitmap.Dispose()
        $sourceImage.Dispose()
    }
}

Add-Type -AssemblyName System.Drawing

$iconSource = Join-Path $assetsDirectory 'app_icon.svg'
$iconMaster = Join-Path $assetsDirectory 'app_icon.png'
$featureSource = Join-Path $assetsDirectory 'feature_graphic.svg'
$featurePng = Join-Path $assetsDirectory 'feature_graphic.png'

Export-SvgPng -Source $iconSource -Destination $iconMaster -Width 1024 -Height 1024
Export-ResizedPng -Source $iconMaster -Destination (Join-Path $assetsDirectory 'app_icon_512.png') -Size 512
$featureRender = Join-Path $assetsDirectory 'feature_graphic_render.png'
try {
    Export-SvgPng -Source $featureSource -Destination $featureRender -Width 1024 -Height 500 -ExportPage
    Export-RgbPng -Source $featureRender -Destination $featurePng -Width 1024 -Height 500
}
finally {
    Remove-Item $featureRender -ErrorAction SilentlyContinue
}

$androidIcons = @(
    @{ Path = 'android\app\src\main\res\mipmap-mdpi\ic_launcher.png'; Size = 48 },
    @{ Path = 'android\app\src\main\res\mipmap-hdpi\ic_launcher.png'; Size = 72 },
    @{ Path = 'android\app\src\main\res\mipmap-xhdpi\ic_launcher.png'; Size = 96 },
    @{ Path = 'android\app\src\main\res\mipmap-xxhdpi\ic_launcher.png'; Size = 144 },
    @{ Path = 'android\app\src\main\res\mipmap-xxxhdpi\ic_launcher.png'; Size = 192 }
)

foreach ($icon in $androidIcons) {
    Export-ResizedPng -Source $iconMaster -Destination (Join-Path $repoRoot $icon.Path) -Size $icon.Size
}

$iosIcons = @(
    @{ Name = 'Icon-App-20x20@2x.png'; Size = 40 },
    @{ Name = 'Icon-App-20x20@3x.png'; Size = 60 },
    @{ Name = 'Icon-App-29x29@1x.png'; Size = 29 },
    @{ Name = 'Icon-App-29x29@2x.png'; Size = 58 },
    @{ Name = 'Icon-App-29x29@3x.png'; Size = 87 },
    @{ Name = 'Icon-App-40x40@1x.png'; Size = 40 },
    @{ Name = 'Icon-App-40x40@2x.png'; Size = 80 },
    @{ Name = 'Icon-App-40x40@3x.png'; Size = 120 },
    @{ Name = 'Icon-App-60x60@2x.png'; Size = 120 },
    @{ Name = 'Icon-App-60x60@3x.png'; Size = 180 },
    @{ Name = 'Icon-App-20x20@1x.png'; Size = 20 },
    @{ Name = 'Icon-App-76x76@1x.png'; Size = 76 },
    @{ Name = 'Icon-App-76x76@2x.png'; Size = 152 },
    @{ Name = 'Icon-App-83.5x83.5@2x.png'; Size = 167 },
    @{ Name = 'Icon-App-1024x1024@1x.png'; Size = 1024 }
)

$iosIconDirectory = Join-Path $repoRoot 'ios\Runner\Assets.xcassets\AppIcon.appiconset'
foreach ($icon in $iosIcons) {
    Export-ResizedPng -Source $iconMaster -Destination (Join-Path $iosIconDirectory $icon.Name) -Size $icon.Size
}

Write-Output 'Generated the Play listing icon, feature graphic, and Android/iOS launcher icons.'
