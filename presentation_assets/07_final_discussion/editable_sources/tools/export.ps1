param(
  [Parameter(Mandatory=$true)][string]$Pptx,
  [Parameter(Mandatory=$true)][string]$OutDir,
  [string]$Pdf = "",
  [string[]]$Names = @()
)
# Exports every slide of a .pptx to PNG (1920x1080) and optionally to PDF, using the
# locally installed PowerPoint (COM). Does not modify the .pptx.
$ErrorActionPreference = 'Stop'
$app = New-Object -ComObject PowerPoint.Application
try {
  $pres = $app.Presentations.Open($Pptx, $true, $false, $false)   # read-only, no window
  New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
  $i = 0
  foreach ($slide in $pres.Slides) {
    $i++
    $name = if ($Names.Count -ge $i) { $Names[$i-1] } else { "slide_{0:D2}" -f $i }
    $slide.Export((Join-Path $OutDir ($name + ".png")), "PNG", 1920, 1080)
  }
  if ($Pdf -ne "") { $pres.SaveAs($Pdf, 32) }   # ppSaveAsPDF
  $pres.Close()
  Write-Output "Exported $i slides"
} finally {
  $app.Quit()
  [System.Runtime.Interopservices.Marshal]::ReleaseComObject($app) | Out-Null
}
