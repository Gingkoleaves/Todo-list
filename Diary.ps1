param([switch]$SmokeTest)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$global:file = Join-Path $PSScriptRoot 'entries.json'
$global:groups = @()
$global:selected = ''
$global:archiveOpen = @{}
$global:groupClosed = @{}
$global:folded = $false
$global:items = @()
if (Test-Path $file) { $global:items = @((Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ }) }
$global:groupFile = Join-Path $PSScriptRoot 'groups.json'
if (Test-Path $groupFile) { $global:groups = @((Get-Content $groupFile -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ }) }
$global:groups = @(@($global:groups) + @($global:items | ForEach-Object { $_.group }) | Where-Object { $_ } | Select-Object -Unique)
function Save-Data {
    if ($SmokeTest) { return }
    ConvertTo-Json -InputObject @($global:groups) | Set-Content $global:groupFile -Encoding UTF8
    $temp = "$global:file.tmp"
    ConvertTo-Json -InputObject @($global:items) -Depth 8 | Set-Content -LiteralPath $temp -Encoding UTF8
    if (Test-Path $global:file) { [IO.File]::Replace($temp, $global:file, "$global:file.bak") } else { [IO.File]::Move($temp, $global:file) }
}
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="留白 · 桌面日记" Width="380" Height="480" MinWidth="330" MinHeight="280" WindowStyle="None" AllowsTransparency="True" Background="Transparent" ResizeMode="CanResizeWithGrip" FontFamily="Microsoft YaHei UI" Foreground="#F1F5F9" Topmost="True" Left="100" Top="100">
<Window.Resources>
<Style TargetType="CheckBox"><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox"><Border Width="14" Height="14" CornerRadius="4" BorderThickness="1" BorderBrush="#809EC9C3" Background="#01FFFFFF"><TextBlock x:Name="Tick" Text="✓" FontSize="11" Foreground="#B5E8D8" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/></Border><ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="Tick" Property="Visibility" Value="Visible"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="Expander"><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Expander"><StackPanel><ToggleButton IsChecked="{Binding IsExpanded, RelativeSource={RelativeSource TemplatedParent}}" Background="Transparent" BorderThickness="0" Foreground="{TemplateBinding Foreground}" HorizontalContentAlignment="Left"><ToggleButton.Template><ControlTemplate TargetType="ToggleButton"><StackPanel Orientation="Horizontal"><TextBlock x:Name="Arrow" Text="›" Margin="0,0,8,0" Foreground="#83B6AE"/><ContentPresenter/></StackPanel><ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="Arrow" Property="Text" Value="⌄"/></Trigger></ControlTemplate.Triggers></ControlTemplate></ToggleButton.Template><ContentPresenter Content="{TemplateBinding Header}"/></ToggleButton><ContentPresenter x:Name="Items" Content="{TemplateBinding Content}" Margin="0,5,0,0"/></StackPanel><ControlTemplate.Triggers><Trigger Property="IsExpanded" Value="False"><Setter TargetName="Items" Property="Visibility" Value="Collapsed"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="Button"><Setter Property="Foreground" Value="#C5D4DB"/><Setter Property="Background" Value="Transparent"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Padding" Value="8,6"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="surface" CornerRadius="6" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="surface" Property="Background" Value="#20FFFFFF"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
</Window.Resources>
<Border Margin="3" CornerRadius="20" BorderThickness="0" Padding="12,8,12,12"><Border.Background><SolidColorBrush Color="#01182028"/></Border.Background>

