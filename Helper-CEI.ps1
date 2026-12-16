param(
    [string]$BatPath,
    [string]$Flag, [switch]$GameTest
)

$ErrorActionPreference = 'Stop'
if ($GameTest) { $Flag=$null; $BatPath=Join-Path $PSScriptRoot "ComfyUI-Easy-Install.bat" }

if (!$GameTest -and -not $Flag) {
    $entry = if ($BatPath) { $BatPath } else { Join-Path $PSScriptRoot 'ComfyUI-Easy-Install.bat' }
    if (Test-Path -LiteralPath $entry) {
        Start-Process -FilePath $entry -WorkingDirectory (Split-Path -Parent $entry)
    }
    exit 0
}

function Write-FailFlag {
    if ($Flag) { try { [IO.File]::WriteAllText("$Flag.fail", 'fail') } catch { } }
}

try {
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml
} catch {
    Write-FailFlag
    exit 1
}

if (-not $BatPath) { $BatPath = Join-Path $PSScriptRoot 'ComfyUI-Easy-Install.bat' }
$BatPath    = [IO.Path]::GetFullPath($BatPath)
$BaseDir    = Split-Path -Parent $BatPath
$LogPath    = Join-Path $BaseDir 'ComfyUI-Easy-Install.log'
$InstallDir = Join-Path $BaseDir 'ComfyUI-Easy-Install'
$LauncherLnk = Join-Path $InstallDir 'ComfyUI-EZi Launcher.lnk'
$EscRegex   = "$([char]27)\[[0-9;?]*[A-Za-z]"

$AppTitle   = 'ComfyUI-Easy-Install'
$Version    = ''
$StageNames = @('Preparing', 'Python packages', 'Custom nodes', 'Finishing')
$NodeStage  = 3
$StageTotal = @{}

if ($GameTest) { $batLines=@("call :step 1 Test","call :step 2 Test","call :step 3 Test","call :step 4 Test") } else { $batLines=[IO.File]::ReadAllLines($BatPath) }
foreach ($l in $batLines) {
    $t = $l.Trim()
    if ($t -match '^set "CEI_Title=(.+)"$' -and $Matches[1] -match 'v(\d+(\.\d+)+)') { $Version = 'v' + $Matches[1] }
    elseif ($t -match '^set "CEI_STAGES=(.+)"$') { $StageNames = $Matches[1].Split('|') }
    elseif ($t -match '^set "CEI_NODE_STAGE=(\d+)"$') { $NodeStage = [int]$Matches[1] }
}
foreach ($l in $batLines) {
    $t = $l.Trim()
    $k = 0
    if ($t -match '^(?i)call\s+:step\s+(\d+)\s') { $k = [int]$Matches[1] }
    elseif ($t -match '^(?i)call\s+:get_node\s') { $k = $NodeStage }
    if ($k -gt 0) {
        if ($StageTotal.ContainsKey($k)) { $StageTotal[$k]++ } else { $StageTotal[$k] = 1 }
    }
}
$GrandTotal = 0
foreach ($v in $StageTotal.Values) { $GrandTotal += $v }

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="ComfyUI-Easy-Install" SizeToContent="WidthAndHeight"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="CanMinimize" WindowStartupLocation="CenterScreen"
        FontFamily="Segoe UI" FontSize="13" Foreground="#EDF3FF"
        UseLayoutRounding="True" TextOptions.TextFormattingMode="Display">
  <Window.TaskbarItemInfo>
    <TaskbarItemInfo/>
  </Window.TaskbarItemInfo>
  <Window.Resources>
    <Style TargetType="ProgressBar">
      <Setter Property="Height" Value="8"/>
      <Setter Property="Minimum" Value="0"/>
      <Setter Property="Maximum" Value="100"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ProgressBar">
            <Grid>
              <Border x:Name="PART_Track" CornerRadius="5" Background="#22374B"/>
              <Border x:Name="PART_Indicator" CornerRadius="5" HorizontalAlignment="Left" Background="{TemplateBinding Foreground}"/>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#EDF3FF"/>
      <Setter Property="Background" Value="#22374B"/>
      <Setter Property="BorderBrush" Value="#304659"/>
      <Setter Property="Padding" Value="18,7"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid>
              <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="7"/>
              <Border x:Name="Hover" Background="White" Opacity="0" CornerRadius="7"/>
              <ContentPresenter Margin="{TemplateBinding Padding}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Hover" Property="Opacity" Value="0.07"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="Hover" Property="Opacity" Value="0.14"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnPrimary" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#82DFCD"/>
      <Setter Property="BorderBrush" Value="#82DFCD"/>
      <Setter Property="Foreground" Value="#09232D"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
    </Style>
    <Style x:Key="ChromeBtn" TargetType="Button">
      <Setter Property="Width" Value="38"/>
      <Setter Property="Height" Value="30"/>
      <Setter Property="Foreground" Value="#A1B3CC"/>
      <Setter Property="FontFamily" Value="Segoe MDL2 Assets"/>
      <Setter Property="FontSize" Value="10"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid Background="Transparent">
              <Border x:Name="Hover" Background="White" Opacity="0" CornerRadius="6"/>
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Hover" Property="Opacity" Value="0.08"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnDanger" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#E5534B"/>
      <Setter Property="BorderBrush" Value="#E5534B"/>
      <Setter Property="Foreground" Value="White"/>
    </Style>
    <Style x:Key="Check" TargetType="CheckBox">
      <Setter Property="Foreground" Value="#EDF3FF"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <StackPanel Orientation="Horizontal" Background="Transparent">
              <Border x:Name="Box" Width="18" Height="18" CornerRadius="5" BorderThickness="1.5" BorderBrush="#49758A" Background="Transparent" VerticalAlignment="Center">
                <TextBlock x:Name="Mark" Text="&#xE73E;" FontFamily="Segoe MDL2 Assets" FontSize="11" Foreground="#09232D"
                           HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
              </Border>
              <ContentPresenter Margin="10,0,0,0" VerticalAlignment="Center"/>
            </StackPanel>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Box" Property="Background" Value="#82DFCD"/>
                <Setter TargetName="Box" Property="BorderBrush" Value="#82DFCD"/>
                <Setter TargetName="Mark" Property="Visibility" Value="Visible"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Box" Property="BorderBrush" Value="#7B9BB6"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="PlayStyle" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#282746"/>
      <Setter Property="Foreground" Value="#C4B5FD"/>
      <Setter Property="BorderBrush" Value="#7563B5"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="PlayFace" CornerRadius="7" BorderThickness="1" Padding="{TemplateBinding Padding}"
                    BorderBrush="{TemplateBinding BorderBrush}" Background="{TemplateBinding Background}">
              <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" VerticalAlignment="Center">
              <Viewbox Width="19" Height="15" Margin="0,0,8,0">
                <Canvas Width="24" Height="18">
                  <Path Stroke="#C4B5FD" StrokeThickness="1.8" StrokeLineJoin="Round"
                        Data="M 7,2 L 17,2 Q 20,2 21,6 L 23,14 C 23,17 20,18 18,16 L 15,13 H 9 L 6,16 C 4,18 1,17 1,14 L 3,6 Q 4,2 7,2 Z"/>
                  <Path Stroke="#C4B5FD" StrokeThickness="2" Data="M 5,8 H 11 M 8,5 V 11"/>
                  <Ellipse Fill="#C4B5FD" Canvas.Left="14" Canvas.Top="8" Width="2.6" Height="2.6"/>
                  <Ellipse Fill="#C4B5FD" Canvas.Left="17" Canvas.Top="5" Width="2.6" Height="2.6"/>
                </Canvas>
              </Viewbox>
                <ContentPresenter VerticalAlignment="Center" Content="{TemplateBinding Content}"/>
              </StackPanel>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="PlayFace" Property="Background" Value="#403565"/>
                <Setter TargetName="PlayFace" Property="BorderBrush" Value="#A48AFF"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="PlayFace" Property="Background" Value="#312750"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Viewbox x:Name="Fit" Stretch="Uniform" StretchDirection="DownOnly"><Grid Width="640">
  <Border x:Name="Frame" Margin="14" CornerRadius="12" Background="#0B1926" BorderBrush="#304659" BorderThickness="1">
    <Border.Effect>
      <DropShadowEffect BlurRadius="20" ShadowDepth="0" Opacity="0.55"/>
    </Border.Effect>
    <Grid>
    <StackPanel>
      <Grid x:Name="Header" Background="Transparent" Margin="22,16,10,0">
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="Auto"/>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <Viewbox x:Name="LogoBox" Width="44" Height="34" VerticalAlignment="Center"/>
        <StackPanel Grid.Column="1" Margin="14,0,0,0" VerticalAlignment="Center">
          <TextBlock x:Name="TitleText" Text="ComfyUI-Easy-Install" FontSize="17" FontWeight="SemiBold" Foreground="White"/>
          <TextBlock x:Name="SubText" Foreground="#7B9BB6" FontSize="12"/>
        </StackPanel>
        <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Top">
          <Button x:Name="MinBtn" Style="{StaticResource ChromeBtn}" Content="&#xE921;"/>
          <Button x:Name="CloseBtn" Style="{StaticResource ChromeBtn}" Content="&#xE8BB;"/>
        </StackPanel>
      </Grid>

      <StackPanel Margin="26,22,26,22">
        <Grid>
          <TextBlock x:Name="StageText" Text="Checking the system..." FontWeight="SemiBold" Foreground="#EDF3FF"/>
          <TextBlock x:Name="StageCount" HorizontalAlignment="Right" Foreground="#EDF3FF" FontWeight="SemiBold"/>
        </Grid>
        <ProgressBar x:Name="StageBar" Margin="0,9,0,0" Foreground="#82DFCD"/>

        <Grid Margin="0,12,0,0">
          <TextBlock x:Name="CurrentText" Foreground="#A1B3CC" TextTrimming="CharacterEllipsis" Margin="0,0,60,0"/>
          <TextBlock x:Name="StepTime" HorizontalAlignment="Right" Foreground="#65768B"/>
        </Grid>
        <Grid x:Name="ActivityTrack" Height="3" Margin="0,7,0,0" ClipToBounds="True" Background="#203649">
          <Border x:Name="DlFill" HorizontalAlignment="Left" Width="0" Background="#82DFCD"/>
          <Border x:Name="Shimmer" Width="110" HorizontalAlignment="Left">
            <Border.Background>
              <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                <GradientStop Color="#0082DFCD" Offset="0"/>
                <GradientStop Color="#FF82DFCD" Offset="0.5"/>
                <GradientStop Color="#0082DFCD" Offset="1"/>
              </LinearGradientBrush>
            </Border.Background>
            <Border.RenderTransform>
              <TranslateTransform x:Name="ActX" X="-110"/>
            </Border.RenderTransform>
          </Border>
        </Grid>
        <Grid Margin="0,6,0,0">
          <TextBlock x:Name="DlText" Foreground="#7B9BB6" FontSize="12" Text=" "/>
          <TextBlock x:Name="SpeedText" HorizontalAlignment="Right" Foreground="#7B9BB6" FontSize="12"/>
        </Grid>

        <Grid Margin="0,20,0,0">
          <TextBlock Text="Overall progress" FontWeight="SemiBold" Foreground="#EDF3FF"/>
          <TextBlock x:Name="TotalCount" HorizontalAlignment="Right" FontWeight="SemiBold" Foreground="White"/>
        </Grid>
        <ProgressBar x:Name="TotalBar" Margin="0,9,0,0" Height="14">
          <ProgressBar.Foreground>
            <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
              <GradientStop Color="#70D2C3" Offset="0"/>
              <GradientStop Color="#94E4D3" Offset="1"/>
            </LinearGradientBrush>
          </ProgressBar.Foreground>
        </ProgressBar>

        <Grid Margin="0,14,0,0">
          <TextBlock x:Name="ElapsedText" Foreground="#7B9BB6"/>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
            <StackPanel x:Name="WarnBadge" Orientation="Horizontal" Visibility="Collapsed">
              <Ellipse Width="8" Height="8" Fill="#F2B544" VerticalAlignment="Center"/>
              <TextBlock x:Name="WarnText" Margin="6,0,0,0" Foreground="#F2B544"/>
            </StackPanel>
            <StackPanel x:Name="ErrBadge" Orientation="Horizontal" Visibility="Collapsed" Margin="16,0,0,0">
              <Ellipse Width="8" Height="8" Fill="#F0525B" VerticalAlignment="Center"/>
              <TextBlock x:Name="ErrText" Margin="6,0,0,0" Foreground="#F0525B"/>
            </StackPanel>
          </StackPanel>
        </Grid>

        <Border x:Name="ProblemsBox" Visibility="Collapsed" Margin="0,14,0,0" Padding="12,8" CornerRadius="8" Background="#102638" BorderBrush="#304659" BorderThickness="1">
          <ScrollViewer x:Name="ProblemsScroll" MaxHeight="110" VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="ProblemsList"/>
          </ScrollViewer>
        </Border>

        <Border x:Name="ResultBox" Visibility="Collapsed" Margin="0,14,0,0" Padding="14,12" CornerRadius="8" Background="#102638">
          <StackPanel>
            <Grid>
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="*"/>
              </Grid.ColumnDefinitions>
              <Border x:Name="ResultIcon" Width="36" Height="36" CornerRadius="18" VerticalAlignment="Top" Margin="0,0,14,0">
                <TextBlock x:Name="ResultGlyph" FontFamily="Segoe MDL2 Assets" FontSize="16" FontWeight="Bold"
                           HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Border>
              <StackPanel Grid.Column="1" VerticalAlignment="Center">
                <TextBlock x:Name="ResultText" TextWrapping="Wrap" FontWeight="SemiBold" FontSize="15"/>
                <TextBlock x:Name="HintText" TextWrapping="Wrap" Foreground="#A1B3CC" Margin="0,5,0,0" LineHeight="19" Visibility="Collapsed"/>
              </StackPanel>
            </Grid>
            <TextBox x:Name="LogTail" Visibility="Collapsed" Margin="0,10,0,0" IsReadOnly="True" BorderThickness="0"
                     Background="#09232D" Foreground="#A1B3CC" Padding="10,8" MaxHeight="190"
                     FontFamily="Cascadia Mono, Consolas" FontSize="11.5"
                     TextWrapping="NoWrap" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"/>
          </StackPanel>
        </Border>

        <Grid Margin="0,20,0,0">
          <Grid.ColumnDefinitions>
            <ColumnDefinition x:Name="LogColumn" Width="*"/>
            <ColumnDefinition x:Name="PlayColumn" Width="Auto"/>
            <ColumnDefinition x:Name="EndColumn" Width="*"/>
          </Grid.ColumnDefinitions>
          <Grid Grid.Column="1" HorizontalAlignment="Center">
            <Border x:Name="PlayGlow" Opacity="0" IsHitTestVisible="False" CornerRadius="7" Background="#A48AFF">
              <Border.Effect>
                <DropShadowEffect Color="#A48AFF" ShadowDepth="0" BlurRadius="17" Opacity="1"/>
              </Border.Effect>
            </Border>
            <Button x:Name="PlayBtn" Style="{StaticResource PlayStyle}" Content="Play while installing"/>
          </Grid>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Left">
            <Button x:Name="LogBtn" Style="{StaticResource Btn}" Content="Show log"/>
            <Button x:Name="CopyBtn" Style="{StaticResource Btn}" Content="Copy details" Margin="10,0,0,0" Visibility="Collapsed"/>
          </StackPanel>
          <StackPanel Grid.Column="2" Orientation="Horizontal" HorizontalAlignment="Right">
            <Button x:Name="FolderBtn" Style="{StaticResource Btn}" Content="Open folder" Visibility="Collapsed" Margin="0,0,10,0"/>
            <Button x:Name="LaunchBtn" Style="{StaticResource BtnPrimary}" Content="Start ComfyUI" Visibility="Collapsed" Margin="0,0,10,0"/>
            <Button x:Name="ActionBtn" Style="{StaticResource Btn}" Content="Cancel"/>
          </StackPanel>
        </Grid>
          <Border x:Name="GameSlot" Height="0" ClipToBounds="True"/>
      </StackPanel>
    </StackPanel>

    <Border x:Name="Overlay" Visibility="Collapsed" CornerRadius="12" Background="#C7050C14">
      <Border x:Name="Card" Width="430" VerticalAlignment="Center" HorizontalAlignment="Center" Padding="24,22,24,20"
              CornerRadius="12" Background="#122438" BorderBrush="#3B566F" BorderThickness="1" RenderTransformOrigin="0.5,0.5">
        <Border.RenderTransform>
          <ScaleTransform x:Name="CardScale" ScaleX="1" ScaleY="1"/>
        </Border.RenderTransform>
        <Border.Effect>
          <DropShadowEffect BlurRadius="24" ShadowDepth="0" Opacity="0.6"/>
        </Border.Effect>
        <StackPanel>
          <StackPanel Orientation="Horizontal">
            <Border Width="38" Height="38" CornerRadius="19" Background="#33291A">
              <TextBlock Text="&#xE7BA;" FontFamily="Segoe MDL2 Assets" FontSize="17" Foreground="#F2B544"
                         HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,0,0,2"/>
            </Border>
            <TextBlock Text="Stop the installation?" FontSize="16" FontWeight="SemiBold" Foreground="White"
                       VerticalAlignment="Center" Margin="14,0,0,0"/>
          </StackPanel>
          <TextBlock x:Name="DlgBody" TextWrapping="Wrap" Foreground="#A1B3CC" Margin="52,8,0,0" LineHeight="19"
                     Text="ComfyUI will not be usable. To install it later, the unfinished folder has to be removed first."/>
          <CheckBox x:Name="DelCheck" Style="{StaticResource Check}" IsChecked="True" Margin="52,16,0,0"
                    Content="Delete the unfinished 'ComfyUI-Easy-Install' folder"/>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,22,0,0">
            <Button x:Name="DlgKeep" Style="{StaticResource Btn}" Content="Continue installing" Margin="0,0,10,0"/>
            <Button x:Name="DlgStop" Style="{StaticResource BtnDanger}" Content="Stop"/>
          </StackPanel>
        </StackPanel>
      </Border>
    </Border>
    </Grid>
  </Border>
  </Grid></Viewbox>
