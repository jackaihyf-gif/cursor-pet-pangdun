Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
$petDir = Join-Path $env:USERPROFILE '.cursor\cursor-pet'
function Load-Img($f){ $p=Join-Path $petDir $f; $b=New-Object System.Windows.Media.Imaging.BitmapImage; $b.BeginInit(); $b.CacheOption='OnLoad'; $b.UriSource=New-Object System.Uri($p); $b.EndInit(); $b.Freeze(); return $b }
$xamlStr = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
      xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
      Width="204" Height="250" Background="#FFEDEAE0">
  <Image x:Name="pet" Height="182" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,6"/>
  <Image x:Name="prop" Width="78" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="2,0,0,64" RenderTransformOrigin="0.5,0.5">
    <Image.RenderTransform><RotateTransform Angle="-7"/></Image.RenderTransform>
  </Image>
</Grid>
'@
[xml]$x=$xamlStr; $r=New-Object System.Xml.XmlNodeReader $x; $g=[System.Windows.Markup.XamlReader]::Load($r)
$g.FindName('pet').Source = Load-Img 'pangdun.png'
$g.FindName('prop').Source = Load-Img 'pangdun_slipper.png'
$g.Measure([System.Windows.Size]::new(204,250)); $g.Arrange([System.Windows.Rect]::new(0,0,204,250)); $g.UpdateLayout()
$rtb=New-Object System.Windows.Media.Imaging.RenderTargetBitmap(204,250,96,96,[System.Windows.Media.PixelFormats]::Pbgra32); $rtb.Render($g)
$enc=New-Object System.Windows.Media.Imaging.PngBitmapEncoder; $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
$fs=[System.IO.File]::Create((Join-Path $petDir '_preview_slipper.png')); $enc.Save($fs); $fs.Close(); Write-Host 'ok'