<Grid><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<Grid Margin="0,0,0,12"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions><Border x:Name="Header" Background="#803D5362" CornerRadius="7" Cursor="SizeAll" ToolTip="按住这里拖动窗口" Padding="8,7"><StackPanel><TextBlock x:Name="Date" FontSize="19" FontWeight="Bold" Foreground="#FFFFFF" Margin="0,4,0,0"/></StackPanel></Border><StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center" Margin="5,0,0,0"><Button x:Name="Fold" Content="⌄" ToolTip="展开 / 收起全部"/><Button x:Name="Pin" Content="◇" ToolTip="切换置顶"/><Button x:Name="Close" Content="×" ToolTip="关闭"/></StackPanel></Grid>
<Grid x:Name="GroupInput" Grid.Row="3" Margin="0,8,0,8"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="30"/></Grid.ColumnDefinitions><Border Background="#26374856" CornerRadius="6" Padding="8,7"><Grid><TextBox x:Name="QuickGroup" Background="Transparent" BorderThickness="0" Foreground="#FFFFFF" CaretBrush="#FFFFFF" FontSize="14"/><TextBlock x:Name="QuickGroupHint" Text="新建组" Foreground="#B8C8D2" FontSize="14" IsHitTestVisible="False"/></Grid></Border><Button x:Name="NewGroup" Grid.Column="1" Content="✓" Foreground="#DAFFF2"/></Grid><ScrollViewer x:Name="ListArea" Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><StackPanel x:Name="Rows"/></ScrollViewer><Grid x:Name="ItemInput" Grid.Row="2" Margin="0,8,0,8"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="30"/></Grid.ColumnDefinitions><Border Background="#26374856" CornerRadius="6" Padding="8,7"><Grid><TextBox x:Name="QuickTitle" Background="Transparent" BorderThickness="0" Foreground="#FFFFFF" CaretBrush="#FFFFFF" FontSize="14"/><TextBlock x:Name="QuickTitleHint" Text="新建事项" Foreground="#B8C8D2" FontSize="14" IsHitTestVisible="False"/></Grid></Border><Button x:Name="New" Grid.Column="1" Content="✓" Foreground="#DAFFF2"/></Grid></Grid></Border></Window>
"@
$global:window = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($xaml))
$global:rows = $window.FindName('Rows')
$window.FindName('Date').Text = (Get-Date -Format 'yyyy / MM / dd')
$window.FindName('Header').Add_MouseLeftButtonDown({ $global:window.DragMove(); $_.Handled = $true })
$window.FindName('Fold').Add_Click({
    $global:folded = -not $global:folded
    if ($global:folded) { $global:expandedHeight = $window.Height; $window.MinHeight = 60; $window.Height = 70 } else { $window.MinHeight = 280; $window.Height = $global:expandedHeight }
    foreach ($id in @('GroupInput','ItemInput','ListArea')) { $window.FindName($id).Visibility = if ($global:folded) { 'Collapsed' } else { 'Visible' } }
    $window.FindName('Fold').Content = if ($global:folded) { '›' } else { '⌄' }
})
$window.FindName('Close').Add_Click({ $global:window.Close() })
$window.FindName('Pin').Add_Click({ $global:window.Topmost = -not $global:window.Topmost })
function Edit-Item($item) {
    $dialog = [Windows.Window]::new()
    $dialog.Title = '记录'; $dialog.Width = 360; $dialog.SizeToContent = 'Height'; $dialog.ResizeMode = 'NoResize'
    $dialog.Owner = $global:window; $dialog.WindowStartupLocation = 'CenterOwner'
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
        $group = $fields.group.Text.Trim(); if (-not $group) { return }
        if ($item) { $item.group = $group; $item.title = $fields.title.Text.Trim(); $item.description = $fields.description.Text }
        else { $global:items += [pscustomobject]@{ id=[guid]::NewGuid().ToString(); group=$group; title=$fields.title.Text.Trim(); description=$fields.description.Text; done=$false; created=(Get-Date -Format o) } }
        Save-Data; $dialog.Close(); Render-Rows
    }.GetNewClosure())
    if ($item) {
        $delete = [Windows.Controls.Button]::new(); $delete.Content = '删除记录'; $delete.Margin = '0,8,0,0'; $panel.Children.Add($delete) | Out-Null
        $delete.Add_Click({
            if ([Windows.MessageBox]::Show('删除这条记录？','确认','YesNo') -eq 'Yes') {
                $global:items = @($global:items | Where-Object id -ne $item.id); Save-Data; $dialog.Close(); Render-Rows
            }
        }.GetNewClosure())
    }
    $dialog.Add_ContentRendered({ $fields.title.Focus() }.GetNewClosure())
    $null = $dialog.ShowDialog()
}
function Make-Row($item) {
    $row = [Windows.Controls.DockPanel]::new(); $row.Margin = '8,3,0,3'
    $check = [Windows.Controls.CheckBox]::new(); $check.IsChecked = $item.done; $check.VerticalAlignment = 'Center'; $check.Margin = '9,0,3,0'
    $check.ToolTip = if ($item.done) { '恢复事项' } else { '归档事项' }
    [Windows.Controls.DockPanel]::SetDock($check,'Right'); $null = $row.Children.Add($check)
    $check.Add_Click({ $item.done = [bool]$this.IsChecked; Save-Data; Render-Rows }.GetNewClosure())
    $date = [Windows.Controls.TextBlock]::new(); $date.FontSize = 11; $date.Foreground = '#D4E2EB'; $date.VerticalAlignment = 'Center'
    $date.Text = if ($item.created) { ([datetime]$item.created).ToString('yyyy-MM-dd') } else { '—' }
    $date.ToolTip = if ($item.created) { ([datetime]$item.created).ToString('yyyy-MM-dd HH:mm') } else { '旧记录未保存创建日期' }
    [Windows.Controls.DockPanel]::SetDock($date,'Right'); $null = $row.Children.Add($date)
    $button = [Windows.Controls.Button]::new(); $button.HorizontalContentAlignment = 'Left'; $button.Padding = '4,8'; $button.Foreground = '#FFFFFF'; $button.ToolTip = $item.description
    $text = [Windows.Controls.TextBlock]::new(); $text.Text = $item.title; $text.TextTrimming = 'CharacterEllipsis'; $text.FontSize = 14
    if ($item.done) { $text.Opacity = .7 }
    $button.Content = $text; $button.Add_Click({ if (-not $global:dragging) { Edit-Item $item }; $global:dragging = $false }.GetNewClosure()); $null = $row.Children.Add($button)
    $button.Tag = $item.id
    $button.Add_PreviewMouseLeftButtonDown({ $global:dragOrigin = $_.GetPosition($this); $global:dragging = $false })
    $button.Add_PreviewMouseMove({
        if ($_.LeftButton -eq 'Pressed' -and $global:dragOrigin -and -not $global:dragging) {
            $pos = $_.GetPosition($this)
            if ([Math]::Abs($pos.X-$global:dragOrigin.X) + [Math]::Abs($pos.Y-$global:dragOrigin.Y) -gt 8) {
                $global:dragging = $true
                $data = [Windows.DataObject]::new('DiaryItem',[string]$this.Tag)
                $null = [Windows.DragDrop]::DoDragDrop($this,$data,[Windows.DragDropEffects]::Move)
                $global:dragOrigin = $null
            }
        }
    })
    return $row
}
function Move-ItemToGroup($id, $target) {
    $record = $global:items | Where-Object id -eq $id | Select-Object -First 1
    if ($record -and $global:groups -contains $target) { $record.group = $target; $global:groupClosed[$target] = $false; Save-Data; Render-Rows }
}
function Render-Rows {
    $global:rows.Children.Clear()
    $global:groups = @(@($global:groups) + @($global:items | ForEach-Object { $_.group }) | Where-Object { $_ } | Select-Object -Unique)
    foreach ($name in $global:groups) {
        $section = [Windows.Controls.StackPanel]::new()
        $choose = [Windows.Controls.Button]::new(); $choose.Content = $(if ($global:groupClosed[$name]) { '›  ' } else { '⌄  ' }) + $name; $choose.FontSize = 15; $choose.HorizontalContentAlignment = 'Left'
        $choose.Foreground = if ($global:selected -eq $name) { '#DBFFF2' } else { '#D0E5EA' }
        if ($global:selected -eq $name) { $choose.Background = '#254C7C78' }
        $choose.ToolTip = '点击选择此组，新事项将添加到此组'
        $choose.Tag = $name
        $choose.Add_Click({ $global:selected = [string]$this.Tag; $global:groupClosed[$global:selected] = -not $global:groupClosed[$global:selected]; Render-Rows; $null = $global:window.FindName('QuickTitle').Focus() })
        $members = @($global:items | Where-Object group -eq $name | Sort-Object created)
        $archived = @($members | Where-Object done)
        $heading = [Windows.Controls.DockPanel]::new()
        $archiveButton = [Windows.Controls.Button]::new(); $archiveButton.Content = "archived · $($archived.Count)"; $archiveButton.FontSize = 11
        $archiveButton.Foreground = if ($global:archiveOpen[$name]) { '#DBFFF2' } else { '#B6C6D2' }
        $archiveButton.ToolTip = '显示 / 隐藏本组归档事项'
        if ($global:archiveOpen[$name]) { $archiveButton.Background = '#254C7C78' }
        $archiveButton.Tag = $name
        $archiveButton.Add_Click({ $key = [string]$this.Tag; $global:archiveOpen[$key] = -not $global:archiveOpen[$key]; Render-Rows })
        [Windows.Controls.DockPanel]::SetDock($archiveButton,'Right')
        $null = $heading.Children.Add($archiveButton)
        $count = [Windows.Controls.TextBlock]::new(); $count.Text = "active · $(@($members | Where-Object { -not $_.done }).Count)"; $count.FontSize = 11; $count.Foreground = '#D7E6ED'; $count.VerticalAlignment = 'Center'; $count.Margin = '4,0,4,0'
        [Windows.Controls.DockPanel]::SetDock($count,'Right'); $null = $heading.Children.Add($count)
        $null = $heading.Children.Add($choose)
        $heading.AllowDrop = $true; $heading.Background = 'Transparent'; $heading.Tag = $name
        $heading.Add_DragOver({ if ($_.Data.GetDataPresent('DiaryItem')) { $_.Effects = 'Move'; $_.Handled = $true } })
        $heading.Add_Drop({
            if ($_.Data.GetDataPresent('DiaryItem')) {
                Move-ItemToGroup ([string]$_.Data.GetData('DiaryItem')) ([string]$this.Tag)
                $_.Handled = $true
            }
        })
        $null = $section.Children.Add($heading)
        foreach ($item in ($members | Where-Object { -not $_.done -and -not $global:groupClosed[$name] })) { $null = $section.Children.Add((Make-Row $item)) }
        if ($global:archiveOpen[$name] -and -not $global:groupClosed[$name]) {
            foreach ($item in $archived) { $null = $section.Children.Add((Make-Row $item)) }
        }
        $section.Margin = '0,0,0,10'
        $null = $global:rows.Children.Add($section)
    }
}
function Add-Group {
    $box = $global:window.FindName('QuickGroup'); $name = $box.Text.Trim()
    if (-not $name) { return }
    if ($global:groups -notcontains $name) { $global:groups += $name }
    $global:selected = $name; Save-Data; $box.Clear(); Render-Rows
    $null = $global:window.FindName('QuickTitle').Focus()
}
function Add-QuickItem {
    $inputBox = $global:window.FindName('QuickTitle')
    $title = $inputBox.Text.Trim()
    if (-not $title) { return }
    if (-not $global:selected) { $null = $global:window.FindName('QuickGroup').Focus(); return }
    $group = $global:selected
    $global:items += [pscustomobject]@{ id=[guid]::NewGuid().ToString(); group=$group; title=$title; description=''; done=$false; created=(Get-Date -Format o) }
    Save-Data
    $inputBox.Clear()
    Render-Rows
    $null = $inputBox.Focus()
}
$window.FindName('NewGroup').Add_Click({ Add-Group })
$window.FindName('QuickGroup').Add_KeyDown({ if ($_.Key -eq 'Return') { Add-Group; $_.Handled = $true } })
foreach ($name in @('QuickGroup','QuickTitle')) {
    $box = $window.FindName($name); $hint = $window.FindName($name + 'Hint')
    $box.Add_TextChanged({ $hint.Visibility = if ($this.Text.Length) { 'Collapsed' } else { 'Visible' } }.GetNewClosure())
}
$window.FindName('New').Add_Click({ Add-QuickItem })
$window.FindName('QuickTitle').Add_KeyDown({ if ($_.Key -eq 'Return') { Add-QuickItem; $_.Handled = $true } })
if ($SmokeTest) {
    $global:groups = @()
    $global:items = @(
        [pscustomobject]@{id='test1';group='研究 · Research';title='阅读今天的论文';description='记录机制、实验与下一步';done=$false},
        [pscustomobject]@{id='test2';group='研究 · Research';title='整理实验记录';description='';done=$true},
        [pscustomobject]@{id='test3';group='生活 · Life';title='留一点时间给自己';description='';done=$false}
    )
}
Render-Rows
if ($SmokeTest) {
    $window.Show(); $window.UpdateLayout()
    if ($window.ActualWidth -ne 380) { throw 'Unexpected width' }
        if ($global:rows.Children.Count -ne 2) { throw 'Group rendering failed' }
    $bitmap = [Windows.Media.Imaging.RenderTargetBitmap]::new(380,[int]$window.ActualHeight,96,96,[Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($window)
    $encoder = [Windows.Media.Imaging.PngBitmapEncoder]::new()
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $stream = [IO.File]::Create((Join-Path $PSScriptRoot 'preview.png'))
    $encoder.Save($stream); $stream.Dispose()
    $window.FindName('QuickGroup').Text = '检查组'
    Add-Group
    $window.FindName('QuickTitle').Text = '检查事项'
    Add-QuickItem
    if ($global:items[-1].group -ne '检查组' -or -not $global:items[-1].created) { throw 'Quick creation failed' }
    $global:items[-1].done = $true
    Render-Rows
    $last = $global:rows.Children[$global:rows.Children.Count - 1]
    if ($last.Children[0].Children[0].Content -ne 'archived · 1') { throw 'Archive placement failed' }
    $global:items[-1].done = $false
    Render-Rows
    if ($global:rows.Children[$global:rows.Children.Count - 1].Children.Count -ne 2) { throw 'Restore failed' }
    $click = [Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent)
    $global:rows.Children[0].Children[0].Children[2].RaiseEvent($click)
    if ($global:selected -ne '研究 · Research' -or -not $window.IsVisible) { throw 'Group click failed' }
    $global:groupClosed['研究 · Research'] = $false
    Render-Rows
    $global:rows.Children[0].Children[0].Children[0].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    if (-not $global:archiveOpen['研究 · Research'] -or $global:rows.Children[0].Children.Count -ne 3) { throw 'Show archived click failed' }
    $global:rows.Children[0].Children[0].Children[0].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    if ($global:rows.Children[0].Children.Count -ne 2) { throw 'Hide archived click failed' }
    Move-ItemToGroup 'test1' '检查组'
    if (($global:items | Where-Object id -eq 'test1').group -ne '检查组') { throw 'Move failed' }
    $window.FindName('Fold').RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    if ($window.FindName('ListArea').Visibility -ne 'Collapsed') { throw 'Fold failed' }
    $window.Close(); 'Group click, archive toggle, creation and restore checks OK'; exit
}
$null = $window.ShowDialog()