</Window>
'@

try {
    $win = [Windows.Markup.XamlReader]::Parse($xaml)
} catch {
    Write-FailFlag
    exit 1
}

$ui = @{}
foreach ($n in 'Header','LogoBox','TitleText','SubText','MinBtn','CloseBtn','StageText','StageCount','StageBar',
               'CurrentText','StepTime','ActivityTrack','ActX','DlFill','Shimmer','DlText','SpeedText','TotalCount','TotalBar','ElapsedText','WarnText',
               'ErrText','WarnBadge','ErrBadge','HintText','CopyBtn','ResultIcon','ResultGlyph','LaunchBtn','ProblemsBox','ProblemsScroll','ProblemsList','ResultBox','ResultText','LogTail',
               'Fit','Frame','PlayBtn','PlayGlow','LogColumn','PlayColumn','EndColumn','GameSlot','LogBtn','FolderBtn','ActionBtn','Overlay','Card','CardScale','DlgBody','DelCheck','DlgKeep','DlgStop') {
    $ui[$n] = $win.FindName($n)
}

function New-Logo {
    $shapes = @(
        'F1 M48.21 45c0,1.71 0.68,3.34 1.89,4.55 1.21,1.21 2.84,1.88 4.54,1.88l6.43 0c1.71,-0 3.34,-0.68 4.55,-1.89 1.21,-1.21 1.88,-2.84 1.88,-4.54l0 -38.57c-0,-1.71 -0.68,-3.34 -1.89,-4.55 -1.21,-1.21 -2.84,-1.88 -4.54,-1.88l-6.43 0c-1.71,0 -3.34,0.68 -4.55,1.89 -1.21,1.21 -1.88,2.84 -1.88,4.54l0 38.57zm53.1 45l-86.91 0c-3.82,0 -7.48,-1.51 -10.18,-4.21 -2.7,-2.7 -4.22,-6.38 -4.22,-10.19l0 -48.34c-0,-3.82 1.51,-7.48 4.21,-10.18 2.7,-2.7 6.37,-4.22 10.19,-4.22l24.17 0 0 19.28 -19.28 0 0 38.57 77.14 0 0 -38.57 -18.81 0 0 -19.28 23.7 0c3.82,-0 7.48,1.51 10.18,4.21 2.7,2.7 4.22,6.38 4.22,10.19l0 48.34c0,3.82 -1.51,7.48 -4.21,10.18 -2.7,2.7 -6.37,4.22 -10.19,4.22z'
    )
    $c = New-Object System.Windows.Controls.Canvas
    $c.Width = 115.71
    $c.Height = 90
    $green = [Windows.Media.BrushConverter]::new().ConvertFrom('#43A25A')
    foreach ($d in $shapes) {
        $path = New-Object System.Windows.Shapes.Path
        $path.Data = [Windows.Media.Geometry]::Parse($d)
        $path.Fill = $green
        [void]$c.Children.Add($path)
    }
    return $c
}

function New-LogoIcon {
    $vb = New-Object System.Windows.Controls.Viewbox
    $vb.Child = New-Logo
    $vb.Width = 64
    $vb.Height = 64
    $vb.Measure([Windows.Size]::new(64, 64))
    $vb.Arrange([Windows.Rect]::new(0, 0, 64, 64))
    $vb.UpdateLayout()
    $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap(64, 64, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($vb)
    $rtb.Freeze()
    return $rtb
}

$ui.LogoBox.Child = New-Logo
try { $win.Icon = New-LogoIcon } catch { }
$win.Title = $AppTitle
$ui.SubText.Text = (@($Version, 'Pixaroma Community Edition') | Where-Object { $_ }) -join '  -  '
$ui.TotalCount.Text = "0 / $GrandTotal"
$tb = $win.TaskbarItemInfo
$brush = [Windows.Media.BrushConverter]::new()

$S = @{
    Proc      = $null
    Pos       = [long]0
    Pending   = ''
    Decoder   = [Text.Encoding]::UTF8.GetDecoder()
    Stage     = 0
    StageIdx  = 0
    Index     = 0
    Total     = $GrandTotal
    Errors    = 0
    Warnings  = 0
    Done      = $false
    Finished  = $false
    Tail      = New-Object 'System.Collections.Generic.Queue[string]'
    Watch     = New-Object System.Diagnostics.Stopwatch
    StepWatch = New-Object System.Diagnostics.Stopwatch
    NetWatch  = New-Object System.Diagnostics.Stopwatch
    NetLast   = [long]0
    NetBase   = [long]0
    Speed     = [double]0
    PipCur    = [long]0
    PipTotal  = [long]0
    PipName   = ''
    StepLines = New-Object 'System.Collections.Generic.List[string]'
    Problems  = New-Object System.Collections.ArrayList
    Info      = New-Object System.Collections.ArrayList
    Fatal     = $null
    Label     = ''
}

function Get-NetBytes {
    $sum = [long]0
    foreach ($ni in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        try {
            if ($ni.OperationalStatus -ne 'Up') { continue }
            if ($ni.NetworkInterfaceType -eq 'Loopback' -or $ni.NetworkInterfaceType -eq 'Tunnel') { continue }
            if ($ni.GetIPProperties().GatewayAddresses.Count -eq 0) { continue }
            $sum += $ni.GetIPStatistics().BytesReceived
        } catch { }
    }
    return $sum
}

function Format-Size([double]$b) {
    if ($b -ge 1e9) { return '{0:0.00} GB' -f ($b / 1e9) }
    if ($b -ge 1e6) { return '{0:0.0} MB' -f ($b / 1e6) }
    return '{0:0} KB' -f ($b / 1e3)
}

function Get-PkgName([string]$u) {
    $f = $u.Split('/')[-1]
    try { $f = [Uri]::UnescapeDataString($f) } catch { }
    $f = $f -replace '\.(whl|tar\.gz|zip)$', ''
    return $f.Split('-')[0]
}

function Update-DlText {
    $stepBytes = $S.NetLast - $S.NetBase
    if ($S.PipTotal -gt 0) {
        $frac = [math]::Min(1, $S.PipCur / $S.PipTotal)
        $name = if ($S.PipName) { $S.PipName + '  ' } else { '' }
        $ui.DlText.Text = '{0}{1} / {2}' -f $name, (Format-Size $S.PipCur), (Format-Size $S.PipTotal)
        $ui.DlFill.Width = $ui.ActivityTrack.ActualWidth * $frac
        $ui.Shimmer.Visibility = 'Hidden'
    } else {
        $ui.DlFill.Width = 0
        $ui.Shimmer.Visibility = 'Visible'
        if ($stepBytes -gt 1e6) {
            $lead = if ($S.PipName) { 'Downloading ' + $S.PipName + '  -  ' } else { 'Downloaded  ' }
            $ui.DlText.Text = $lead + (Format-Size $stepBytes)
        } else {
            $ui.DlText.Text = ' '
        }
    }
    $ui.SpeedText.Text = if ($S.Speed -gt 50e3) { (Format-Size $S.Speed) + '/s' } else { '' }
}

function Update-Net {
    $now = Get-NetBytes
    $dt = $S.NetWatch.Elapsed.TotalSeconds
    $S.NetWatch.Restart()
    if ($dt -le 0) { return }
    $rate = ($now - $S.NetLast) / $dt
    if ($rate -lt 0) { $rate = 0 }
    $S.NetLast = $now
    $S.Speed = 0.6 * $S.Speed + 0.4 * $rate
    Update-DlText
}

function Format-Time([TimeSpan]$ts) {
    '{0}:{1:00}' -f [int][math]::Floor($ts.TotalMinutes), $ts.Seconds
}

function Set-Bar($bar, [double]$value) {
    if ($value -lt 0) { $value = 0 }
    if ($value -gt 100) { $value = 100 }
    $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
    $anim.To = $value
    $anim.Duration = [Windows.Duration]::new([TimeSpan]::FromMilliseconds(380))
    $anim.EasingFunction = New-Object System.Windows.Media.Animation.QuadraticEase
    $bar.BeginAnimation([System.Windows.Controls.Primitives.RangeBase]::ValueProperty, $anim)
}

function Get-StageName([int]$n) {
    if ($n -ge 1 -and $n -le $StageNames.Count) { return $StageNames[$n - 1] }
    return "Stage $n"
}

function Show-Badge($el) {
    if ($el.Visibility -eq 'Visible') { return }
    $el.Opacity = 0
    $el.Visibility = 'Visible'
    $fade = New-Object System.Windows.Media.Animation.DoubleAnimation(0, 1, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(400)))
    $el.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fade)
}

