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
<Style TargetType="Button"><Setter Property="Foreground" Value="#C5D4DB"/><Setter Property="Background" Value="Transparent"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Padding" Value="8,6"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="surface" CornerRadius="6" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="surface" Property="Background" Value="#20FFFFFF"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
</Window.Resources>
<Border Margin="3" CornerRadius="15" BorderThickness="1" Background="#01182028" Padding="14,10,14,10">
<Border.BorderBrush><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#C099E4D5" Offset="0"/><GradientStop Color="#207CAAC0" Offset="0.42"/><GradientStop Color="#10FFFFFF" Offset="0.6"/><GradientStop Color="#909F9FE4" Offset="1"/></LinearGradientBrush></Border.BorderBrush>
<StackPanel>
<Grid x:Name="Header" Background="Transparent" Margin="0,0,0,8"><TextBlock x:Name="Date" FontSize="10" Foreground="#AABCCB" VerticalAlignment="Center"/><StackPanel Orientation="Horizontal" HorizontalAlignment="Right"><Button x:Name="Pin" Content="◇" ToolTip="切换置顶"/><Button x:Name="Close" Content="×" ToolTip="关闭"/></StackPanel></Grid>
<ScrollViewer MaxHeight="550" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><StackPanel x:Name="Rows"/></ScrollViewer>
<Button x:Name="New" Content="＋  新建" HorizontalContentAlignment="Left" Margin="0,8,0,0" Foreground="#B5DDD4"/>
</StackPanel></Border></Window>
"@
$script:window = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($xaml))
$script:rows = $window.FindName('Rows')
$window.FindName('Date').Text = (Get-Date -Format 'MM / dd') + '   ·   留白'
$window.FindName('Header').Add_MouseLeftButtonDown({ if ($_.OriginalSource -isnot [Windows.Controls.Button]) { $script:window.DragMove() } })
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
$window.FindName('New').Add_Click({ Edit-Item $null })
Render-Rows
if ($SmokeTest) {
    $window.Show(); $window.UpdateLayout()
    if ($window.ActualWidth -ne 304) { throw 'Unexpected width' }
    $window.Close(); 'WPF transparent window smoke test OK'; exit
}
$null = $window.ShowDialog()
