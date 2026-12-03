param([switch]$SmokeTest)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$script:file = Join-Path $PSScriptRoot 'entries.json'
$script:items = @()
if (Test-Path $file) { $script:items = @(Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json) }
function Save-Data {
    $temp = "$script:file.tmp"
    ConvertTo-Json -InputObject @($script:items) -Depth 8 | Set-Content -LiteralPath $temp -Encoding UTF8
    if (Test-Path $script:file) { [IO.File]::Replace($temp, $script:file, "$script:file.bak") } else { [IO.File]::Move($temp, $script:file) }
}
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="留白 · 桌面日记" Width="304" SizeToContent="Height" WindowStyle="None" AllowsTransparency="True" Background="Transparent" ResizeMode="NoResize" FontFamily="Microsoft YaHei UI" Foreground="#F1F5F9" Topmost="True" Left="100" Top="100">
<Window.Resources>
<Style TargetType="CheckBox"><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox"><Border Width="14" Height="14" CornerRadius="4" BorderThickness="1" BorderBrush="#809EC9C3" Background="#01FFFFFF"><TextBlock x:Name="Tick" Text="✓" FontSize="11" Foreground="#B5E8D8" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/></Border><ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="Tick" Property="Visibility" Value="Visible"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="Expander"><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Expander"><StackPanel><ToggleButton IsChecked="{Binding IsExpanded, RelativeSource={RelativeSource TemplatedParent}}" Background="Transparent" BorderThickness="0" Foreground="{TemplateBinding Foreground}" HorizontalContentAlignment="Left"><ToggleButton.Template><ControlTemplate TargetType="ToggleButton"><StackPanel Orientation="Horizontal"><TextBlock x:Name="Arrow" Text="›" Margin="0,0,8,0" Foreground="#83B6AE"/><ContentPresenter/></StackPanel><ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="Arrow" Property="Text" Value="⌄"/></Trigger></ControlTemplate.Triggers></ControlTemplate></ToggleButton.Template><ContentPresenter Content="{TemplateBinding Header}"/></ToggleButton><ContentPresenter x:Name="Items" Content="{TemplateBinding Content}" Margin="0,5,0,0"/></StackPanel><ControlTemplate.Triggers><Trigger Property="IsExpanded" Value="False"><Setter TargetName="Items" Property="Visibility" Value="Collapsed"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="Button"><Setter Property="Foreground" Value="#C5D4DB"/><Setter Property="Background" Value="Transparent"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Padding" Value="8,6"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="surface" CornerRadius="6" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="surface" Property="Background" Value="#20FFFFFF"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
</Window.Resources>
<Border Margin="3" CornerRadius="20" BorderThickness="1" Padding="20,14,20,16"><Border.Background><RadialGradientBrush Center="0.5,0.46" GradientOrigin="0.5,0.46" RadiusX="0.52" RadiusY="0.56"><GradientStop Color="#B52C3741" Offset="0"/><GradientStop Color="#A42C3741" Offset="0.43"/><GradientStop Color="#6835414C" Offset="0.68"/><GradientStop Color="#253D4C58" Offset="0.86"/><GradientStop Color="#003D4C58" Offset="1"/></RadialGradientBrush></Border.Background>
<Border.BorderBrush><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#5899E4D5" Offset="0"/><GradientStop Color="#207CAAC0" Offset="0.42"/><GradientStop Color="#10FFFFFF" Offset="0.6"/><GradientStop Color="#389F9FE4" Offset="1"/></LinearGradientBrush></Border.BorderBrush>
<StackPanel>
<Grid Margin="0,0,0,12"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions><Border x:Name="Header" Background="#183D5362" CornerRadius="7" Cursor="SizeAll" ToolTip="按住这里拖动窗口" Padding="8,7"><StackPanel><TextBlock Text="⠿   拖动" FontSize="11" Foreground="#D0DEE5"/><TextBlock x:Name="Date" FontSize="9" Foreground="#90A9B9" Margin="0,4,0,0"/></StackPanel></Border><StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center" Margin="5,0,0,0"><Button x:Name="Pin" Content="◇" ToolTip="切换置顶"/><Button x:Name="Close" Content="×" ToolTip="关闭"/></StackPanel></Grid>
<ScrollViewer MaxHeight="550" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><StackPanel x:Name="Rows"/></ScrollViewer>
<Grid Margin="0,10,0,0"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="30"/></Grid.ColumnDefinitions><Border Background="#26374856" CornerRadius="6" Padding="8,6"><TextBox x:Name="QuickTitle" Background="Transparent" BorderThickness="0" Foreground="#EDF3F7" CaretBrush="#B5DDD4" FontSize="12" VerticalContentAlignment="Center" ToolTip="输入标题，Enter 保存；分组 / 标题 可指定分组"/></Border><Button x:Name="New" Grid.Column="1" Content="✓" ToolTip="保存记录" Foreground="#B5DDD4" Padding="5,6"/></Grid>
</StackPanel></Border></Window>
"@
$script:window = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($xaml))
$script:rows = $window.FindName('Rows')
$window.FindName('Date').Text = (Get-Date -Format 'MM / dd') + '   ·   留白'
$window.FindName('Header').Add_MouseLeftButtonDown({ $script:window.DragMove(); $_.Handled = $true })
$window.FindName('Close').Add_Click({ $script:window.Close() })
$window.FindName('Pin').Add_Click({ $script:window.Topmost = -not $script:window.Topmost })
function Edit-Item($item) {
    $dialog = [Windows.Window]::new()
    $dialog.Title = '记录'; $dialog.Width = 360; $dialog.SizeToContent = 'Height'; $dialog.ResizeMode = 'NoResize'
    $dialog.Owner = $script:window; $dialog.WindowStartupLocation = 'CenterOwner'
    $dialog.Background = '#17212B'; $dialog.Foreground = '#EDF3F7'; $dialog.FontFamily = 'Microsoft YaHei UI'
    $panel = [Windows.Controls.StackPanel]::new(); $panel.Margin = '22'; $dialog.Content = $panel
    $fields = @{}
    foreach ($pair in @(@('group','项目 / 分组'), @('title','标题'), @('description','描述 / 日记'))) {
        $label = [Windows.Controls.TextBlock]::new(); $label.Text = $pair[1]; $label.Margin = '0,8,0,6'; $panel.Children.Add($label) | Out-Null
        $input = [Windows.Controls.TextBox]::new(); $input.Padding = '9'; $input.Background = '#243340'; $input.Foreground = '#EDF3F7'; $input.BorderThickness = '0'
        if ($item) { $input.Text = $item.($pair[0]) }
        if ($pair[0] -eq 'description') { $input.AcceptsReturn = $true; $input.Height = 110; $input.TextWrapping = 'Wrap' }
        $fields[$pair[0]] = $input; $panel.Children.Add($input) | Out-Null
    }
    if (-not $item) { $fields.group.Text = '日常' }
    $save = [Windows.Controls.Button]::new(); $save.Content = '保存'; $save.Margin = '0,18,0,0'; $save.Padding = '10'
    $panel.Children.Add($save) | Out-Null
    $save.Add_Click({
        if (-not $fields.title.Text.Trim()) { $fields.title.Focus(); return }
        $group = $fields.group.Text.Trim(); if (-not $group) { $group = '日常' }
        if ($item) { $item.group = $group; $item.title = $fields.title.Text.Trim(); $item.description = $fields.description.Text }
        else { $script:items += [pscustomobject]@{ id=[guid]::NewGuid().ToString(); group=$group; title=$fields.title.Text.Trim(); description=$fields.description.Text; done=$false; created=(Get-Date -Format o) } }
        Save-Data; $dialog.Close(); Render-Rows
    }.GetNewClosure())
    if ($item) {
        $delete = [Windows.Controls.Button]::new(); $delete.Content = '删除记录'; $delete.Margin = '0,8,0,0'; $panel.Children.Add($delete) | Out-Null
        $delete.Add_Click({
            if ([Windows.MessageBox]::Show('删除这条记录？','确认','YesNo') -eq 'Yes') {
                $script:items = @($script:items | Where-Object id -ne $item.id); Save-Data; $dialog.Close(); Render-Rows
            }
        }.GetNewClosure())
    }
    $dialog.Add_ContentRendered({ $fields.title.Focus() }.GetNewClosure())
    $null = $dialog.ShowDialog()
}
function Render-Rows {
    $script:rows.Children.Clear()
    foreach ($group in ($script:items | Group-Object group)) {
        $expander = [Windows.Controls.Expander]::new(); $expander.IsExpanded = $true
        $expander.Header = $group.Name; $expander.Foreground = '#AAC9CC'; $expander.FontSize = 11; $expander.Margin = '0,7,0,3'
        $stack = [Windows.Controls.StackPanel]::new(); $expander.Content = $stack
        foreach ($item in $group.Group) {
            $row = [Windows.Controls.DockPanel]::new(); $row.Margin = '12,3,0,3'; $row.LastChildFill = $true
            $check = [Windows.Controls.CheckBox]::new(); $check.IsChecked = $item.done; $check.VerticalAlignment = 'Center'; $check.Margin = '10,0,3,0'
            [Windows.Controls.DockPanel]::SetDock($check,'Right'); $row.Children.Add($check) | Out-Null
            $check.Add_Click({ $item.done = [bool]$this.IsChecked; Save-Data; Render-Rows }.GetNewClosure())
            $button = [Windows.Controls.Button]::new(); $button.HorizontalContentAlignment = 'Left'; $button.Padding = '4,7'; $button.ToolTip = if ($item.description) { $item.description } else { '点击编辑' }
            $text = [Windows.Controls.TextBlock]::new(); $text.Text = $item.title; $text.TextTrimming = 'CharacterEllipsis'; $text.FontSize = 12
            if ($item.done) { $text.TextDecorations = [Windows.TextDecorations]::Strikethrough; $text.Opacity = .4 }
            $button.Content = $text; $button.Add_Click({ Edit-Item $item }.GetNewClosure()); $row.Children.Add($button) | Out-Null
            $stack.Children.Add($row) | Out-Null
        }
        $script:rows.Children.Add($expander) | Out-Null
    }
}
function Add-QuickItem {
    $inputBox = $script:window.FindName('QuickTitle')
    $title = $inputBox.Text.Trim()
    if (-not $title) { return }
    $group = '日常'
    if ($script:items.Count -gt 0) { $group = $script:items[-1].group }
    if ($title -match '^(.+?)\s*/\s*(.+)$') { $group = $Matches[1].Trim(); $title = $Matches[2].Trim() }
    $script:items += [pscustomobject]@{ id=[guid]::NewGuid().ToString(); group=$group; title=$title; description=''; done=$false; created=(Get-Date -Format o) }
    Save-Data
    $inputBox.Clear()
    Render-Rows
    $null = $inputBox.Focus()
}
$window.FindName('New').Add_Click({ Add-QuickItem })
$window.FindName('QuickTitle').Add_KeyDown({ if ($_.Key -eq 'Return') { Add-QuickItem; $_.Handled = $true } })
if ($SmokeTest) {
    $script:items = @(
        [pscustomobject]@{id='test1';group='研究 · Research';title='阅读今天的论文';description='记录机制、实验与下一步';done=$false},
        [pscustomobject]@{id='test2';group='研究 · Research';title='整理实验记录';description='';done=$true},
        [pscustomobject]@{id='test3';group='生活 · Life';title='留一点时间给自己';description='';done=$false}
    )
}
Render-Rows
if ($SmokeTest) {
    $window.Show(); $window.UpdateLayout()
    if ($window.ActualWidth -ne 304) { throw 'Unexpected width' }
        if ($script:rows.Children.Count -ne 2) { throw 'Group rendering failed' }
    $bitmap = [Windows.Media.Imaging.RenderTargetBitmap]::new(304,[int]$window.ActualHeight,96,96,[Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($window)
    $encoder = [Windows.Media.Imaging.PngBitmapEncoder]::new()
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $stream = [IO.File]::Create((Join-Path $PSScriptRoot 'preview.png'))
    $encoder.Save($stream); $stream.Dispose()
    $window.Close(); 'WPF transparent window smoke test OK'; exit
}
$null = $window.ShowDialog()