function Update-Counters {
    $ui.WarnText.Text = if ($S.Warnings -eq 1) { '1 warning' } else { "$($S.Warnings) warnings" }
    $ui.ErrText.Text  = if ($S.Errors -eq 1) { '1 error' } else { "$($S.Errors) errors" }
    if ($S.Warnings -gt 0) { Show-Badge $ui.WarnBadge }
    if ($S.Errors -gt 0) {
        Show-Badge $ui.ErrBadge
        $tb.ProgressState = 'Error'
    }
    $ui.ErrBadge.Margin = if ($S.Warnings -gt 0) { '16,0,0,0' } else { '0' }
}

function Get-ErrorHint($lines) {
    $t = ($lines -join "`n")
    if ($t -match '(?i)no space left|errno 28|not enough space|disk (is )?full') {
        return 'Not enough free disk space - free some space on this drive.'
    }
    if ($t -match '(?i)access is denied|permissionerror|winerror 5\b|errno 13|being used by another process|winerror 32') {
        return 'Access to files was blocked - often by an antivirus. Check Windows Security, Protection history.'
    }
    if ($t -match '(?i)timed? ?out|connection (was )?(reset|refused|aborted)|connectionerror|could not (resolve|connect|fetch)|failed to (download|fetch)|name resolution|getaddrinfo|ssl|certificate|unable to access|status code 5\d\d|network') {
        return 'Network problem - check your internet connection, VPN or proxy.'
    }
    return ''
}

function Add-Problem([string]$kind, [string]$text, [string]$hint = '', $context = $null) {
    [void]$S.Problems.Add(@{ Kind = $kind; Text = $text; Hint = $hint; Context = $context })
    if ($kind -eq 'error') { $S.Errors++ } else { $S.Warnings++ }
    $tbx = New-Object System.Windows.Controls.TextBlock
    $tbx.TextWrapping = 'Wrap'
    $tbx.Margin = '0,3,0,3'
    $icon = New-Object System.Windows.Documents.Run
    $icon.FontFamily = 'Segoe MDL2 Assets'
    if ($kind -eq 'error') {
        $icon.Text = [string][char]0xEA39
        $icon.Foreground = $brush.ConvertFrom('#F0525B')
    } else {
        $icon.Text = [string][char]0xE7BA
        $icon.Foreground = $brush.ConvertFrom('#F2B544')
    }
    $msg = New-Object System.Windows.Documents.Run
    $msg.Text = '   ' + $text
    $msg.Foreground = $brush.ConvertFrom('#EDF3FF')
    $tbx.Inlines.Add($icon)
    $tbx.Inlines.Add($msg)
    if ($hint) {
        $tbx.Inlines.Add((New-Object System.Windows.Documents.LineBreak))
        $h = New-Object System.Windows.Documents.Run
        $h.Text = '      ' + $hint
        $h.FontSize = 12
        $h.Foreground = $brush.ConvertFrom('#7B9BB6')
        $tbx.Inlines.Add($h)
    }
    [void]$ui.ProblemsList.Children.Add($tbx)
    $ui.ProblemsBox.Visibility = 'Visible'
    $ui.ProblemsScroll.ScrollToEnd()
    Update-Counters
}

function On-Step([int]$stage, [string]$label) {
    $S.Index++
    if ($S.Index -gt $S.Total) { $S.Total = $S.Index }
    if ($stage -ne $S.Stage) {
        $S.Stage = $stage
        $S.StageIdx = 0
    }
    $S.StageIdx++
    $st = 0
    if ($StageTotal.ContainsKey($stage)) { $st = [int]$StageTotal[$stage] }
    if ($S.StageIdx -gt $st) { $st = $S.StageIdx; $StageTotal[$stage] = $st }

    $ui.StageText.Text = 'Stage {0} of {1}  -  {2}' -f $stage, $StageNames.Count, (Get-StageName $stage)
    $ui.StageCount.Text = "$($S.StageIdx) / $st"
    $ui.CurrentText.Text = "Installing  $label"
    $ui.TotalCount.Text = '{0} / {1}   {2}%' -f $S.Index, $S.Total, [int][math]::Floor(($S.Index - 1) * 100 / $S.Total)
    Set-Bar $ui.StageBar (($S.StageIdx - 1) * 100 / $st)
    Set-Bar $ui.TotalBar (($S.Index - 1) * 100 / $S.Total)
    $tb.ProgressValue = ($S.Index - 1) / $S.Total
    $S.StepWatch.Restart()
    $S.Label = $label
    $S.StepLines.Clear()
    $S.PipCur = 0
    $S.PipTotal = 0
    $S.PipName = ''
    $S.NetBase = Get-NetBytes
    $S.NetLast = $S.NetBase
    Update-DlText
}

function Handle-Line([string]$raw) {
    $line = $raw.TrimEnd("`r")
    if ($line.StartsWith('##')) {
        $p = $line.Substring(2).Split('|')
        $tag = $p[0].Trim()
        $a1 = if ($p.Count -gt 1) { $p[1].Trim() } else { '' }
        $a2 = if ($p.Count -gt 2) { $p[2].Trim() } else { '' }
        switch ($tag) {
            'STEP' { $n = 0; [void][int]::TryParse($a1, [ref]$n); On-Step $n $a2 }
            'ERR'  {
                $ctx = @($S.StepLines | Select-Object -Last 15)
                Add-Problem 'error' "$a1 - failed" (Get-ErrorHint $S.StepLines) $ctx
            }
            'WARN'  { Add-Problem 'warn' $a1 }
            'FATAL' { if (-not $S.Fatal) { $S.Fatal = @{ Msg = $a1; Hint = $a2 } } }
            'INFO'  { [void]$S.Info.Add($a1) }
            'DONE' { $S.Done = $true }
        }
        return
    }
    if ($line -match '^Progress (\d+) of (\d+)') {
        $S.PipCur = [long]$Matches[1]
        $S.PipTotal = [long]$Matches[2]
        return
    }
    $seg = $line.Split("`r") | Where-Object { $_.Trim() } | Select-Object -Last 1
    if (-not $seg) { return }
    $txt = ($seg -replace $EscRegex, '').TrimEnd()
    if (-not $txt.Trim() -or $txt -match 'Press any key') { return }
    if ($txt -match '^\s*Downloading (\S+)') {
        $S.PipName = Get-PkgName $Matches[1]
        $S.PipCur = 0
        $S.PipTotal = 0
    }
    $S.StepLines.Add($txt)
    if ($S.StepLines.Count -gt 300) { $S.StepLines.RemoveAt(0) }
    $S.Tail.Enqueue($txt)
    while ($S.Tail.Count -gt 200) { [void]$S.Tail.Dequeue() }
}

function Read-Log {
    if (-not (Test-Path -LiteralPath $LogPath)) { return }
    $fs = [IO.File]::Open($LogPath, 'Open', 'Read', 'ReadWrite, Delete')
    try {
        if ($fs.Length -lt $S.Pos) { $S.Pos = 0 }
        $fs.Position = $S.Pos
        $buf = New-Object byte[] 65536
        $sb = New-Object System.Text.StringBuilder
        while (($n = $fs.Read($buf, 0, $buf.Length)) -gt 0) {
            $chars = New-Object char[] ($S.Decoder.GetCharCount($buf, 0, $n))
            $c = $S.Decoder.GetChars($buf, 0, $n, $chars, 0)
            [void]$sb.Append($chars, 0, $c)
        }
        $S.Pos = $fs.Position
    } finally {
        $fs.Dispose()
    }
    if ($sb.Length -eq 0) { return }
    $data = $S.Pending + $sb.ToString()
    $parts = $data.Split("`n")
    $S.Pending = $parts[$parts.Count - 1]
    for ($i = 0; $i -lt $parts.Count - 1; $i++) { Handle-Line $parts[$i] }
}

function Stop-ActivityAnimation {
    $ui.ActX.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, $null)
    $ui.ActivityTrack.Visibility = 'Hidden'
}

