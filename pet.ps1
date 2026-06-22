# Codex Desktop Pet -- "Pangdun" the West Highland White Terrier (WPF edition)
# Per-pixel alpha, multi-frame expressions, redesigned speech bubble.
# Reacts to Codex lifecycle, tooling, approval, and blocked-command states.
# Zero dependencies (WPF ships with Windows). Keep this file ASCII-only:
# Windows PowerShell 5.1 parses .ps1 as the system codepage, so any non-ASCII
# literal breaks it. Chinese strings are built from [char] code points below.

# ---- Hide console window (when launched directly) ----
try {
    $sig = '[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow(); [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);'
    $w = Add-Type -MemberDefinition $sig -Name 'PetWin' -Namespace 'CodexPet' -PassThru
    $h = $w::GetConsoleWindow(); if ($h -ne [IntPtr]::Zero) { $w::ShowWindow($h, 0) | Out-Null }
} catch {}

# ---- Single instance guard ----
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, 'Global\CodexDesktopPet', [ref]$createdNew)
if (-not $createdNew) { return }

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

# ---- Paths ----
$petDir     = Join-Path $env:USERPROFILE '.codex-pet'
$statusFile = Join-Path $petDir 'status.txt'
$posFile    = Join-Path $petDir 'pos.txt'
$onFile     = Join-Path $petDir 'approve_on.txt'      # exists => command-approval takeover is ON
$reqFile    = Join-Path $petDir 'approve_req.txt'     # hook -> pet : "id|unixtime|command"
$respFile   = Join-Path $petDir 'approve_resp.txt'    # pet -> hook : "id|allow|deny"
$beatFile   = Join-Path $petDir 'heartbeat.txt'       # pet -> hook : liveness unixtime
if (-not (Test-Path $petDir)) { New-Item -ItemType Directory -Path $petDir -Force | Out-Null }

# ---- Localized strings (ASCII-safe via code points) ----
$TXT_THINK = -join ([char]0x601D, [char]0x8003, [char]0x4E2D)            # think + ing
$TXT_DONE  = -join ([char]0x5B8C, [char]0x6210, [char]0xFF01)            # done!
$TXT_APPROVAL = -join ([char]0x7B49, [char]0x5F85, [char]0x5BA1, [char]0x6279)  # waiting for approval
$TXT_BLOCKED  = -join ([char]0x5371, [char]0x9669, [char]0x547D, [char]0x4EE4, [char]0x5DF2, [char]0x963B, [char]0x6B62)  # dangerous command blocked
$TXT_TOOLING  = -join ([char]0x6B63, [char]0x5728, [char]0x4F7F, [char]0x7528, [char]0x5DE5, [char]0x5177)  # using tools
$TXT_ASK   = -join ([char]0x8981, [char]0x6267, [char]0x884C, [char]0x8FD9, [char]0x6761, [char]0x547D, [char]0x4EE4, [char]0x5417, '?')  # run this command?
$TXT_RUN   = -join ([char]0x6267, [char]0x884C)                         # run
$TXT_SKIP  = -join ([char]0x8DF3, [char]0x8FC7)                         # skip
$TXT_TAKE  = -join ([char]0x63A5, [char]0x7BA1, [char]0x547D, [char]0x4EE4, [char]0x5BA1, [char]0x6279)  # take over cmd approval
# agent state bubbles
$TXT_EDIT  = -join ([char]0x5199, [char]0x4EE3, [char]0x7801)            # writing code
$TXT_RUNCMD= -join ([char]0x8DD1, [char]0x547D, [char]0x4EE4)            # running command
$TXT_TEST  = -join ([char]0x6D4B, [char]0x8BD5, [char]0x4E2D)            # testing
$TXT_ERR   = -join ([char]0x51FA, [char]0x9519, [char]0x4E86)            # error!
# reminders / pomodoro
$TXT_STRETCH = -join ([char]0x8D77, [char]0x6765, [char]0x52A8, [char]0x52A8, '~')                      # get up and move ~
$TXT_BREAK   = -join ([char]0x756A, [char]0x8304, [char]0x949F, [char]0x5230, ',', [char]0x4F11, [char]0x606F, [char]0x4E00, [char]0x4E0B)  # pomodoro done, take a break
$TXT_POMO    = -join ([char]0x5F00, [char]0x59CB, [char]0x756A, [char]0x8304, [char]0x949F)             # start pomodoro
$TXT_POMOX   = -join ([char]0x53D6, [char]0x6D88, [char]0x756A, [char]0x8304, [char]0x949F)             # cancel pomodoro
$TXT_SED     = -join ([char]0x4E45, [char]0x5750, [char]0x63D0, [char]0x9192)                           # idle reminder
$TXT_MIN     = -join ([char]0x5206)                                                                     # min

