Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
$petDir = Join-Path $env:USERPROFILE '.cursor\cursor-pet'
function Load-Img($f){ $p=Join-Path $petDir $f; $b=New-Object System.Windows.Media.Imaging.BitmapImage; $b.BeginInit(); $b.CacheOption='OnLoad'; $b.UriSource=New-Object System.Uri($p); $b.EndInit(); $b.Freeze(); return $b }
$frames = New-Object System.Collections.Generic.List[string]
$frames.Add('pangdun.png'); $frames.Add('pangdun_hold.png')
for($i=1;$i -le 12;$i++){ $f="pangdun_walk$i.png"; if(Test-Path (Join-Path $petDir $f)){ $frames.Add($f) } else { break } }
$N = $frames.Count
$bgs = '#FFEDEAE0','#FFE3EEE8','#FFEDE8E0','#FFE8E8F0','#FFF0E8E8','#FFE8EEF0','#FFEFEAE6'
$sp = New-Object System.Windows.Controls.StackPanel; $sp.Orientation='Horizontal'
for($i=0;$i -lt $N;$i++){
  $cell = New-Object System.Windows.Controls.Grid; $cell.Width=204; $cell.Height=250
  $cell.Background = (New-Object System.Windows.Media.BrushConverter).ConvertFromString($bgs[$i % $bgs.Count])
  $img = New-Object System.Windows.Controls.Image
  $img.Height=182; $img.HorizontalAlignment='Center'; $img.VerticalAlignment='Bottom'; $img.Margin='0,0,0,6'
  $img.Source = Load-Img $frames[$i]
  $cell.Children.Add($img) | Out-Null
  $sp.Children.Add($cell) | Out-Null
}
$W = 204 * $N
$sp.Measure([System.Windows.Size]::new($W,250)); $sp.Arrange([System.Windows.Rect]::new(0,0,$W,250)); $sp.UpdateLayout()
$rtb=New-Object System.Windows.Media.Imaging.RenderTargetBitmap($W,250,96,96,[System.Windows.Media.PixelFormats]::Pbgra32); $rtb.Render($sp)
$enc=New-Object System.Windows.Media.Imaging.PngBitmapEncoder; $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
$fs=[System.IO.File]::Create((Join-Path $petDir '_preview_frames.png')); $enc.Save($fs); $fs.Close(); Write-Host ("ok N="+$N)