function New-OverlayIcon([string]$color, [int]$glyph) {
    try {
        $g = New-Object System.Windows.Controls.Grid
        $g.Width = 32
        $g.Height = 32
        $e = New-Object System.Windows.Shapes.Ellipse
        $e.Fill = $brush.ConvertFrom($color)
        [void]$g.Children.Add($e)
        $t = New-Object System.Windows.Controls.TextBlock
        $t.Text = [string][char]$glyph
        $t.FontFamily = 'Segoe MDL2 Assets'
        $t.FontSize = 17
        $t.FontWeight = 'Bold'
        $t.Foreground = $brush.ConvertFrom('#09232D')
        $t.HorizontalAlignment = 'Center'
        $t.VerticalAlignment = 'Center'
        [void]$g.Children.Add($t)
        $g.Measure([Windows.Size]::new(32, 32))
        $g.Arrange([Windows.Rect]::new(0, 0, 32, 32))
        $g.UpdateLayout()
        $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap(32, 32, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
        $rtb.Render($g)
        $rtb.Freeze()
        return $rtb
    } catch { return $null }
}

function Set-ResultLook([string]$kind) {
    switch ($kind) {
        'ok'   { $color = '#94E4D3'; $glyph = 0xE73E; $sound = [System.Media.SystemSounds]::Asterisk;    $title = 'Installation complete' }
        'warn' { $color = '#F2B544'; $glyph = 0xE7BA; $sound = [System.Media.SystemSounds]::Exclamation; $title = 'Installation complete with errors' }
        default { $color = '#F0525B'; $glyph = 0xE711; $sound = [System.Media.SystemSounds]::Hand;       $title = 'Installation stopped' }
    }
    $ui.ResultIcon.Background = $brush.ConvertFrom($color)
    $ui.ResultGlyph.Text = [string][char]$glyph
    $ui.ResultGlyph.Foreground = $brush.ConvertFrom('#09232D')
    $win.Title = "$title - $AppTitle"
    $ov = New-OverlayIcon $color $glyph
    if ($ov) { $tb.Overlay = $ov }
    try { $sound.Play() } catch { }
    $ui.ResultBox.Opacity = 0
    $d = [Windows.Duration]::new([TimeSpan]::FromMilliseconds(350))
    $ui.ResultBox.BeginAnimation([System.Windows.UIElement]::OpacityProperty, (New-Object System.Windows.Media.Animation.DoubleAnimation(0, 1, $d)))
    $slide = New-Object System.Windows.Media.TranslateTransform
    $ui.ResultBox.RenderTransform = $slide
    $mv = New-Object System.Windows.Media.Animation.DoubleAnimation(12, 0, $d)
    $mv.EasingFunction = New-Object System.Windows.Media.Animation.QuadraticEase
    $slide.BeginAnimation([System.Windows.Media.TranslateTransform]::YProperty, $mv)
}

function Finish {
    $S.Finished = $true
    Save-NodeConnect
    Stop-PlayGlow
    $ui.LogColumn.Width='Auto'
    $ui.PlayColumn.Width='*'
    $ui.EndColumn.Width='Auto'
    if ($ui.Overlay.IsVisible) { Hide-StopDialog }
    if ($NC.Game) { Set-GamePanel $false $false }
    elseif (!$NC.Job -and !$NC.Failed) { $ui.PlayBtn.Content='Play game' }
    foreach ($button in @($ui.PlayBtn,$ui.LogBtn,$ui.CopyBtn,$ui.LaunchBtn,$ui.FolderBtn,$ui.ActionBtn)) {
        $button.Padding=[Windows.Thickness]::new(8,7,8,7)
        $button.FontSize=12
    }
    if ($GameTest) { $ui.FolderBtn.IsEnabled=$false; $ui.LaunchBtn.IsEnabled=$false }
    $timer.Stop()
    if (!$GameTest) { Compact-Log }
    $S.Watch.Stop()
    $S.StepWatch.Stop()
    Stop-ActivityAnimation
    $ui.StepTime.Text = ''
    $ui.DlText.Text = ' '
    $ui.SpeedText.Text = ''
    $ui.DlFill.Width = 0
    $total = Format-Time $S.Watch.Elapsed
    $ui.ElapsedText.Text = "Total time  $total"
    $ui.ResultBox.Visibility = 'Visible'
    $ui.ActionBtn.Content = 'Close'
    $ui.ActionBtn.Style = $win.FindResource('BtnPrimary')

    if ($S.Done) {
        Set-Bar $ui.StageBar 100
        Set-Bar $ui.TotalBar 100
        $ui.StageText.Text = 'Installation complete'
        $ui.StageCount.Text = ''
        $ui.CurrentText.Text = ''
        $ui.TotalCount.Text = "$($S.Total) / $($S.Total)   100%"
        $tb.ProgressValue = 1
        if ($S.Errors -gt 0) {
            $word = if ($S.Errors -eq 1) { 'error' } else { 'errors' }
            $ui.ResultText.Text = "Finished in $total with $($S.Errors) $word."
            $ui.ResultText.Foreground = $brush.ConvertFrom('#F2B544')
            $ui.HintText.Text = 'ComfyUI will most likely start, but the failed parts above may not work. If you need help, use Copy details and paste the result where you ask.'
            $ui.HintText.Visibility = 'Visible'
            $tb.ProgressState = 'Error'
        } else {
            $ui.ResultText.Text = "ComfyUI-Easy-Install was installed successfully in $total."
            $ui.HintText.Text = if (Test-Path -LiteralPath $LauncherLnk) { "Start it now, or later with the 'ComfyUI-EZi Launcher' shortcut on your Desktop." } else { 'You can start it from the ComfyUI-Easy-Install folder.' }
            $ui.HintText.Visibility = 'Visible'
            $ui.ResultText.Foreground = $brush.ConvertFrom('#94E4D3')
            $tb.ProgressState = 'Normal'
        }
        if (Test-Path -LiteralPath $InstallDir) { $ui.FolderBtn.Visibility = 'Visible' }
    } else {
        $red = $brush.ConvertFrom('#F0525B')
        $ui.StageBar.Foreground = $red
        $ui.TotalBar.Foreground = $red
        $ui.StageText.Text = 'Installation stopped'
        $ui.ResultText.Foreground = $red
        $ui.HintText.Visibility = 'Visible'
        if ($S.Fatal) {
            $ui.ResultText.Text = $S.Fatal.Msg
            $ui.HintText.Text = $S.Fatal.Hint
        } else {
            $ui.ResultText.Text = 'The installation stopped unexpectedly. The last messages:'
            $ui.HintText.Text = 'If you need help, use Copy details and paste the result where you ask.'
            $ui.LogTail.Text = (@($S.Tail.ToArray()) | Select-Object -Last 12) -join "`r`n"
            $ui.LogTail.Visibility = 'Visible'
            $ui.LogTail.ScrollToEnd()
        }
        $tb.ProgressState = 'Error'
        $tb.ProgressValue = 1
    }
    if (-not $S.Done -or $S.Problems.Count -gt 0) { $ui.CopyBtn.Visibility = 'Visible' }
    $ui.ActivityTrack.Visibility = 'Collapsed'
    if ($S.Done -and $S.Errors -eq 0) { Set-ResultLook 'ok' }
    elseif ($S.Done) { Set-ResultLook 'warn' }
    else { Set-ResultLook 'fail' }
    if ($S.Done -and (Test-Path -LiteralPath $LauncherLnk)) {
        $ui.ActionBtn.Style = $win.FindResource('Btn')
        $ui.LaunchBtn.Visibility = 'Visible'
        [void]$ui.LaunchBtn.Focus()
    } else {
        [void]$ui.ActionBtn.Focus()
    }
    Bring-ToFront
}

function Get-WindowsName {
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        return "$($os.Caption) build $($os.BuildNumber)"
    } catch {
        return [Environment]::OSVersion.VersionString
    }
}

function Build-Report {
    $L = New-Object System.Collections.Generic.List[string]
    if ($S.Done) {
        $result = if ($S.Errors -gt 0) { "Completed with $($S.Errors) error(s)" } else { 'Completed' }
    } else {
        $result = 'Stopped'
    }
    $L.Add('```')
    $L.Add("ComfyUI-Easy-Install $Version - installer report")
    $L.Add("Result:   $result")
    if ($S.Fatal) { $L.Add("Reason:   $($S.Fatal.Msg)") }
    $L.Add("Windows:  $(Get-WindowsName)")
    foreach ($i in $S.Info) { $L.Add("System:   $i") }
    $L.Add("Folder:   $BaseDir")
    $L.Add("Time:     $(Format-Time $S.Watch.Elapsed)")
    $L.Add("Step:     $($S.Index) / $($S.Total)  $($S.Label)")
    if ($S.Problems.Count -gt 0) {
        $L.Add('')
        $L.Add('Problems:')
        foreach ($p in $S.Problems) {
            $line = "  [$($p.Kind)] $($p.Text)"
            if ($p.Hint) { $line += "  ($($p.Hint))" }
            $L.Add($line)
        }
    }
    foreach ($p in $S.Problems) {
        if ($p.Context) {
            $L.Add('')
            $L.Add("--- $($p.Text) ---")
            foreach ($c in $p.Context) { $L.Add($c) }
        }
    }
    if (-not $S.Done) {
        $L.Add('')
        $L.Add('--- last log lines ---')
        foreach ($c in @($S.Tail.ToArray() | Select-Object -Last 25)) { $L.Add($c) }
    }
    $L.Add('```')
    return ($L -join "`r`n")
}

function Copy-Details {
    $text = Build-Report
    $ok = $false
    for ($i = 0; $i -lt 5 -and -not $ok; $i++) {
        try { [System.Windows.Clipboard]::SetText($text); $ok = $true } catch { Start-Sleep -Milliseconds 100 }
    }
    $ui.CopyBtn.Content = if ($ok) { 'Copied' } else { 'Copy failed' }
    $t = New-Object System.Windows.Threading.DispatcherTimer
    $t.Interval = [TimeSpan]::FromSeconds(2)
    $t.Add_Tick({ $ui.CopyBtn.Content = 'Copy details'; $this.Stop() })
    $t.Start()
}

function Stop-Worker {
    if ($S.Proc -and -not $S.Proc.HasExited) {
        try { & "$env:SystemRoot\System32\taskkill.exe" /PID $S.Proc.Id /T /F 2>&1 | Out-Null } catch { }
    }
}

function Start-Worker {
    $S.DirExisted = Test-Path -LiteralPath $InstallDir
    try { Remove-Item -LiteralPath $LogPath -Force -ErrorAction SilentlyContinue } catch { }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "$env:SystemRoot\System32\cmd.exe"
    $psi.Arguments = '/d /s /c ""' + $BatPath + '" CEI_WORKER <nul >>"' + $LogPath + '" 2>&1"'
    $psi.WorkingDirectory = $BaseDir
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $S.Proc = [Diagnostics.Process]::Start($psi)
    $S.Watch.Start()
    $S.NetLast = Get-NetBytes
    $S.NetBase = $S.NetLast
    $S.NetWatch.Start()
    $tb.ProgressState = 'Normal'
    $tb.ProgressValue = 0

    $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
    $anim.From = -110
    $anim.To = 600
    $anim.Duration = [Windows.Duration]::new([TimeSpan]::FromMilliseconds(1500))
    $anim.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
    $ui.ActX.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, $anim)

    $timer.Start()
}

function Get-CleanLog {
    $enc = [Text.Encoding]::GetEncoding(28591)
    $fs = [IO.File]::Open($LogPath, 'Open', 'Read', 'ReadWrite, Delete')
    $sr = New-Object IO.StreamReader($fs, $enc)
    $raw = $sr.ReadToEnd()
    $sr.Dispose()
    $out = New-Object System.Text.StringBuilder
    foreach ($line in ($raw -replace $EscRegex, '').Split("`n")) {
        $l = $line.TrimEnd("`r")
        if ($l.Contains("`r")) { $l = ($l.Split("`r") | Where-Object { $_.Trim() } | Select-Object -Last 1) }
        if ($l -match '^Progress \d+ of \d+$') { continue }
        [void]$out.Append($l).Append("`r`n")
    }
    return $out.ToString()
}

function Compact-Log {
    try {
        if (-not (Test-Path -LiteralPath $LogPath)) { return }
        $clean = Get-CleanLog
        [IO.File]::WriteAllText($LogPath, $clean, [Text.Encoding]::GetEncoding(28591))
    } catch { }
}