# ---- Shared state ----
$script:tick        = 0
$script:state       = 'idle'
$script:prevState   = 'idle'
$script:bounce      = 0.0
$script:curFrame    = 'idle'
$script:blinkUntil  = 0
$script:nextBlink   = 100
$script:lookUntil   = 0
$script:nextLook    = 480
$script:bubShown    = -999
$script:walking      = $false
$script:walkTarget   = 0.0
$script:facing       = 1
$script:nextWalk     = 6800
$script:nextSlipper  = 1280
$script:slipperUntil = 0
$script:reactUntil   = 0
$script:walkPhase    = 0
$script:askId        = ''
$script:askActive    = $false
$script:beatNext     = 0
# pomodoro / idle-stretch reminder
$script:sedOn        = $true
$script:sedNextSec   = ([System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) + 2700   # 45 min
$script:pomoActive   = $false
$script:pomoEndSec   = 0
$script:remindKind   = ''
$script:remindUntil  = 0
$script:stretchUntil = 0
# slipper reach: 3-frame cycle (pangdun_reach1..3.png); play only when slipper is clearly lifted high
$script:reachYThresh = 148.0   # slipper Margin.Top must be above this (smaller Y = higher on screen); tune if needed
$script:reachStepTicks = 7     # ~8.5 step changes/sec at 17ms tick -> ~2.8 cycles/sec for 3 frames
$script:reachCount    = 0    # how many consecutive reachN.png loaded (0..3)
$script:reachUseSeq  = $false
$script:slipDragging = $false
$script:slipGrabX    = 0.0
$script:slipGrabY    = 0.0
$script:slipHomeL    = 122.0
$script:slipHomeT    = 200.0
$script:reachSlip    = $false
$script:reachAmt     = 0.0

# ---- XAML ----
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Topmost="True" ShowInTaskbar="False" ResizeMode="NoResize"
        SizeToContent="Manual" Width="204" Height="250" Title="Pangdun">
  <Window.Resources>
    <Style TargetType="ContextMenu">
      <Setter Property="Background" Value="#FFFDF6"/>
      <Setter Property="BorderBrush" Value="#19C8B9"/>
      <Setter Property="BorderThickness" Value="2.5"/>
      <Setter Property="Padding" Value="6"/>
      <Setter Property="Foreground" Value="#794F27"/>
      <Setter Property="FontFamily" Value="Nunito, Microsoft YaHei UI"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ContextMenu">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="16" Padding="{TemplateBinding Padding}">
              <Border.Effect><DropShadowEffect Color="#3D3428" Opacity="0.24" BlurRadius="14" ShadowDepth="3"/></Border.Effect>
              <StackPanel IsItemsHost="True" KeyboardNavigation.DirectionalNavigation="Cycle"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="MenuItem">
      <Setter Property="Foreground" Value="#794F27"/>
      <Setter Property="Padding" Value="14,7"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="MenuItem">
            <Border x:Name="bd" Background="Transparent" CornerRadius="12" Padding="{TemplateBinding Padding}" Margin="0,1">
              <ContentPresenter ContentSource="Header" RecognizesAccessKey="True" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsHighlighted" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#C9F0EB"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="Separator">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Separator">
            <Border Height="2" Background="#EAE3D4" Margin="8,4" CornerRadius="1"/>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <Grid x:Name="root">
    <Ellipse x:Name="glow" Width="124" Height="50" HorizontalAlignment="Center"
             VerticalAlignment="Bottom" Margin="0,0,0,6" Opacity="0">
      <Ellipse.Effect><BlurEffect Radius="26"/></Ellipse.Effect>
    </Ellipse>
    <Grid x:Name="petWrap" Panel.ZIndex="0" HorizontalAlignment="Center" VerticalAlignment="Bottom"
          Margin="0,0,0,6" RenderTransformOrigin="0.5,1">
      <Grid.RenderTransform>
        <TransformGroup>
          <ScaleTransform x:Name="petScale" ScaleX="1" ScaleY="1"/>
          <TranslateTransform x:Name="petTrans" X="0" Y="0"/>
        </TransformGroup>
      </Grid.RenderTransform>
      <!-- two stacked layers: petLow = current frame, petHigh = next frame faded in (runtime tweening) -->
      <Image x:Name="petLow"  Height="182" HorizontalAlignment="Center" VerticalAlignment="Bottom"/>
      <Image x:Name="petHigh" Height="182" HorizontalAlignment="Center" VerticalAlignment="Bottom" Opacity="0"/>
    </Grid>
    <StackPanel x:Name="bubble" Visibility="Collapsed" HorizontalAlignment="Center"
                VerticalAlignment="Top" Margin="0,8,0,0" RenderTransformOrigin="0.5,1" Panel.ZIndex="6">
      <StackPanel.RenderTransform><ScaleTransform x:Name="bubScale" ScaleX="1" ScaleY="1"/></StackPanel.RenderTransform>
      <Border x:Name="bubBody" CornerRadius="20" Background="#FFFDF6" BorderBrush="#19C8B9" BorderThickness="2.5">
        <Border.Effect><DropShadowEffect Color="#3D3428" Opacity="0.18" BlurRadius="12" ShadowDepth="3"/></Border.Effect>
        <StackPanel Orientation="Horizontal" VerticalAlignment="Center" Margin="13,6,15,6">
          <Grid Width="34" VerticalAlignment="Center">
            <StackPanel x:Name="dots" Orientation="Horizontal" HorizontalAlignment="Center">
              <Ellipse x:Name="d0" Width="8" Height="8" Margin="2.5,0" Fill="#19C8B9"/>
              <Ellipse x:Name="d1" Width="8" Height="8" Margin="2.5,0" Fill="#19C8B9"/>
              <Ellipse x:Name="d2" Width="8" Height="8" Margin="2.5,0" Fill="#19C8B9"/>
            </StackPanel>
            <Polyline x:Name="check" Visibility="Collapsed" Points="4,11 11,18 26,2"
                      Stroke="#5A9E1E" StrokeThickness="4" StrokeStartLineCap="Round"
                      StrokeEndLineCap="Round" StrokeLineJoin="Round" HorizontalAlignment="Center"/>
          </Grid>
          <TextBlock x:Name="bubText" FontFamily="Nunito, Microsoft YaHei UI" FontSize="14" FontWeight="SemiBold"
                     Foreground="#794F27" VerticalAlignment="Center" Margin="6,0,0,0"/>
        </StackPanel>
      </Border>
      <Ellipse x:Name="tail1" Width="14" Height="14" HorizontalAlignment="Center" Margin="0,3,0,0"
               Fill="#FFFDF6" Stroke="#19C8B9" StrokeThickness="2.5"/>
      <Ellipse x:Name="tail2" Width="8" Height="8" HorizontalAlignment="Center" Margin="0,2,0,0"
               Fill="#FFFDF6" Stroke="#19C8B9" StrokeThickness="2.5"/>
    </StackPanel>
    <!-- draggable slipper: last in tree + high ZIndex so it always paints on top of the dog -->
    <Image x:Name="slipImg" Width="72" Height="32" Panel.ZIndex="80"
           HorizontalAlignment="Left" VerticalAlignment="Top"
           Margin="122,200,0,0" Cursor="Hand" IsHitTestVisible="True" Opacity="1"
           RenderOptions.BitmapScalingMode="Fant"/>
  </Grid>
</Window>
'@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [System.Windows.Markup.XamlReader]::Load($reader)

# ---- Find elements ----
$petLow   = $window.FindName('petLow')
$petHigh  = $window.FindName('petHigh')
$petTrans = $window.FindName('petTrans')
$petScale = $window.FindName('petScale')
$glow     = $window.FindName('glow')
$bubble   = $window.FindName('bubble')
$bubBody  = $window.FindName('bubBody')
$bubText  = $window.FindName('bubText')
$bubScale = $window.FindName('bubScale')
$tail1    = $window.FindName('tail1')
$tail2    = $window.FindName('tail2')
$dots     = $window.FindName('dots')
$check    = $window.FindName('check')
$d = @($window.FindName('d0'), $window.FindName('d1'), $window.FindName('d2'))
$slipImg  = $window.FindName('slipImg')

# ---- Load image frames ----
function Load-Img($file) {
    $p = Join-Path $petDir $file
    if (-not (Test-Path $p)) { return $null }
    try {
        # StreamSource avoids flaky file:// URI handling on some Windows locales/paths.
        $bytes = [System.IO.File]::ReadAllBytes($p)
        $ms = New-Object System.IO.MemoryStream(,$bytes)
        $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
        $bmp.BeginInit()
        $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bmp.StreamSource = $ms
        $bmp.EndInit()
        $bmp.Freeze()
        $ms.Dispose()
        return $bmp
    } catch { return $null }
}
$base = Load-Img 'pangdun.png'
$images = @{ idle = $base }
$frameFiles = [ordered]@{
    blink = 'pangdun_blink.png'; look = 'pangdun_look.png'; think = 'pangdun_think.png'
    happy = 'pangdun_happy.png'; hold = 'pangdun_hold.png'; worry = 'pangdun_worry.png'
}
foreach ($k in $frameFiles.Keys) {
    $im = Load-Img $frameFiles[$k]; if (-not $im) { $im = $base }
    $images[$k] = $im
}
# load however many walk frames exist (pangdun_walk1.png, walk2, ...)
$script:walkCount = 0
for ($i = 1; $i -le 12; $i++) {
    $im = Load-Img ("pangdun_walk{0}.png" -f $i)
    if ($im) { $images["walk$i"] = $im; $script:walkCount = $i } else { break }
}
if ($script:walkCount -eq 0) { $images['walk1'] = $base; $script:walkCount = 1 }
# 3-frame "reach for slipper" cycle (optional assets); missing -> fall back to look when reachSlip
for ($i = 1; $i -le 3; $i++) {
    $im = Load-Img ("pangdun_reach{0}.png" -f $i)
    if ($im) { $images["reach$i"] = $im; $script:reachCount = $i } else { break }
}
$script:reachUseSeq = ($script:reachCount -ge 1)
$petLow.Source = $images['idle']
$slipBmp = Load-Img 'pangdun_slipper.png'
if ($slipBmp) {
    $slipImg.Source = $slipBmp
    $slipImg.Visibility = 'Visible'
} else {
    $slipImg.Source = $null
    $slipImg.Visibility = 'Visible'
}

function Slip-NearHome {
    $m = $slipImg.Margin
    return (([math]::Abs([double]$m.Left - $script:slipHomeL) -lt 14.0) -and ([math]::Abs([double]$m.Top - $script:slipHomeT) -lt 14.0))
}

# ---- Approval option box (separate borderless window above the pet) ----
[xml]$askXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Topmost="True" ShowInTaskbar="False" ResizeMode="NoResize"
        SizeToContent="WidthAndHeight" Title="PangdunAsk">
  <Window.Resources>
    <Style x:Key="pill" TargetType="Button">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="FontFamily" Value="Nunito, Microsoft YaHei UI"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Padding" Value="18,7"/>
      <Setter Property="Margin" Value="8,0,0,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="SnapsToDevicePixels" Value="True"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="pb" CornerRadius="13" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}">
              <Border.Effect><DropShadowEffect Color="#3D3428" Opacity="0.20" BlurRadius="6" ShadowDepth="2"/></Border.Effect>
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="pb" Property="Opacity" Value="0.88"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="pb" Property="Opacity" Value="0.72"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <Border CornerRadius="18" Background="#FFFDF6" BorderBrush="#19C8B9" BorderThickness="2.5" Padding="15,13" MaxWidth="400">
    <Border.Effect><DropShadowEffect Color="#3D3428" Opacity="0.30" BlurRadius="18" ShadowDepth="4"/></Border.Effect>
    <StackPanel>
      <StackPanel Orientation="Horizontal">
        <TextBlock Text="&#x1F43E;" FontSize="14" VerticalAlignment="Center" Margin="0,0,6,0"/>
        <TextBlock x:Name="askTitle" FontFamily="Nunito, Microsoft YaHei UI" FontSize="13.5"
                   FontWeight="Bold" Foreground="#794F27" VerticalAlignment="Center"/>
      </StackPanel>
      <Border CornerRadius="9" Background="#F1EAD9" Margin="0,9,0,11" Padding="10,7">
        <TextBlock x:Name="askCmd" FontFamily="Consolas, Cascadia Mono, Courier New" FontSize="12"
                   Foreground="#5A4632" TextWrapping="Wrap" MaxHeight="58" TextTrimming="CharacterEllipsis"/>
      </Border>
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
        <Button x:Name="btnDeny"  Style="{StaticResource pill}" Background="#B9AE9C" IsCancel="True"/>
        <Button x:Name="btnAllow" Style="{StaticResource pill}" Background="#6FBA2C" IsDefault="True"/>
      </StackPanel>
    </StackPanel>
  </Border>
</Window>
'@
$askReader = New-Object System.Xml.XmlNodeReader $askXaml
$askWin   = [System.Windows.Markup.XamlReader]::Load($askReader)
$askTitle = $askWin.FindName('askTitle')
$askCmd   = $askWin.FindName('askCmd')
$btnAllow = $askWin.FindName('btnAllow')
$btnDeny  = $askWin.FindName('btnDeny')
$askTitle.Text   = $TXT_ASK
$btnAllow.Content = $TXT_RUN
$btnDeny.Content  = $TXT_SKIP

function Position-Ask {
    try {
        $askWin.UpdateLayout()
        $aw = $askWin.ActualWidth;  if ($aw -le 1) { $aw = 320 }
        $ah = $askWin.ActualHeight; if ($ah -le 1) { $ah = 130 }
        $cx   = $window.Left + ($window.Width / 2)
        $left = $cx - ($aw / 2)
        $top  = $window.Top - $ah + 4
        $wa   = [System.Windows.SystemParameters]::WorkArea
        if ($top -lt $wa.Top) { $top = $window.Top + 10 }
        if ($left -lt $wa.Left) { $left = $wa.Left + 4 }
        if (($left + $aw) -gt $wa.Right) { $left = $wa.Right - $aw - 4 }
        $askWin.Left = $left; $askWin.Top = $top
    } catch {}
}

function Resolve-Ask($decision) {
    try { ('{0}|{1}' -f $script:askId, $decision) | Set-Content -Path $respFile -Encoding UTF8 -Force } catch {}
    try { $askWin.Hide() } catch {}
    $script:askActive = $false
    if ($decision -eq 'allow') { Trigger-React }
}
$btnAllow.Add_Click({ Resolve-Ask 'allow' })
$btnDeny.Add_Click({ Resolve-Ask 'deny' })
# keyboard: Enter = run, Esc = skip
$askWin.Add_KeyDown({
    param($s, $e)
    if ($e.Key -eq [System.Windows.Input.Key]::Enter -or $e.Key -eq [System.Windows.Input.Key]::Return) {
        Resolve-Ask 'allow'; $e.Handled = $true
    } elseif ($e.Key -eq [System.Windows.Input.Key]::Escape) {
        Resolve-Ask 'deny'; $e.Handled = $true
    }
})

# ---- State accent colour ----
function Get-Accent($s) {
    switch ($s) {
        'thinking' { return [System.Windows.Media.Color]::FromRgb(25,200,185) }   # mint #19C8B9
        'approval' { return [System.Windows.Media.Color]::FromRgb(232,158,40) }   # amber
        'blocked'  { return [System.Windows.Media.Color]::FromRgb(222,76,60) }    # red
        'tooling'  { return [System.Windows.Media.Color]::FromRgb(70,130,220) }   # blue
        'editing'  { return [System.Windows.Media.Color]::FromRgb(70,130,220) }   # blue
        'running'  { return [System.Windows.Media.Color]::FromRgb(232,158,40) }   # amber
        'testing'  { return [System.Windows.Media.Color]::FromRgb(150,96,210) }   # violet
        'done'     { return [System.Windows.Media.Color]::FromRgb(111,186,44) }   # grass #6FBA2C
        'error'    { return [System.Windows.Media.Color]::FromRgb(222,76,60) }    # red
        default    { return [System.Windows.Media.Color]::FromRgb(217,179,140) }  # warm tan
    }
}

# busy = agent actively working (animated dots, gentle sway)
function Is-Busy($s) { return ($s -eq 'thinking' -or $s -eq 'tooling' -or $s -eq 'editing' -or $s -eq 'running' -or $s -eq 'testing') }

# ---- Status reader ----
function Update-State {
    try {
        if (Test-Path $statusFile) {
            $raw = (Get-Content $statusFile -Raw -ErrorAction Stop).Trim()
            if ($raw) {
                $parts = $raw.Split('|')
                $s = $parts[0].Trim()
                $t = [int64]0
                if ($parts.Length -gt 1) { [int64]::TryParse($parts[1].Trim(), [ref]$t) | Out-Null }
                $now = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
                # expirations / fall-backs
                if ($s -eq 'done'  -and ($now - $t) -gt 6)  { $s = 'idle' }
                if ($s -eq 'blocked' -and ($now - $t) -gt 8) { $s = 'thinking' }
                if ($s -eq 'error' -and ($now - $t) -gt 10) { $s = 'idle' }
                if (($s -eq 'editing' -or $s -eq 'running' -or $s -eq 'testing') -and ($now - $t) -gt 6) { $s = 'thinking' }
                if ($s -eq 'thinking' -and ($now - $t) -gt 1800) { $s = 'idle' }
                $valid = @('idle','thinking','approval','blocked','tooling','editing','running','testing','done','error')
                if ($valid -notcontains $s) { $s = 'idle' }
                $script:state = $s
            }
        }
    } catch {}

    if ($script:state -ne $script:prevState) {
        $script:prevState = $script:state
        # a real agent state change cancels any pending reminder bubble
        if ($script:state -ne 'idle') { $script:remindKind = '' }
        $acc   = Get-Accent $script:state
        $brush = New-Object System.Windows.Media.SolidColorBrush $acc
        $glow.Fill = $brush
        if ($script:state -eq 'idle') {
            if (-not $script:remindKind) { $bubble.Visibility = 'Collapsed' }
        } else {
            $bubble.Visibility = 'Visible'
            $bubBody.BorderBrush = $brush
            $tail1.Stroke = $brush
            $tail2.Stroke = $brush
            $script:bubShown = $script:tick
            $bubText.Text = switch ($script:state) {
                'thinking' { $TXT_THINK }
                'approval' { $TXT_APPROVAL }
                'blocked'  { $TXT_BLOCKED }
                'tooling'  { $TXT_TOOLING }
                'editing'  { $TXT_EDIT }
                'running'  { $TXT_RUNCMD }
                'testing'  { $TXT_TEST }
                'done'     { $TXT_DONE }
                'error'    { $TXT_ERR }
                default    { '' }
            }
            if (Is-Busy $script:state) {
                $dots.Visibility = 'Visible'; $check.Visibility = 'Collapsed'
                foreach ($e in $d) { $e.Fill = $brush }
            } elseif ($script:state -eq 'done') {
                $dots.Visibility = 'Collapsed'; $check.Visibility = 'Visible'
            } else {   # approval / blocked / error: no dots or check
                $dots.Visibility = 'Collapsed'; $check.Visibility = 'Collapsed'
            }
            $script:bounce = $(if ($script:state -eq 'done') { 18.0 } elseif ($script:state -eq 'error' -or $script:state -eq 'blocked') { 6.0 } else { 10.0 })
        }
    }
}

# ---- Pop a transient reminder bubble (pomodoro break / idle-stretch) ----
function Fire-Reminder($kind) {
    $script:remindKind  = $kind
    $script:remindUntil = $script:tick + 360         # ~6s
    $acc = $(if ($kind -eq 'pomo') { [System.Windows.Media.Color]::FromRgb(232,76,60) } else { [System.Windows.Media.Color]::FromRgb(232,158,40) })
    $brush = New-Object System.Windows.Media.SolidColorBrush $acc
    $glow.Fill = $brush
    $bubble.Visibility = 'Visible'
    $bubBody.BorderBrush = $brush; $tail1.Stroke = $brush; $tail2.Stroke = $brush
    $dots.Visibility = 'Collapsed'; $check.Visibility = 'Collapsed'
    $bubText.Text = $(if ($kind -eq 'pomo') { $TXT_BREAK } else { $TXT_STRETCH })
    $script:bubShown    = $script:tick
    $script:stretchUntil = $script:tick + 300        # ~5s stretch pose
    if ($script:bounce -lt 12.0) { $script:bounce = 12.0 }
}

# ---- Walk to the other side of the screen (walk frames face LEFT) ----
function Start-Walk {
    if ($script:walking) { return }
    $wa  = [System.Windows.SystemParameters]::WorkArea
    $mid = ($wa.Left + $wa.Right) / 2
    if ($window.Left -lt ($mid - $window.Width / 2)) {
        $script:walkTarget = $wa.Right - $window.Width - 20; $script:facing = -1   # heading right -> flip
    } else {
        $script:walkTarget = $wa.Left + 20; $script:facing = 1                     # heading left -> as drawn
    }
    $script:walking = $true
}

# ---- Click reaction: just an open-mouth happy face + tiny hop ----
function Trigger-React {
    $script:reactUntil = $script:tick + 56
    if ($script:bounce -lt 8.0) { $script:bounce = 8.0 }
}

# ---- Animation timer ----
$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(17)   # ~59fps for smoother glide / bob
$script:stepTicks = 2                                 # ticks per walk frame (~34ms, ~29fps; ~2.7 bounds/sec)
$timer.Add_Tick({
    $script:tick++
    $t = $script:tick
    if ($t % 12 -eq 0) { Update-State }

    # Legacy heartbeat retained for compatibility with older pet files.
    if ($t -ge $script:beatNext) {
        try { ([System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()).ToString() | Set-Content -Path $beatFile -Encoding ASCII -Force } catch {}
        $script:beatNext = $t + 30
    }
    # Legacy pet-owned approval UI is intentionally disabled. Codex owns approval.
    if ($false -and $t % 15 -eq 0) {
        if (Test-Path $reqFile) {
            try {
                $rraw = (Get-Content $reqFile -Raw -ErrorAction Stop).Trim()
                if ($rraw) {
                    $rp  = $rraw.Split('|', 3)
                    $rid = $rp[0]
                    if ($rid -ne $script:askId) {
                        $script:askId = $rid
                        $askCmd.Text  = $(if ($rp.Length -ge 3) { $rp[2] } else { '' })
                        $askWin.Show(); Position-Ask
                        try { $askWin.Activate(); $btnAllow.Focus() | Out-Null } catch {}
                        $script:askActive = $true
                        Trigger-React
                    } elseif ($script:askActive) {
                        Position-Ask
                    }
                }
            } catch {}
        } elseif ($script:askActive) {
            try { $askWin.Hide() } catch {}
            $script:askActive = $false; $script:askId = ''
        }
    }

    # frame selection: state base + blink + idle look-around
    if ($t -ge $script:nextBlink) { $script:blinkUntil = $t + 12; $script:nextBlink = $t + (Get-Random -Minimum 128 -Maximum 380) }
    $blinking = $t -lt $script:blinkUntil
    if ($script:state -eq 'idle' -and $t -ge $script:nextLook) { $script:lookUntil = $t + 120; $script:nextLook = $t + (Get-Random -Minimum 600 -Maximum 1120) }
    $looking = ($script:state -eq 'idle' -and $t -lt $script:lookUntil)
    # schedule a random slipper-carry while idle (only when toy is at home and not in use)
    if ($script:state -eq 'idle' -and -not $script:walking -and -not $script:slipDragging -and (Slip-NearHome) -and $t -ge $script:reactUntil -and $t -ge $script:nextSlipper) {
        $script:slipperUntil = $t + 240
        $script:nextSlipper  = $t + (Get-Random -Minimum 1120 -Maximum 2480)
    }

    # reach for slipper: only when slipper is clearly lifted high (Margin.Top small)
    $sm = $slipImg.Margin
    $smTop = [double]$sm.Top
    $liftHigh = $smTop -lt $script:reachYThresh
    $script:reachSlip = ($script:state -eq 'idle' -and -not $script:walking -and $t -ge $script:reactUntil) -and (
        ($script:slipDragging -and $liftHigh) -or ((-not (Slip-NearHome)) -and $liftHigh))
    $script:reachAmt = 0.0
    if ($script:reachSlip) { $script:reachAmt = [math]::Min(28.0, [math]::Max(0.0, ($script:reachYThresh - $smTop) * 0.42)) }

    # ---- frame selection (priority: walk > click react > stretch > reach slipper > random slipper > state/blink/look) ----
    $frame = switch ($script:state) {
        'thinking' { 'think' }
        'approval' { 'worry' }
        'blocked'  { 'worry' }
        'tooling'  { 'think' }
        'editing'  { 'look' }
        'running'  { 'think' }
        'testing'  { 'think' }
        'done'     { 'happy' }
        'error'    { 'worry' }
        default    { 'idle' }
    }
    # blink / look-around only while idle or thinking (keep worry/edit poses stable)
    if (($script:state -eq 'idle' -or $script:state -eq 'thinking') -and -not $script:reachSlip) {
        if ($blinking)    { $frame = 'blink' }
        elseif ($looking) { $frame = 'look' }
    }
    if ($script:walking) {
        # hard-cut playback of the 11-frame bound cycle (no crossfade -> no ghosting)
        $idx = ([int][math]::Floor($t / $script:stepTicks)) % $script:walkCount + 1
        $wf  = "walk$idx"
        if ($wf -ne $script:curFrame) { $petLow.Source = $images[$wf]; $script:curFrame = $wf }
        if ($petHigh.Opacity -ne 0.0) { $petHigh.Opacity = 0.0 }
    }
    else {
        if ($t -lt $script:reactUntil) { $frame = 'happy' }
        elseif ($t -lt $script:stretchUntil) { $frame = 'happy' }
        elseif ($script:reachSlip) {
            if ($script:reachUseSeq) {
                $ri = ([int][math]::Floor($t / $script:reachStepTicks)) % $script:reachCount + 1
                $rf = "reach$ri"
                if ($rf -ne $script:curFrame) { $petLow.Source = $images[$rf]; $script:curFrame = $rf }
                $frame = $rf
            } else {
                $frame = 'look'
            }
        }
        elseif ($script:state -eq 'idle' -and $t -lt $script:slipperUntil) { $frame = 'hold' }
        if ($frame -ne $script:curFrame) { $petLow.Source = $images[$frame]; $script:curFrame = $frame }
        if ($petHigh.Opacity -ne 0.0) { $petHigh.Opacity = 0.0 }
    }

    # ---- pomodoro / idle-stretch reminders (wall-clock; only fire when calm) ----
    if ($t % 30 -eq 0) {
        $nowSec = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        $calm   = ($script:state -eq 'idle' -and -not $script:walking -and -not $script:askActive -and -not $script:slipDragging -and $t -ge $script:reactUntil)
        if ($script:pomoActive -and $nowSec -ge $script:pomoEndSec) {
            if ($calm) { $script:pomoActive = $false; Fire-Reminder 'pomo' }
            else { $script:pomoEndSec = $nowSec + 60 }   # wait for a calm moment
        }
        if ($script:sedOn -and $nowSec -ge $script:sedNextSec) {
            if ($calm) { Fire-Reminder 'sed'; $script:sedNextSec = $nowSec + 2700 }
            else { $script:sedNextSec = $nowSec + 120 }
        }
    }
    # retire a finished reminder bubble
    if ($script:remindKind -and $t -ge $script:remindUntil) {
        $script:remindKind = ''
        if ($script:state -eq 'idle') { $bubble.Visibility = 'Collapsed' }
    }

    # walk across the screen (random in idle, or via menu)
    if (-not $script:walking -and $script:state -eq 'idle' -and -not $script:slipDragging -and (Slip-NearHome) -and $t -ge $script:reactUntil -and $t -ge $script:slipperUntil -and $t -ge $script:nextWalk -and -not $script:remindKind) {
        Start-Walk; $script:nextWalk = $t + (Get-Random -Minimum 5600 -Maximum 10400)
    }

    # walking: hop arc + eased horizontal speed (slow on contact, fast airborne)
    $walkArc = 0.0
    if ($script:walking) {
        $cycLen  = $script:stepTicks * $script:walkCount
        $ph      = (($t % $cycLen) / [double]$cycLen)           # 0..1 over one stride
        $walkArc = [math]::Sin($ph * [math]::PI)                # 0 at contact, 1 mid-air
        $speed   = 3.2 + 4.2 * $walkArc                         # ~2.4x faster, so feet match ground (no skating)
        $diff    = $script:walkTarget - $window.Left
        if ([math]::Abs($diff) -le $speed) { $window.Left = $script:walkTarget; $script:walking = $false; $script:facing = 1; $script:nextSlipper = $t + 480; Save-Pos }
        else { $window.Left += $speed * [math]::Sign($diff) }
    }

    # breathing + trot bob + hop
    $breathe = [math]::Sin($t * 0.035)
    if ($script:walking) { $bob = -$walkArc * 7.0 } else { $bob = $breathe * 3.0 }
    $hop = 0.0
    if ($script:bounce -gt 0.1) {
        $hop = -[math]::Abs([math]::Sin($t * 0.125)) * $script:bounce
        $script:bounce = $script:bounce * 0.964
    }
    $reachBob = 0.0
    $reachWx  = 0.0
    if ($script:reachSlip) {
        $reachBob = -$script:reachAmt
        $reachWx  = [math]::Sin($t * 0.21) * (1.2 + $script:reachAmt * 0.05)
    }
    $petTrans.Y = $bob + $hop + $reachBob
    $sway = 0.0
    if (Is-Busy $script:state) { $sway = [math]::Sin($t * 0.1125) * 2.5 }
    $petTrans.X = $sway + $reachWx
    if ($script:walking) {
        $petScale.ScaleY = 1.0 + $walkArc * 0.05          # stretch tall mid-air
        $petScale.ScaleX = $script:facing * (1.0 - $walkArc * 0.035)
    } elseif ($t -lt $script:stretchUntil) {
        $sp  = 1.0 - (($script:stretchUntil - $t) / 300.0)               # 0..1 progress
        $env = [math]::Sin([math]::Max(0.0, [math]::Min(1.0, $sp)) * [math]::PI)  # 0..1..0
        $petScale.ScaleY = 1.0 + 0.16 * $env              # reach up tall
        $petScale.ScaleX = $script:facing * (1.0 - 0.09 * $env)
    } elseif ($script:reachSlip) {
        $rr = $script:reachAmt / 28.0
        $petScale.ScaleY = 1.0 + 0.10 * $rr + $breathe * 0.02
        $petScale.ScaleX = $script:facing * (1.0 - 0.06 * $rr - $breathe * 0.015)
    } else {
        $petScale.ScaleY = 1.0 + $breathe * 0.02
        $petScale.ScaleX = $script:facing * (1.0 - $breathe * 0.015)
    }

    # glow pulse
    if ($script:state -eq 'idle') { $glow.Opacity = 0.16 + 0.06 * [math]::Sin($t * 0.035) }
    else { $glow.Opacity = 0.30 + 0.10 * [math]::Sin($t * 0.075) }

    # bubble pop-in (scale + fade with slight overshoot) and dots
    if ($bubble.Visibility -eq 'Visible') {
        $age = $t - $script:bubShown
        if ($age -lt 40) {
            $grow = 0.7 + 0.3 * [math]::Min(1.0, $age / 16.0)
            $over = 1.0 + 0.12 * [math]::Sin([math]::Min(1.0, $age / 36.0) * [math]::PI)
            $sc = $grow * $over
            $bubScale.ScaleX = $sc; $bubScale.ScaleY = $sc
            $bubble.Opacity  = [math]::Min(1.0, $age / 16.0)
        } else { $bubScale.ScaleX = 1.0; $bubScale.ScaleY = 1.0; $bubble.Opacity = 1.0 }

        if (Is-Busy $script:state) {
            $active = [int](($t / 16) % 3)
            for ($i = 0; $i -lt 3; $i++) { $d[$i].Opacity = $(if ($i -eq $active) { 1.0 } else { 0.35 }) }
        }
    }
})

# ---- Position (saved, else bottom-right of primary work area) ----
$wa = [System.Windows.SystemParameters]::WorkArea
$defLeft = $wa.Right  - $window.Width  - 20
$defTop  = $wa.Bottom - $window.Height - 20
$placed = $false
if (Test-Path $posFile) {
    try {
        $p = (Get-Content $posFile -Raw).Trim().Split(',')
        $lx = [double]$p[0]; $ly = [double]$p[1]
        if ($lx -ge $wa.Left -and $ly -ge $wa.Top -and $lx -lt ($wa.Right - 30) -and $ly -lt ($wa.Bottom - 30)) {
            $window.Left = $lx; $window.Top = $ly; $placed = $true
        }
    } catch {}
}
if (-not $placed) { $window.Left = $defLeft; $window.Top = $defTop }

function Save-Pos { try { ("{0},{1}" -f [int]$window.Left, [int]$window.Top) | Set-Content -Path $posFile -Encoding ASCII } catch {} }

# ---- Draggable slipper toy (grab with mouse; lift -> dog reaches up) ----
$slipImg.Add_MouseLeftButtonDown({
    param($s, $e)
    $e.Handled = $true
    $pt = $e.GetPosition($window)
    $m = $slipImg.Margin
    $script:slipGrabX = $pt.X - [double]$m.Left
    $script:slipGrabY = $pt.Y - [double]$m.Top
    $script:slipDragging = $true
    try { $slipImg.CaptureMouse() | Out-Null } catch {}
})
$slipImg.Add_MouseMove({
    param($s, $e)
    if (-not $script:slipDragging) { return }
    $pt = $e.GetPosition($window)
    $nw = $pt.X - $script:slipGrabX
    $nth = $pt.Y - $script:slipGrabY
    try { $slipImg.UpdateLayout() } catch {}
    $sw = [double]$slipImg.ActualWidth; $sh = [double]$slipImg.ActualHeight
    if ($sw -lt 4) { $sw = 72.0 }
    if ($sh -lt 4) { $sh = 32.0 }
    if ($nw -lt 0) { $nw = 0 }
    if ($nth -lt 0) { $nth = 0 }
    $mr = [double]$window.ActualWidth; $mb = [double]$window.ActualHeight
    if ($mr -lt 50) { $mr = 204.0 }
    if ($mb -lt 50) { $mb = 250.0 }
    if (($nw + $sw) -gt $mr) { $nw = $mr - $sw }
    if (($nth + $sh) -gt $mb) { $nth = $mb - $sh }
    $slipImg.Margin = New-Object System.Windows.Thickness($nw, $nth, 0, 0)
})
$slipImg.Add_MouseLeftButtonUp({
    param($s, $e)
    if (-not $script:slipDragging) { return }
    try { $slipImg.UpdateLayout() } catch {}
    $m = $slipImg.Margin
    $sw = [double]$slipImg.ActualWidth; $sh = [double]$slipImg.ActualHeight
    if ($sw -lt 4) { $sw = 72.0 }
    if ($sh -lt 4) { $sh = 32.0 }
    $cx = [double]$m.Left + ($sw * 0.5)
    $cy = [double]$m.Top + ($sh * 0.5)
    $hx = 102.0; $hy = 108.0
    $dx = $cx - $hx; $ddy = $cy - $hy
    $caught = (($dx * $dx + $ddy * $ddy) -lt 1760)
    $script:slipDragging = $false
    try { $slipImg.ReleaseMouseCapture() } catch {}
    if ($caught) {
        Trigger-React
        $script:slipperUntil = $script:tick + 220
        $slipImg.Margin = New-Object System.Windows.Thickness($script:slipHomeL, $script:slipHomeT, 0, 0)
    }
})
$slipImg.Add_LostMouseCapture({
    if ($script:slipDragging) { $script:slipDragging = $false }
})

# ---- Click = bark, drag = move ----
$window.Add_MouseLeftButtonDown({
    $sx = $window.Left; $sy = $window.Top
    try { $window.DragMove() } catch {}
    $moved = [math]::Abs($window.Left - $sx) + [math]::Abs($window.Top - $sy)
    if ($moved -lt 4) { Trigger-React } else { Save-Pos }
})

# ---- Right-click menu ----
$cm = New-Object System.Windows.Controls.ContextMenu
$miBark = New-Object System.Windows.Controls.MenuItem; $miBark.Header = 'Pet me'
$miBark.Add_Click({ Trigger-React })
$miWalk = New-Object System.Windows.Controls.MenuItem; $miWalk.Header = 'Take a walk'
$miWalk.Add_Click({ Start-Walk })
# --- pomodoro timer item ---
$miPomo = New-Object System.Windows.Controls.MenuItem
function Refresh-PomoHeader {
    if ($script:pomoActive) {
        $now = [System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        $rem = [math]::Max(0, [int][math]::Ceiling(($script:pomoEndSec - $now) / 60.0))
        $miPomo.Header = (-join ($TXT_POMOX, ' (', [string]$rem, ' ', $TXT_MIN, ')'))
    } else {
        $miPomo.Header = $TXT_POMO
    }
}
Refresh-PomoHeader
$miPomo.Add_Click({
    if ($script:pomoActive) {
        $script:pomoActive = $false
    } else {
        $script:pomoEndSec = ([System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) + 1500   # 25 min
        $script:pomoActive = $true
    }
    Refresh-PomoHeader
})

# --- idle-stretch reminder toggle ---
$miSed = New-Object System.Windows.Controls.MenuItem
function Refresh-SedHeader {
    $mark = $(if ($script:sedOn) { [char]0x25CF } else { [char]0x25CB })
    $miSed.Header = (-join ($mark, ' ', $TXT_SED))
}
Refresh-SedHeader
$miSed.Add_Click({
    $script:sedOn = -not $script:sedOn
    if ($script:sedOn) { $script:sedNextSec = ([System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) + 2700 }
    Refresh-SedHeader
})

$miApprove = New-Object System.Windows.Controls.MenuItem
function Refresh-ApproveHeader {
    $on   = Test-Path $onFile
    $mark = $(if ($on) { [char]0x25CF } else { [char]0x25CB })   # filled / hollow dot
    $miApprove.Header = (-join ($mark, ' ', $TXT_TAKE))
}
Refresh-ApproveHeader
$miApprove.Add_Click({
    if (Test-Path $onFile) {
        Remove-Item $onFile -ErrorAction SilentlyContinue
        if ($script:askActive) { try { $askWin.Hide() } catch {}; $script:askActive = $false; $script:askId = '' }
    } else {
        try { 'on' | Set-Content -Path $onFile -Encoding ASCII -Force } catch {}
    }
    Refresh-ApproveHeader
})
$miReset = New-Object System.Windows.Controls.MenuItem; $miReset.Header = 'Reset position'
$miReset.Add_Click({
    $window.Left = $defLeft; $window.Top = $defTop; Save-Pos
    $slipImg.Margin = New-Object System.Windows.Thickness($script:slipHomeL, $script:slipHomeT, 0, 0)
})
$miExit  = New-Object System.Windows.Controls.MenuItem; $miExit.Header = 'Exit pet'
$miExit.Add_Click({ $window.Close() })
$cm.Items.Add($miBark)  | Out-Null
$cm.Items.Add($miWalk)  | Out-Null
$cm.Items.Add((New-Object System.Windows.Controls.Separator)) | Out-Null
$cm.Items.Add($miPomo)  | Out-Null
$cm.Items.Add($miSed)   | Out-Null
$cm.Items.Add((New-Object System.Windows.Controls.Separator)) | Out-Null
$cm.Items.Add($miReset) | Out-Null
$cm.Items.Add($miExit)  | Out-Null
$cm.Add_Opened({ Refresh-PomoHeader; Refresh-SedHeader })
$window.ContextMenu = $cm

# ---- Run ----
# Use an Application run loop (not ShowDialog) so the approval option box is a
# fully interactive sibling window -- ShowDialog would disable it.
$window.Add_Loaded({ Update-State; $timer.Start() })
$window.Add_Closed({ $timer.Stop(); Save-Pos; try { $askWin.Close() } catch {}; try { Remove-Item $beatFile -ErrorAction SilentlyContinue } catch {}; try { $mutex.ReleaseMutex() } catch {} })
$app = New-Object System.Windows.Application
$app.ShutdownMode = [System.Windows.ShutdownMode]::OnMainWindowClose
$app.Run($window) | Out-Null
