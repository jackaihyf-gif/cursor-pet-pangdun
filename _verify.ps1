# Offline render of the redesigned bubble (thinking + done) for self-check.
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$petDir = Join-Path $env:USERPROFILE '.cursor\cursor-pet'
$TXT_THINK = -join ([char]0x601D, [char]0x8003, [char]0x4E2D)
$TXT_DONE  = -join ([char]0x5B8C, [char]0x6210, [char]0xFF01)

function Load-Img($file) {
    $p = Join-Path $petDir $file
    if (-not (Test-Path $p)) { return $null }
    $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
    $bmp.BeginInit(); $bmp.CacheOption = 'OnLoad'
    $bmp.UriSource = New-Object System.Uri($p); $bmp.EndInit(); $bmp.Freeze(); return $bmp
}

$xamlStr = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
      xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
      Width="204" Height="250" Background="#FFEDEAE0">
  <Image x:Name="pet" Height="182" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,6"/>
  <StackPanel x:Name="bubble" HorizontalAlignment="Center" VerticalAlignment="Top" Margin="0,8,0,0">
    <Border x:Name="bubBody" CornerRadius="20" Background="#FFFDF6" BorderBrush="#19C8B9" BorderThickness="2.5">
      <Border.Effect><DropShadowEffect Color="#3D3428" Opacity="0.18" BlurRadius="12" ShadowDepth="3"/></Border.Effect>
      <StackPanel Orientation="Horizontal" VerticalAlignment="Center" Margin="13,6,15,6">
        <Grid Width="34" VerticalAlignment="Center">
          <StackPanel x:Name="dots" Orientation="Horizontal" HorizontalAlignment="Center">
            <Ellipse x:Name="d0" Width="8" Height="8" Margin="2.5,0" Fill="#19C8B9"/>
            <Ellipse x:Name="d1" Width="8" Height="8" Margin="2.5,0" Fill="#19C8B9" Opacity="0.4"/>
            <Ellipse x:Name="d2" Width="8" Height="8" Margin="2.5,0" Fill="#19C8B9" Opacity="0.4"/>
          </StackPanel>
          <Polyline x:Name="check" Visibility="Collapsed" Points="4,11 11,18 26,2" Stroke="#5A9E1E" StrokeThickness="4" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" HorizontalAlignment="Center"/>
        </Grid>
        <TextBlock x:Name="bubText" FontFamily="Nunito, Microsoft YaHei UI" FontSize="14" FontWeight="SemiBold" Foreground="#794F27" VerticalAlignment="Center" Margin="6,0,0,0"/>
      </StackPanel>
    </Border>
    <Ellipse x:Name="tail1" Width="14" Height="14" HorizontalAlignment="Center" Margin="0,3,0,0" Fill="#FFFDF6" Stroke="#19C8B9" StrokeThickness="2.5"/>
    <Ellipse x:Name="tail2" Width="8" Height="8" HorizontalAlignment="Center" Margin="0,2,0,0" Fill="#FFFDF6" Stroke="#19C8B9" StrokeThickness="2.5"/>
  </StackPanel>
</Grid>
'@

function Render($state, $out) {
    [xml]$x = $xamlStr
    $r = New-Object System.Xml.XmlNodeReader $x
    $g = [System.Windows.Markup.XamlReader]::Load($r)
    $g.FindName('pet').Source = $(if ($state -eq 'thinking') { Load-Img 'pangdun_think.png' } else { Load-Img 'pangdun_happy.png' })
    if ($state -eq 'thinking') {
        $g.FindName('bubText').Text = $TXT_THINK
    } else {
        $grn = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromRgb(111,186,44))
        $g.FindName('bubBody').BorderBrush = $grn
        $g.FindName('tail1').Stroke = $grn; $g.FindName('tail2').Stroke = $grn
        $g.FindName('dots').Visibility = 'Collapsed'; $g.FindName('check').Visibility = 'Visible'
        $g.FindName('bubText').Text = $TXT_DONE
    }
    $g.Measure([System.Windows.Size]::new(204,250))
    $g.Arrange([System.Windows.Rect]::new(0,0,204,250)); $g.UpdateLayout()
    $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap(204,250,96,96,[System.Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($g)
    $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    $fs = [System.IO.File]::Create($out); $enc.Save($fs); $fs.Close()
}

Render 'thinking' (Join-Path $petDir '_preview_think.png')
Render 'done'     (Join-Path $petDir '_preview_done.png')
Write-Host 'rendered'