function Open-Log {
    if (-not (Test-Path -LiteralPath $LogPath)) { return }
    try {
        if ($S.Finished) {
            $view = $LogPath
        } else {
            $view = Join-Path $env:TEMP 'ComfyUI-Easy-Install-log.txt'
            [IO.File]::WriteAllText($view, (Get-CleanLog), [Text.Encoding]::GetEncoding(28591))
        }
        Start-Process -FilePath "$env:SystemRoot\System32\notepad.exe" -ArgumentList "`"$view`""
    } catch { }
}

$NC=@{ NextCheck=[DateTime]::MinValue; Open=$false; Shadow=$ui.Frame.Effect; Area=[Windows.SystemParameters]::WorkArea }
function Fit-Installer {
    try {
        $area=[Windows.SystemParameters]::WorkArea
        $src=[Windows.PresentationSource]::FromVisual($win)
        if ($src -and ('Windows.Forms.Screen' -as [type])) {
            $handle=[Windows.Interop.WindowInteropHelper]::new($win).Handle
            $b=[Windows.Forms.Screen]::FromHandle($handle).WorkingArea
            $m=$src.CompositionTarget.TransformFromDevice
            $area=[Windows.Rect]::new($b.X*$m.M11,$b.Y*$m.M22,$b.Width*$m.M11,$b.Height*$m.M22)
        }
        $NC.Area=$area
        $ui.Fit.MaxHeight=[Math]::Max(100.0,$area.Height-6)
        $ui.Fit.MaxWidth=[Math]::Max(100.0,$area.Width-6)
    } catch {}
}
function Keep-InView {
    if ($win.WindowState -ne 'Normal' -or !$win.IsVisible) { return }
    try {
        $a=$NC.Area
        $win.Top=[Math]::Max($a.Top,[Math]::Min($win.Top,$a.Bottom-$win.ActualHeight))
        $win.Left=[Math]::Max($a.Left,[Math]::Min($win.Left,$a.Right-$win.ActualWidth))
    } catch {}
}
function Stop-PlayGlow {
    try { $ui.PlayGlow.BeginAnimation([Windows.UIElement]::OpacityProperty,$null) } catch {}
}
function Start-PlayGlow {
    try {
        $pulse=[Windows.Media.Animation.DoubleAnimation]::new(0.0,0.65,[Windows.Duration]::new([timespan]::FromMilliseconds(625)))
        $pulse.AutoReverse=$true
        $pulse.RepeatBehavior=[Windows.Media.Animation.RepeatBehavior]::new(2.0)
        $pulse.FillBehavior='Stop'
        $pulse.EasingFunction=[Windows.Media.Animation.SineEase]::new()
        $pulse.EasingFunction.EasingMode='EaseInOut'
        [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($pulse,25)
        $ui.PlayGlow.BeginAnimation([Windows.UIElement]::OpacityProperty,$pulse)
    } catch {}
}
function Set-GameFailure($record) {
    $details=@($record.ToString(),$record.Exception.ToString(),$record.ScriptStackTrace)
    if ($NC.Job) {
        foreach ($issue in $NC.Job.Streams.Error) { $details+=$issue.ToString() }
    }
    $NC.Error=($details | Select-Object -Unique) -join [Environment]::NewLine
}
function Disable-Game {
    $NC.Failed=$true
    $NC.Open=$false
    try {
        if ($NC.Game) {
            if ($NC.Game.LastError) { $NC.Error=$NC.Game.LastError }
            $NC.Game.Dispose(); $NC.Game=$null
        }
        $ui.GameSlot.BeginAnimation([Windows.FrameworkElement]::HeightProperty,$null)
        $ui.GameSlot.Height=0
        $ui.Frame.Effect=$NC.Shadow
        $ui.PlayBtn.Style=$win.FindResource('Btn')
        $ui.PlayBtn.Content='Game unavailable'
        $ui.PlayBtn.IsEnabled=$false
        if ($GameTest) {
            $ui.CurrentText.Text='Game error - click details, then Ctrl+A and Ctrl+C'
            $box=[Windows.Controls.TextBox]::new()
            $box.IsReadOnly=$true
            $box.TextWrapping='Wrap'
            $box.VerticalScrollBarVisibility='Auto'
            $box.Background='#09232D'
            $box.Foreground='#EDF3FF'
            $box.Padding='8'
            $box.Margin='0,10,0,0'
            $box.FontSize=12
            $box.Text="TEST R15 - $($NC.Phase)`r`n$($NC.Error)"
            $ui.GameSlot.Child=$box
            $ui.GameSlot.Height=180
            [Console]::WriteLine($box.Text)
        }
    } catch {}
}
function Sync-Game {
    if (!$NC.Game) { return }
    try {
        $active=$NC.Open -and !$NC.Closed -and $win.IsVisible -and $win.WindowState -ne 'Minimized' -and $ui.Overlay.Visibility -ne 'Visible'
        $NC.Game.Active($active)
    } catch { Set-GameFailure $_; Disable-Game }
}
function Set-GamePanel([bool]$show,[bool]$animate=$true) {
    try {
        $NC.Open=$show
        $slot=$ui.GameSlot
        $from=$slot.Height
        $to=if ($show) { 376.0 } else { 0.0 }
        $slot.BeginAnimation([Windows.FrameworkElement]::HeightProperty,$null)
        $slot.Height=$to
        if ($show) { $ui.Frame.Effect=$null } else { $ui.Frame.Effect=$NC.Shadow }
        if ($animate -and $from -ne $to -and $win.WindowState -eq 'Normal') {
            $anim=[Windows.Media.Animation.DoubleAnimation]::new($from,$to,[Windows.Duration]::new([timespan]::FromMilliseconds(225)))
            $anim.EasingFunction=[Windows.Media.Animation.QuadraticEase]::new()
            $anim.FillBehavior='Stop'
            [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($anim,25)
            $slot.BeginAnimation([Windows.FrameworkElement]::HeightProperty,$anim)
        }
        $ui.PlayBtn.Style=$win.FindResource('PlayStyle')
        $ui.PlayBtn.Content=if ($show) { 'Hide game' } elseif ($S.Finished) { 'Resume game' } else { 'Play while installing' }
        Sync-Game
    } catch { Set-GameFailure $_; Disable-Game }
}
function Get-GamePath {
    $relative='Add-Ons\Tools\Helper-CEI'
    $folder=Join-Path $InstallDir $relative
    if (![IO.Directory]::Exists($folder)) {
        $folder=Join-Path $BaseDir $relative
        if (![IO.Directory]::Exists($folder)) {
            if (!$BaseDir.EndsWith('\'+$relative,[StringComparison]::OrdinalIgnoreCase)) { return }
            $folder=$BaseDir
        }
    }
    return [IO.Path]::Combine($folder,'ComfyUI-EZi.settings.json')
}
function Read-GameSettings([string]$path) {
    $data=[pscustomobject]@{}
    if ([IO.File]::Exists($path)) {
        $raw=[IO.File]::ReadAllText($path)
        if (!$raw.TrimStart().StartsWith('{')) { throw 'Invalid EZi settings' }
        $data=ConvertFrom-Json -InputObject $raw
        if ($data -isnot [pscustomobject]) { throw 'Invalid EZi settings' }
    }
    if ($null -eq $data.PSObject.Properties['games']) {
        $games=[pscustomobject]@{}
        $legacy=[IO.Path]::Combine([IO.Path]::GetDirectoryName($path),'EZi-Games.json')
        if ([IO.File]::Exists($legacy)) {
            $old=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($legacy))
            if ($old.Version -eq 1 -and $old.Games -is [pscustomobject]) { $games=$old.Games }
        }
        $data | Add-Member -NotePropertyName games -NotePropertyValue $games
    }
    if ($data.games -isnot [pscustomobject]) { throw 'Invalid game settings' }
    return $data
}
function Restore-NodeConnect {
    try {
        $path=Get-GamePath
        if (!$path) { return }
        $data=Read-GameSettings $path
        $saved=$data.games.NodeConnect
        if ($null -eq $saved) { return }
        $NC.Game.Restore([int]$saved.Level,[long]$saved.Score,[long]$saved.BestScore,[int]$saved.Width,[int]$saved.Height,[int]$saved.Start,[int]$saved.End,[int]$saved.Moves,[int[]]$saved.Goal,[int[]]$saved.Initial,[int[]]$saved.Cells)
        $NC.Revision=$saved.Revision
    } catch { $NC.ReadOnly=$true; $NC.SaveError=$_.Exception.Message }
}
function Save-NodeConnect {
    if (!$NC.Game -or !$NC.Dirty -or $NC.ReadOnly) { return }
    $tempPath=$null
    try {
        $path=Get-GamePath
        if (!$path) { $NC.WaitForFolder=$true; return }
        $NC.WaitForFolder=$false
        $g=$NC.Game
        $p=$g.Map
        $stamp=[IO.File]::GetLastWriteTimeUtc($path)
        $data=Read-GameSettings $path
        if ($data.games.NodeConnect.Revision -ne $NC.Revision) { return }
        $revision=[guid]::NewGuid().ToString('N')
        $state=[ordered]@{
            Revision=$revision; Level=$g.Level; Score=$g.Score; BestScore=$g.BestScore
            Width=$p.W; Height=$p.H; Start=$p.Start; End=$p.End; Moves=$p.Moves
            Goal=$p.Goal; Initial=$p.Initial; Cells=$p.Cells
        }
        $data.games | Add-Member -NotePropertyName NodeConnect -NotePropertyValue $state -Force
        $tempPath=$path+'.'+$revision+'.tmp'
        [IO.File]::WriteAllText($tempPath,(ConvertTo-Json -InputObject $data -Depth 30),[Text.UTF8Encoding]::new($false))
        if ([IO.File]::GetLastWriteTimeUtc($path) -ne $stamp) { return }
        if ([IO.File]::Exists($path)) { [IO.File]::Replace($tempPath,$path,[System.Management.Automation.Language.NullString]::Value) }
        else { [IO.File]::Move($tempPath,$path) }
        $NC.Revision=$revision
        $NC.Dirty=$false
    } catch { $NC.SaveError=$_.Exception.Message }
    finally { if ($tempPath) { try { [IO.File]::Delete($tempPath) } catch {} } }
}
function Queue-NodeConnect {
    $NC.Dirty=$true
    if (!$NC.ReadOnly) {
        try {
            if (!$NC.SaveTimer) {
                $NC.SaveTimer=[Windows.Threading.DispatcherTimer]::new()
                $NC.SaveTimer.Interval=[timespan]::FromMilliseconds(300)
                $NC.SaveTimer.Add_Tick({ $this.Stop(); Save-NodeConnect })
            }
            $NC.SaveTimer.Stop()
            $NC.SaveTimer.Start()
        } catch {}
    }
}

function New-GamePanel {
    if ($NC.Closed) { return }
    $NC.Phase='Creating WPF controls'
    $NC.Game=[EZiConnectR15.Game]::new($win,$ui.GameSlot,[Action]{ Disable-Game })
    $NC.Phase='Restoring progress'
    Restore-NodeConnect
    $NC.Game.ProgressChanged=[Action]{ Queue-NodeConnect }
    Queue-NodeConnect
    $ui.PlayBtn.IsEnabled=$true
    $NC.Phase='Showing game'
    Set-GamePanel (!$S.Finished -or $NC.RequestAfterFinish)
}
function Start-NodeConnect {
    Stop-PlayGlow
    if ($NC.Job -or $NC.Closed -or $NC.Failed) { return }
    try {
        if ($NC.Game) { Set-GamePanel (!$NC.Open); return }
        $NC.RequestAfterFinish=$S.Finished
        if ('EZiConnectR15.Game' -as [type]) { New-GamePanel; return }
        $ui.PlayBtn.IsEnabled=$false
        $ui.PlayBtn.Content='Loading game...'
        $source=@'
using System;
using System.Windows;
using System.Windows.Media;
using System.Windows.Controls;
using System.Windows.Threading;
using System.Windows.Input;
using System.Diagnostics;

namespace EZiConnectR15 {
public sealed class Puzzle {
    public readonly int W,H,N,Start,End;
    public readonly int[] Goal,Initial,Cells,Depth,Parent;
    readonly int[] queue;
    public int Live,Moves,Par;
    public bool Won;
    public static int Spin(int mask,int turns) {
        if(mask==16) return mask;
        turns &= 3;
        return ((mask<<turns)|(mask>>(4-turns)))&15;
    }
    int Neighbor(int i,int d) {
        switch(d) {
            case 0:return i>=W?i-W:-1;
            case 1:return i%W<W-1?i+1:-1;
            case 2:return i+W<N?i+W:-1;
            default:return i%W>0?i-1:-1;
        }
    }
    public int[] Mate,Tag;
    public int Bridges,Pairs;
    void PairTiles(int level) {
        Mate=new int[N]; Tag=new int[N];
        int count=0;
        for(int i=0;i<N;i++) {
            Mate[i]=-1;
            if(Goal[i]==16) Bridges++;
            if(Spin(Goal[i],2)!=Goal[i]) queue[count++]=i;
        }
        int limit=level<51 || Bridges==0?0:level<61?1:level<76?2:level<101?3:4;
        for(int k=1;k<=limit && count>=2;k++) {
            int pos=(level%7+k*5)%count,a=queue[pos];
            count--; Array.Copy(queue,pos+1,queue,pos,count-pos);
            pos=count/2;
            int b=queue[pos];
            count--; Array.Copy(queue,pos+1,queue,pos,count-pos);
            Mate[a]=b; Mate[b]=a; Tag[a]=Tag[b]=k; Pairs++;
        }
    }
    void Join(int i,int d) {
        int j=Neighbor(i,d);
        int a=i+(Goal[i]==16 && d%2==1?N:0),b=j+(Goal[j]==16 && d%2==1?N:0);
        while(Parent[a]!=a) a=Parent[a];
        while(Parent[b]!=b) b=Parent[b];
        if(a==b) return;
        Parent[a]=b;
        if(Goal[i]!=16) Goal[i]|=1<<d;
        if(Goal[j]!=16) Goal[j]|=1<<(d^2);
    }
    void CrossTree(Random rng,int level) {
        int count=0;
        for(int y=1+rng.Next(2);y<H-1;y+=3)
            for(int x=1+rng.Next(2);x<W-1;x+=3) queue[count++]=y*W+x;
        int limit=level<41?1:level<61?2:level<76?3:level<101?4:5;
        for(int k=0;k<limit;k++) {
            int pos=rng.Next(count);
            Goal[queue[pos]]=16; queue[pos]=queue[--count];
        }
        for(int i=0;i<2*N;i++) Parent[i]=i;
        count=0;
        for(int i=0;i<N;i++) {
            if(Goal[i]==16) {
                for(int d=0;d<4;d++) Join(i,d);
            } else {
                for(int d=1;d<=2;d++) if(Neighbor(i,d)>=0) queue[count++]=4*i+d;
            }
        }
        while(count>0) {
            int pos=rng.Next(count),edge=queue[pos];
            queue[pos]=queue[--count]; Join(edge/4,edge%4);
        }
    }
    public Puzzle(Random rng,int level) {
        W=level<3?4:level<6?5:level<10?6:level<15?7:level<21?8:level<31?9:level<51?10:level<61?11:level<76?12:level<101?13:14;
        H=level<2?2:level<6?3:level<12?4:level<21?5:level<41?6:level<61?7:level<101?8:9;
        N=W*H;
        Start=W*(level<3?0:rng.Next(H));
        End=W*(level<3?H-1:rng.Next(H))+W-1;
        Goal=new int[N]; Initial=new int[N]; Cells=new int[N];
        Depth=new int[2*N]; Parent=new int[2*N]; queue=new int[2*N];
        int top=0;
        queue[0]=Start;
        Goal[Start]=8;
        int[] choices=new int[4];
        if(level>=31) CrossTree(rng,level);
        else while(top>=0) {
            int i=queue[top],count=0;
            for(int d=0;d<4;d++) {
                int j=Neighbor(i,d);
                if(j>=0 && Goal[j]==0) choices[count++]=d;
            }
            if(count==0) { top--; continue; }
            int dir=choices[rng.Next(count)],next=Neighbor(i,dir);
            Goal[i]|=1<<dir;
            Goal[next]=1<<(dir^2);
            queue[++top]=next;
        }
        Goal[End]|=2;
        PairTiles(level);
        Array.Copy(Goal,Initial,N);
        int k=0;
        for(int i=0;i<N;i++) if(Goal[i]<15 && Mate[i]<i) queue[k++]=i;
        int scramble=Math.Min(k,level==1?2:level<25?2*level+1:k);
        for(int i=0;i<scramble;i++) {
            int j=rng.Next(i,k);
            if(level==1 && queue[j]==Start) j=(j==k-1?i:j+1);
            if(level==1 && queue[j]==Start) j=i+1;
            int id=queue[j];
            queue[j]=queue[i];
            int t=level==1?3:rng.Next(1,4);
            if(Spin(Goal[id],t)==Goal[id]) t=1;
            Initial[id]=Spin(Goal[id],t);
            if(Mate[id]>=0) Initial[Mate[id]]=Spin(Goal[Mate[id]],t);
            Par+=t==2?2:1;
        }
        Reset();
        if(Won) { Initial[Start]=Spin(Goal[Start],1); Reset(); }
    }
    public Puzzle(int level,int w,int h,int start,int end,int moves,int[] goal,int[] initial,int[] cells) {
        W=level<3?4:level<6?5:level<10?6:level<15?7:level<21?8:level<31?9:level<51?10:level<61?11:level<76?12:level<101?13:14;
        H=level<2?2:level<6?3:level<12?4:level<21?5:level<41?6:level<61?7:level<101?8:9;
        if(level>=31 && w==9 && h==6) { W=w; H=h; }
        N=W*H;
        if(level<1 || w!=W || h!=H || moves<0 || start<0 || start>=N || start%W!=0 ||
            end<0 || end>=N || end%W!=W-1 || goal.Length!=N || initial.Length!=N || cells.Length!=N)
            throw new ArgumentException();
        Start=start; End=end;
        Goal=goal; Initial=initial; Cells=new int[N];
        Depth=new int[2*N]; Parent=new int[2*N]; queue=new int[2*N];
        PairTiles(level);
        int ports=0;
        for(int i=0;i<N;i++) {
            int m=goal[i],cost=4;
            bool valid=false;
            if(m<1 || m>16) throw new ArgumentException();
            if(m==16) {
                if(W<10 || i<W || i>=N-W || i%W==0 || i%W==W-1) throw new ArgumentException();
                ports+=4;
            }
            int pair=Mate[i];
            for(int d=0;d<4;d++) {
                if((m&(1<<d))!=0) ports++;
                if(Spin(m,d)==initial[i] && (pair<0 || Spin(goal[pair],d)==initial[pair])) cost=Math.Min(cost,Math.Min(d,4-d));
                if(Spin(m,d)==cells[i] && (pair<0 || Spin(goal[pair],d)==cells[pair])) valid=true;
            }
            if(cost==4 || !valid) throw new ArgumentException();
            if(pair<i) Par+=cost;
        }
        Array.Copy(goal,Cells,N); Trace();
        if(!Won || ports!=2*(N+Bridges)) throw new ArgumentException();
        Reset();
        if(Won) throw new ArgumentException();
        Array.Copy(cells,Cells,N); Moves=moves; Trace();
    }
    public void Reset() { Array.Copy(Initial,Cells,N); Moves=0; Trace(); }
    public bool Turn(int i,int direction) {
        if(Won || i<0 || i>=N || Cells[i]>=15) return false;
        if(Mate[i]>=0) Cells[Mate[i]]=Spin(Cells[Mate[i]],direction);
        Cells[i]=Spin(Cells[i],direction); Moves++; Trace(); return true;
    }
    public void Trace() {
        for(int i=0;i<2*N;i++) Depth[i]=-1;
        Won=false; Live=0;
        if((Cells[Start]&8)==0) return;
        int count=1;
        queue[0]=Start; Depth[Start]=0; Parent[Start]=-1;
        for(int k=0;k<count;k++) {
            int v=queue[k],i=v%N;
            for(int d=0;d<4;d++) {
                if(Cells[i]==16 ? (v>=N)!=(d%2==1) : (Cells[i]&(1<<d))==0) continue;
                int j=Neighbor(i,d);
                if(j<0 || (Cells[j]!=16 && (Cells[j]&(1<<(d^2)))==0)) continue;
                int u=j+(Cells[j]==16 && d%2==1?N:0);
                if(Depth[u]>=0) continue;
                Depth[u]=Depth[v]+1; Parent[u]=i; queue[count++]=u;
            }
        }
        for(int i=0;i<N;i++) if(Depth[i]>=0 && (Cells[i]!=16 || Depth[i+N]>=0)) Live++;
        Won=Live==N && (Cells[End]&2)!=0;
    }
}

public sealed class Game : IDisposable {
    static SolidColorBrush Ink(string hex) {
        SolidColorBrush b=(SolidColorBrush)new BrushConverter().ConvertFromString("#"+hex);
        b.Freeze(); return b;
    }
    static Pen Line(Brush b,double width) {
        Pen p=new Pen(b,width);
        p.StartLineCap=p.EndLineCap=PenLineCap.Round; p.Freeze(); return p;
    }
    static readonly Brush mint=Ink("82DFCD"),blue=Ink("70B9FC"),purple=Ink("B49AFF"),
        white=Ink("EDF3FF"),muted=Ink("92AAC4"),dark=Ink("081724"),lit=Ink("12383F"),
        idle=Ink("12293D"),halo=Ink("2882DFCD"),edge=Ink("29465F");
    static readonly Pen on=Line(mint,3.8),off=Line(blue,3.4),glow=Line(halo,10),
        rim=Line(edge,1),hot=Line(Ink("347773"),1),hover=Line(white,1.3);
    readonly Random rng=new Random();
    readonly DispatcherTimer timer=new DispatcherTimer(DispatcherPriority.Background);
    readonly Stopwatch clock=new Stopwatch();
    long wonAt;
    readonly Style normalButton,primaryButton;
    
    readonly Border host;
    readonly Canvas board=new Canvas {Width=556,Height=268,ClipToBounds=true};
    readonly TextBlock hudTitle=Label("EZi Node Connect",17,mint);
    readonly TextBlock stats=Label("",13,white),hint=Label("",12,muted),status=Label("",12,mint);
    readonly Button fresh=new Button(), restart=new Button(), next=new Button();
    readonly Action failure;
    public Puzzle Map {get; private set;}
    public int Level {get; private set;}
    public long Score {get; private set;}
    public long BestScore {get {return best;}}
    public string LastError {get; private set;}
    public Action ProgressChanged {get; set;}
    long best;
    bool enabled,disposed;
    Tile[] tiles;
    Point[] centers;
    PulseLayer pulses;
    TextBlock output;
    int pitch;
    public bool Running {get {return timer.IsEnabled;}}
    static TextBlock Label(string s,double font,Brush color) {
        return new TextBlock {Text=s,FontSize=font,Foreground=color,VerticalAlignment=VerticalAlignment.Center};
    }
    static void Place(Canvas canvas,FrameworkElement child,double x,double y) {
        Canvas.SetLeft(child,x); Canvas.SetTop(child,y); canvas.Children.Add(child);
    }
    public Game(Window w,Border slot,Action failed) {
        host=slot; failure=failed;
        StackPanel root=new StackPanel {Width=556,Height=376,VerticalAlignment=VerticalAlignment.Top};
        Grid header=new Grid {Height=49,Width=556};
        header.ColumnDefinitions.Add(new ColumnDefinition {Width=GridLength.Auto});
        header.ColumnDefinitions.Add(new ColumnDefinition {Width=new GridLength(1,GridUnitType.Star)});
        hudTitle.FontFamily=stats.FontFamily=new FontFamily("Segoe UI");
        hudTitle.FontWeight=stats.FontWeight=FontWeights.SemiBold;
        hudTitle.Margin=new Thickness(0,0,12,0);
        hudTitle.TextWrapping=stats.TextWrapping=TextWrapping.NoWrap;
        header.Children.Add(hudTitle);
        stats.TextAlignment=TextAlignment.Right;
        Viewbox hudBox=new Viewbox {Child=stats,Stretch=Stretch.Uniform,StretchDirection=StretchDirection.DownOnly,
            HorizontalAlignment=HorizontalAlignment.Right,VerticalAlignment=VerticalAlignment.Center,MaxHeight=45};
        Grid.SetColumn(hudBox,1);
        header.Children.Add(hudBox);
        root.Children.Add(header);
        DrawingGroup pattern=new DrawingGroup();
        using(DrawingContext dc=pattern.Open()) {
            dc.DrawRectangle(dark,null,new Rect(0,0,16,16));
            dc.DrawEllipse(Ink("1C3448"),null,new Point(8,8),.85,.85);
        }
        DrawingBrush dots=new DrawingBrush(pattern) {TileMode=TileMode.Tile,ViewportUnits=BrushMappingMode.Absolute,Viewport=new Rect(0,0,16,16)};
        dots.Freeze();
        root.Children.Add(new Border {Child=board,Background=dots,CornerRadius=new CornerRadius(10),BorderBrush=edge,BorderThickness=new Thickness(1)});
        Grid footer=new Grid {Height=57};
        footer.ColumnDefinitions.Add(new ColumnDefinition {Width=GridLength.Auto});
        footer.ColumnDefinitions.Add(new ColumnDefinition {Width=new GridLength(1,GridUnitType.Star)});
        footer.ColumnDefinitions.Add(new ColumnDefinition {Width=GridLength.Auto});
        StackPanel info=new StackPanel {VerticalAlignment=VerticalAlignment.Center,Margin=new Thickness(8,0,8,0)};
        Grid.SetColumn(info,1);
        status.TextAlignment=hint.TextAlignment=TextAlignment.Center;
        status.TextTrimming=hint.TextTrimming=TextTrimming.CharacterEllipsis;
        info.Children.Add(status); info.Children.Add(hint); footer.Children.Add(info);
        StackPanel actions=new StackPanel {Orientation=Orientation.Horizontal,HorizontalAlignment=HorizontalAlignment.Right};
        normalButton=(Style)w.FindResource("Btn");
        primaryButton=(Style)w.FindResource("BtnPrimary");
        foreach(Button b in new Button[]{fresh,restart,next}) {
            b.Style=normalButton;
            b.Margin=new Thickness(b==next?8:0,0,0,0); b.Padding=new Thickness(10,6,10,6);
            b.VerticalAlignment=VerticalAlignment.Center;
            if(b==fresh) footer.Children.Add(b);
            else actions.Children.Add(b);
        }
        Grid.SetColumn(fresh,0);
        fresh.HorizontalAlignment=HorizontalAlignment.Left;
        fresh.Content="New game";
        fresh.ToolTip="Start at level 1 and keep your best score";
        fresh.Click+=delegate { Guard(delegate { Level=1; Score=0; NewMap(); }); };
        restart.Content="Restart";
        restart.Click+=delegate { Guard(delegate { if(!Map.Won) { Map.Reset(); Build(); } }); };
        next.Click+=delegate { Guard(delegate { if(Map.Won && Level<int.MaxValue) Level++; NewMap(); }); };
        Grid.SetColumn(actions,2);
        footer.Children.Add(actions); root.Children.Add(footer);
        timer.Interval=TimeSpan.FromMilliseconds(40);
        timer.Tick+=Tick;
        Level=1; NewMap(); host.Child=root;
    }
    void Guard(Action action) {
        if(disposed || !enabled) return;
        try { action(); } catch(Exception ex) { LastError=ex.ToString(); Dispose(); failure(); }
    }
    public void Restore(int level,long score,long record,int w,int h,int start,int end,int moves,int[] goal,int[] initial,int[] cells) {
        if(score<0 || record<score) throw new ArgumentException();
        Map=new Puzzle(level,w,h,start,end,moves,goal,initial,cells);
        Level=level; Score=score; best=record; wonAt=-2000;
        Build();
    }
    void NewMap() { Map=new Puzzle(rng,Level); Build(); }
    TextBlock Terminal(string name,int i,bool source) {
        Point p=centers[i];
        double x=source?4:494;
        Brush color=source?mint:purple;
        TextBlock text=Label(name,11,color);
        text.TextAlignment=TextAlignment.Center;
        text.FontWeight=FontWeights.SemiBold;
        double a=source?62:p.X+pitch*.5,b=source?p.X-pitch*.5:494;
        Place(board,new Border {Width=Math.Max(0,b-a),Height=3,Background=color},a,p.Y-1.5);
        Place(board,new Border {Child=text,Width=58,Height=42,Background=source?lit:Ink("282746"),
            CornerRadius=new CornerRadius(8),BorderThickness=new Thickness(1),BorderBrush=color},x,Math.Max(1,Math.Min(225,p.Y-21)));
        return text;
    }
    void Build() {
        board.Children.Clear();
        pitch=Math.Min(80,Math.Min(420/Map.W,256/Map.H));
        tiles=new Tile[Map.N]; centers=new Point[Map.N];
        for(int i=0;i<Map.N;i++) {
            double x=278+(i%Map.W-Map.W*.5)*pitch,y=134+(i/Map.W-Map.H*.5)*pitch;
            centers[i]=new Point(x+pitch*.5,y+pitch*.5);
            tiles[i]=new Tile(this,i);
            Place(board,tiles[i],x,y);
        }
        string[] names={"Prompt","CLIP","Sampler","VAE","Model"};
        Terminal(names[(Level-1)%names.Length],Map.Start,true);
        output=Terminal("Image\nOutput",Map.End,false);
        pulses=new PulseLayer(this); Place(board,pulses,0,0);
        Refresh();
    }
    bool FitsHud(string line,double size) {
        stats.FontSize=size;
        stats.Text=line;
        Size available=new Size(double.PositiveInfinity,double.PositiveInfinity);
        hudTitle.Measure(available);
        stats.Measure(available);
        return hudTitle.DesiredSize.Width+stats.DesiredSize.Width<=552;
    }
    void UpdateHud() {
        string level="Level  "+Level,moves="Moves  "+Map.Moves,score="Score  "+Score,record="Best  "+best;
        string roomy=level+"      "+moves+"      "+score+"      "+record;
        string compact=level+"   "+moves+"   "+score+"   "+record;
        hudTitle.Text="EZi Node Connect";
        if(FitsHud(roomy,13) || FitsHud(compact,13) || FitsHud(compact,12) || FitsHud(compact,11)) return;
        hudTitle.Text="Node Connect";
        if(FitsHud(compact,11)) return;
        FitsHud(level+"      "+moves+"\n"+score+"      "+record,12);
    }
    void Refresh() {
        UpdateHud();
        restart.Visibility=Map.Won?Visibility.Collapsed:Visibility.Visible;
        next.Style=Map.Won?primaryButton:normalButton;
        next.Content=Map.Won?"Next level  \u2192":"Shuffle";
        next.ToolTip=Map.Won?"Advance to level "+(Level+1L):"Generate a new puzzle at the same level";
        status.FontSize=Map.Won?17:12;
        status.FontWeight=Map.Won?FontWeights.SemiBold:FontWeights.Normal;
        status.Text=Map.Won?"\u2713  Level "+Level+" complete!    +"+Award()+" points":Map.Live+" / "+Map.N+" active    Connect all nodes to the output.";
        hint.Text=Map.Won?"All "+Map.N+" nodes connected in "+Map.Moves+(Map.Moves==1?" move.":" moves."):
            Map.Pairs>0?"Same numbers turn together. Bridges stay separate.":
            Map.Bridges>0?"Bridges cross without joining. Power both paths.":
            "Left click rotates right.  Right click rotates left.";
        output.Foreground=Map.Won?mint:purple;
        foreach(Tile t in tiles) t.InvalidateVisual();
        pulses.InvalidateVisual();
        Sync();
        if(ProgressChanged!=null) try { ProgressChanged(); } catch {}
    }
    int Award() { return Map.N*10+Math.Max(0,Map.Par*5-Math.Max(0,Map.Moves-Map.Par)*5); }
    void Rotate(int i,int dir) {
        Guard(delegate {
            if(!Map.Turn(i,dir)) return;
            tiles[i].Animate(dir);
            if(Map.Mate[i]>=0) tiles[Map.Mate[i]].Animate(dir);
            if(Map.Won) {
                wonAt=clock.ElapsedMilliseconds;
                Score+=Award();
                if(Score>best) {
                    best=Score;
                }
            }
            Refresh();
        });
    }
    public void Active(bool value) {
        enabled=value && !disposed;
        if(host.Child!=null) host.Child.IsEnabled=enabled;
        Sync();
    }
    void Sync() {
        bool run=enabled && Map.Live>0;
        if(enabled && !run) foreach(Tile t in tiles) if(t.Moving) { run=true; break; }
        if(run) { clock.Start(); timer.Start(); }
        else { timer.Stop(); clock.Stop(); }
    }
    void Tick(object sender,EventArgs e) {
        Guard(delegate {
            foreach(Tile t in tiles) if(t.Moving) t.Step();
            pulses.InvalidateVisual();
            if(Map.Live==0) Sync();
        });
    }
    public void Dispose() {
        if(disposed) return;
        disposed=true; ProgressChanged=null; enabled=false; timer.Stop(); timer.Tick-=Tick; clock.Stop(); host.Child=null;
    }
    sealed class Tile : FrameworkElement {
        readonly Game g;
        readonly int id;
        static readonly Pen numeral=Line(dark,1.55);
        static readonly Geometry[] digits=MakeDigits();
        static Geometry[] MakeDigits() {
            string[] strokes={"M -2,-2 L 0,-4 0,4 M -2,4 L 2,4",
                "M -2.5,-2 Q -2,-4 0,-4 C 3.5,-4 3,-1 1,1 L -2.5,4 2.5,4",
                "M -2.5,-3 Q 2.5,-5.5 2.5,-2 Q 2.5,0 0,0 Q 2.5,0 2.5,2 Q 2.5,5.5 -2.5,3",
                "M 1.5,4 L 1.5,-4 -2.8,1.5 3,1.5"};
            Geometry[] shapes=new Geometry[strokes.Length];
            for(int i=0;i<shapes.Length;i++) {
                shapes[i]=Geometry.Parse(strokes[i]); shapes[i].Freeze();
            }
            return shapes;
        }
        readonly TranslateTransform offset;
        static readonly Pen gap=Line(dark,8),capOn=Line(mint,1.5),capOff=Line(blue,1.5);
        readonly RotateTransform rotation=new RotateTransform();
        long started;
        double angle;
        public bool Moving {get {return rotation.Angle!=0;}}
        public Tile(Game owner,int i) {
            g=owner; id=i; Width=Height=g.pitch;
            Cursor=g.Map.Cells[i]>=15?Cursors.Arrow:Cursors.Hand;
            if(g.Map.Cells[i]==16) ToolTip="Bridge - horizontal and vertical paths are independent.";
            if(g.Map.Tag[i]>0) {
                ToolTip="Linked pair "+g.Map.Tag[i]+" - both nodes turn together.";
                offset=new TranslateTransform(Width/2,Width/2);
                offset.Freeze();
            }
            rotation.CenterX=rotation.CenterY=Width/2;
            RenderTransform=rotation;
        }
        public void Animate(int dir) {
            started=g.clock.ElapsedMilliseconds;
            angle=rotation.Angle-90*dir; rotation.Angle=angle;
        }
        public void Step() {
            double left=Math.Max(0,1-(g.clock.ElapsedMilliseconds-started)/150.0);
            rotation.Angle=angle*left*left;
        }
        protected override void OnMouseDown(MouseButtonEventArgs e) {
            e.Handled=true;
            if(e.ChangedButton==MouseButton.Left || e.ChangedButton==MouseButton.Right)
                g.Rotate(id,e.ChangedButton==MouseButton.Left?1:-1);
        }
        protected override void OnMouseEnter(MouseEventArgs e) { InvalidateVisual(); }
        protected override void OnMouseLeave(MouseEventArgs e) { InvalidateVisual(); }
        protected override void OnRender(DrawingContext dc) {
            double r=Width/2;
            bool live=g.Map.Depth[id]>=0;
            int bits=g.Map.Cells[id];
            Brush color=live?mint:blue;
            Point center=new Point(r,r);
            dc.DrawRectangle(Brushes.Transparent,null,new Rect(0,0,Width,Width));
            dc.DrawRoundedRectangle(live?lit:idle,IsMouseOver && !g.Map.Won?hover:live?hot:rim,
                new Rect(4,4,Width-8,Width-8),9,9);
            if(bits==16) {
                dc.DrawLine(g.Map.Depth[id+g.Map.N]>=0?on:off,new Point(0,r),new Point(Width,r));
                dc.DrawLine(gap,new Point(r,0),new Point(r,Width));
                dc.DrawLine(live?on:off,new Point(r,0),new Point(r,Width));
                for(int y=-5;y<=5;y+=10) dc.DrawLine(live?capOn:capOff,new Point(r-3,r+y),new Point(r+3,r+y));
                return;
            }
            for(int d=0;d<4;d++) if((bits&(1<<d))!=0) {
                int dx=d==1?1:d==3?-1:0,dy=d==2?1:d==0?-1:0;
                Point end=new Point(r+dx*r,r+dy*r);
                if(live) dc.DrawLine(glow,center,end);
                dc.DrawLine(live?on:off,center,end);
                dc.DrawEllipse(color,null,new Point(r+dx*(r-5),r+dy*(r-5)),3,3);
            }
            if(offset!=null) {
                dc.DrawEllipse(dark,null,center,9,9);
                dc.DrawEllipse(purple,null,center,7.7,7.7);
                dc.PushTransform(offset);
                dc.DrawGeometry(null,numeral,digits[g.Map.Tag[id]-1]);
                dc.Pop();
                return;
            }
            double radius=Math.Min(9,r*.29);
            dc.DrawEllipse(dark,live?on:off,center,radius,radius);
            dc.DrawEllipse(live?white:blue,null,center,2.4,2.4);
        }
    }
    sealed class PulseLayer : FrameworkElement {
        static readonly Pen outline=Line(mint,1.8),soft=Line(Ink("1282DFCD"),34),
            middle=Line(Ink("2282DFCD"),18),bright=Line(Ink("4482DFCD"),8);
        static readonly Brush wash=Ink("2082DFCD");
        static readonly Rect frame=new Rect(1,1,554,266);
        void Victory(DrawingContext dc) {
            double ms=g.clock.ElapsedMilliseconds-g.wonAt;
            if(ms<1400) {
                double intensity=ms<240?ms/240:Math.Pow((1400-ms)/1160,2);
                dc.PushOpacity(intensity);
                dc.DrawRoundedRectangle(wash,soft,frame,9,9);
                dc.DrawRoundedRectangle(null,middle,frame,9,9);
                dc.DrawRoundedRectangle(null,bright,frame,9,9);
                dc.Pop();
                double x=(ms-100)*.62-80;
                foreach(Point c in g.centers) {
                    double power=1-Math.Abs(c.X-x)/105;
                    if(power<=0) continue;
                    dc.PushOpacity(power);
                    dc.DrawEllipse(halo,glow,c,g.pitch*.29,g.pitch*.29);
                    dc.DrawEllipse(white,null,c,5,5);
                    dc.Pop();
                }
            }
            dc.DrawRoundedRectangle(null,outline,frame,9,9);
        }
        readonly Game g;
        public PulseLayer(Game game) {g=game; Width=556; Height=268; IsHitTestVisible=false;}
        protected override void OnRender(DrawingContext dc) {
            double time=g.clock.ElapsedMilliseconds/420.0;
            Puzzle m=g.Map;
            for(int i=0;i<m.N;i++) {
                int j=i+m.N;
                if(m.Depth[j]>=0) Flow(dc,g.centers[m.Parent[j]],g.centers[i],time-m.Depth[j]);
                if(m.Depth[i]<0) continue;
                Point b=g.centers[i],a=i==m.Start?new Point(62,b.Y):g.centers[m.Parent[i]];
                Flow(dc,a,b,time-m.Depth[i]);
            }
            if(m.Won) {
                Victory(dc);
                Point p=g.centers[m.End];
                Flow(dc,p,new Point(494,p.Y),time-m.Depth[m.End]-1);
            }
        }
        static void Flow(DrawingContext dc,Point a,Point b,double time) {
            double u=time-3*Math.Floor(time/3);
            if(u>1) return;
            Point p=a+(b-a)*u;
            dc.DrawEllipse(halo,null,p,7,7);
            dc.DrawEllipse(white,null,p,2.7,2.7);
        }
    }
}
}


'@
        $refs=@([Windows.Window].Assembly.Location,[Windows.Media.Brush].Assembly.Location,
            [Windows.Threading.Dispatcher].Assembly.Location,[System.Xaml.XamlReader].Assembly.Location,'System.dll','System.Core.dll')
        $NC.Phase='Compiling game'
        $NC.Job=[powershell]::Create()
        [void]$NC.Job.AddCommand('Add-Type').AddParameter('TypeDefinition',$source).AddParameter('ReferencedAssemblies',[string[]]$refs).AddParameter('IgnoreWarnings',$true).AddParameter('ErrorAction','Stop')
        $NC.Pending=$NC.Job.BeginInvoke()
        $NC.Poll=[Windows.Threading.DispatcherTimer]::new()
        $NC.Poll.Interval=[timespan]::FromMilliseconds(80)
        $NC.Poll.Add_Tick({
            if (!$NC.Pending.IsCompleted) { return }
            $NC.Poll.Stop()
            try {
                [void]$NC.Job.EndInvoke($NC.Pending)
                New-GamePanel
            } catch { Set-GameFailure $_; Disable-Game }
            finally { $NC.Job.Dispose(); $NC.Job=$null; $NC.Pending=$null; $NC.Poll=$null }
        })
        $NC.Poll.Start()
    } catch {
        Set-GameFailure $_
        if ($NC.Job) { try { $NC.Job.Dispose() } catch {} }
        Disable-Game
    }
}
$ui.PlayBtn.Add_Click({ Start-NodeConnect })
$win.Add_SourceInitialized({
    try { Add-Type -AssemblyName System.Windows.Forms } catch {}
    Fit-Installer
})
$win.Add_SizeChanged({ Keep-InView })
$win.Add_LocationChanged({ if ($win.WindowState -eq 'Normal') { Fit-Installer } })
$win.Add_StateChanged({ Sync-Game; if ($win.WindowState -eq 'Normal') { Fit-Installer; Keep-InView } else { Stop-PlayGlow } })
$win.Add_IsVisibleChanged({ Sync-Game })
$ui.Overlay.Add_IsVisibleChanged({ Sync-Game })
$win.Add_Closed({
    $NC.Closed=$true
    if ($NC.SaveTimer) { $NC.SaveTimer.Stop() }
    Save-NodeConnect
    try {
        if ($NC.Poll) { $NC.Poll.Stop() }
        if ($NC.Game) { $NC.Game.Dispose() }
        if ($NC.Job) { $NC.Job.Dispose() }
    } catch {}
})
if ($GameTest) {
    $win.Add_PreviewKeyDown({
        param($sender,$e)
        if ($S.Finished -or $ui.Overlay.IsVisible) { return }
        if ($e.Key -in 'F8','F9','F10') {
            $e.Handled=$true
            if ($e.Key -eq 'F8') { Handle-Line '##ERR|Simulated node' }
            if ($e.Key -eq 'F10') { Handle-Line '##FATAL|Simulated failure|Test mode. No files were changed.' }
            else { Handle-Line '##DONE' }
            Finish
            $ui.ResultText.Text='TEST MODE - '+$ui.ResultText.Text
        }
    })
}

$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(200)
$timer.Add_Tick({
    if ($NC.WaitForFolder -and $NC.Dirty -and [DateTime]::UtcNow -gt $NC.NextCheck) {
        $NC.NextCheck=[DateTime]::UtcNow.AddSeconds(2)
        Save-NodeConnect
    }
    try {
        Read-Log
        $ui.ElapsedText.Text = 'Elapsed  ' + (Format-Time $S.Watch.Elapsed)
        if ($S.StepWatch.IsRunning) { $ui.StepTime.Text = Format-Time $S.StepWatch.Elapsed }
        if ($S.NetWatch.IsRunning -and $S.NetWatch.ElapsedMilliseconds -ge 1000) { Update-Net }
        elseif ($S.PipTotal -gt 0) { Update-DlText }
        if (-not $S.Finished -and $S.Proc -and $S.Proc.HasExited) {
            Read-Log
            if ($S.Pending) { Handle-Line $S.Pending; $S.Pending = '' }
            Finish
        }
    } catch { }
})

$win.Add_MouseLeftButtonDown({ try { $win.DragMove() } catch { } })
$ui.MinBtn.Add_Click({ $win.WindowState = 'Minimized' })
$ui.CloseBtn.Add_Click({ $win.Close() })
$ui.ActionBtn.Add_Click({ $win.Close() })
$ui.LogBtn.Add_Click({ Open-Log })
$ui.CopyBtn.Add_Click({ Copy-Details })
$ui.LaunchBtn.Add_Click({
    Save-NodeConnect
    try { Start-Process -FilePath $LauncherLnk -WorkingDirectory $InstallDir } catch { }
    $win.Close()
})
$ui.FolderBtn.Add_Click({ Start-Process -FilePath "$env:SystemRoot\explorer.exe" -ArgumentList "`"$InstallDir`"" })

function Show-StopDialog {
    if ($ui.Overlay.Visibility -eq 'Visible') { return }
    if ($S.DirExisted) {
        $ui.DelCheck.IsChecked = $false
        $ui.DelCheck.Visibility = 'Collapsed'
    }
    $ui.Overlay.Opacity = 0
    $ui.Overlay.Visibility = 'Visible'
    $d = [Windows.Duration]::new([TimeSpan]::FromMilliseconds(160))
    $fade = New-Object System.Windows.Media.Animation.DoubleAnimation(0, 1, $d)
    $ui.Overlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fade)
    $grow = New-Object System.Windows.Media.Animation.DoubleAnimation(0.94, 1, $d)
    $grow.EasingFunction = New-Object System.Windows.Media.Animation.QuadraticEase
    $ui.CardScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $grow)
    $ui.CardScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $grow)
    [void]$ui.DlgKeep.Focus()
}

function Hide-StopDialog {
    $ui.Overlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
    $ui.Overlay.Visibility = 'Collapsed'
}

function Remove-Unfinished {
    if ($S.DirExisted -or -not (Test-Path -LiteralPath $InstallDir)) { return }
    $cmd = 'ping -n 3 127.0.0.1 >nul & attrib -r "' + $InstallDir + '\*" /s /d >nul 2>&1 & rd /s /q "' + $InstallDir + '"'
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "$env:SystemRoot\System32\cmd.exe"
    $psi.Arguments = '/d /s /c "' + $cmd + '"'
    $psi.WorkingDirectory = $BaseDir
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    [void][Diagnostics.Process]::Start($psi)
}

$ui.DlgKeep.Add_Click({ Hide-StopDialog })
$ui.DlgStop.Add_Click({
    $S.StopConfirmed = $true
    $timer.Stop()
    Stop-Worker
    if (!$GameTest -and $ui.DelCheck.IsChecked) { Remove-Unfinished }
    $win.Close()
})
$win.Add_PreviewKeyDown({
    param($sender, $e)
    if ($e.Key -eq 'Escape' -and $ui.Overlay.Visibility -eq 'Visible') { Hide-StopDialog; $e.Handled = $true }
})

$win.Add_Closing({
    param($sender, $e)
    if ($S.StopConfirmed) { return }
    if (($GameTest -and !$S.Finished) -or ($S.Proc -and -not $S.Proc.HasExited)) {
        $e.Cancel = $true
        Show-StopDialog
    }
})

function Bring-ToFront {
    try {
        $win.WindowState = 'Normal'
        $win.Topmost = $true
        [void]$win.Activate()
        [void]$win.Focus()
        $t = New-Object System.Windows.Threading.DispatcherTimer
        $t.Interval = [TimeSpan]::FromMilliseconds(600)
        $t.Add_Tick({ $win.Topmost = $false; $this.Stop() })
        $t.Start()
    } catch { }
}

$win.Add_ContentRendered({
    Bring-ToFront
    Start-PlayGlow
    if ($GameTest) {
        $ui.LogBtn.IsEnabled=$false
        $ui.CopyBtn.IsEnabled=$false
        $S.DirExisted=$true
        $ui.SubText.Text='TEST R15    F8 - Errors    F9 - Success    F10 - Failure'
        $ui.SubText.ToolTip=$PSCommandPath
        $win.Title="TEST R15 - $PSCommandPath"
        Handle-Line '##STEP|1|Preparation'
        Handle-Line '##STEP|2|Preview only - no installation'
        $ui.CurrentText.Text='Preview only - no installation'
        return
    }
    if ($Flag) {
        if (Test-Path -LiteralPath "$Flag.cancel") {
            try { Remove-Item -LiteralPath "$Flag.cancel" -Force } catch { }
            $win.Close()
            return
        }
        try { [IO.File]::WriteAllText($Flag, 'ok') } catch { }
    }
    Start-Worker
})

try {
    [void]$win.ShowDialog()
} catch {
    Write-FailFlag
    Stop-Worker
    exit 1
}
