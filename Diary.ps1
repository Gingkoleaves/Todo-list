param([switch]$SmokeTest)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$global:file = Join-Path $PSScriptRoot 'entries.json'
$global:groups = @()
$global:selected = '日常'
$global:archiveOpen = @{}
$global:groupClosed = @{}
$global:folded = $false
$global:locked = $false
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
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="留白 · 桌面日记" Width="380" Height="480" MinWidth="330" MinHeight="280" WindowStyle="None" AllowsTransparency="True" Background="Transparent" ResizeMode="CanResize" FontFamily="Microsoft YaHei UI" Foreground="#F1F5F9" Topmost="True" Left="100" Top="100">
<Window.Resources>
<Style TargetType="CheckBox"><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox"><Border Width="14" Height="14" CornerRadius="4" BorderThickness="1" BorderBrush="#809EC9C3" Background="#01FFFFFF"><TextBlock x:Name="Tick" Text="✓" FontSize="11" Foreground="#B5E8D8" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/></Border><ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="Tick" Property="Visibility" Value="Visible"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="Expander"><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Expander"><StackPanel><ToggleButton IsChecked="{Binding IsExpanded, RelativeSource={RelativeSource TemplatedParent}}" Background="Transparent" BorderThickness="0" Foreground="{TemplateBinding Foreground}" HorizontalContentAlignment="Left"><ToggleButton.Template><ControlTemplate TargetType="ToggleButton"><StackPanel Orientation="Horizontal"><TextBlock x:Name="Arrow" Text="›" Margin="0,0,8,0" Foreground="#83B6AE"/><ContentPresenter/></StackPanel><ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="Arrow" Property="Text" Value="⌄"/></Trigger></ControlTemplate.Triggers></ControlTemplate></ToggleButton.Template><ContentPresenter Content="{TemplateBinding Header}"/></ToggleButton><ContentPresenter x:Name="Items" Content="{TemplateBinding Content}" Margin="0,5,0,0"/></StackPanel><ControlTemplate.Triggers><Trigger Property="IsExpanded" Value="False"><Setter TargetName="Items" Property="Visibility" Value="Collapsed"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="Button"><Setter Property="Foreground" Value="#C5D4DB"/><Setter Property="Background" Value="Transparent"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Padding" Value="8,6"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="surface" CornerRadius="6" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/></Border></ControlTemplate></Setter.Value></Setter></Style>
</Window.Resources>
<Border Margin="3" CornerRadius="20" BorderThickness="0" Padding="12,8,12,12"><Border.Background><SolidColorBrush Color="#01182028"/></Border.Background>

<Grid><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<Border x:Name="Header" Background="#803D5362" CornerRadius="8" Padding="10,8" Margin="0,0,0,12" ToolTip="点击展开或收起，按住拖动"><DockPanel><Button x:Name="Close" DockPanel.Dock="Right" Content="×" ToolTip="关闭"/><Button x:Name="Lock" DockPanel.Dock="Right" Content="锁定" FontSize="11" Padding="6,4"/><TextBlock x:Name="Date" FontSize="19" FontWeight="Bold" Foreground="White" VerticalAlignment="Center"/></DockPanel></Border>
<Grid x:Name="GroupInput" Grid.Row="2" Margin="0,8,0,8"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="30"/></Grid.ColumnDefinitions><Border Background="#26374856" CornerRadius="6" Padding="8,7"><Grid><TextBox x:Name="QuickGroup" Background="Transparent" BorderThickness="0" Foreground="#FFFFFF" CaretBrush="#FFFFFF" FontSize="14"/><TextBlock x:Name="QuickGroupHint" Text="新建组" Foreground="#B8C8D2" FontSize="14" IsHitTestVisible="False"/></Grid></Border><Button x:Name="NewGroup" Grid.Column="1" Content="✓" Foreground="#DAFFF2"/></Grid><ScrollViewer x:Name="ListArea" Grid.Row="1" VerticalScrollBarVisibility="Hidden" HorizontalScrollBarVisibility="Disabled"><StackPanel x:Name="Rows"/></ScrollViewer><Grid x:Name="ItemInput" Grid.Row="3" Margin="0,8,0,8"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="30"/></Grid.ColumnDefinitions><Border Background="#26374856" CornerRadius="6" Padding="8,7"><Grid><TextBox x:Name="QuickTitle" Background="Transparent" BorderThickness="0" Foreground="#FFFFFF" CaretBrush="#FFFFFF" FontSize="14"/><TextBlock x:Name="QuickTitleHint" Text="新建事项" Foreground="#B8C8D2" FontSize="14" IsHitTestVisible="False"/></Grid></Border><Button x:Name="New" Grid.Column="1" Content="✓" Foreground="#DAFFF2"/></Grid><Thumb x:Name="HeightGrip" Grid.Row="4" Height="18" Cursor="SizeNS" ToolTip="上下拖动调整高度"><Thumb.Template><ControlTemplate TargetType="Thumb"><Grid Background="Transparent"><Border Width="42" Height="3" CornerRadius="1.5" Background="White" Opacity="0.85" VerticalAlignment="Center" HorizontalAlignment="Center"/></Grid></ControlTemplate></Thumb.Template></Thumb></Grid></Border></Window>
"@
$global:window = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($xaml))
$window.Add_ToolTipOpening({ $_.Handled = $true })
$global:rows = $window.FindName('Rows')
$window.FindName('HeightGrip').Add_DragDelta({ if ($global:locked) { return }; $window.Height = [Math]::Max($window.MinHeight, $window.Height + $_.VerticalChange) })
$global:dragScrollY = -1
$global:dragActive = $false
$global:dropSection = $null
$global:scroller = $window.FindName('ListArea')
$scroller.AllowDrop = $true
$scroller.Add_PreviewDragOver({ if ($_.Data.GetDataPresent('DiaryItem')) { $global:dragScrollY = $_.GetPosition($global:scroller).Y } })
$scroller.Add_DragLeave({ $point = $_.GetPosition($global:scroller); if ($point.Y -lt 0 -or $point.Y -gt $global:scroller.ActualHeight -or $point.X -lt 0 -or $point.X -gt $global:scroller.ActualWidth) { $global:dragScrollY = -1 } })
function Scroll-DragEdge {
    if (-not $global:dragActive -or $global:dragScrollY -lt 0) { return }
    $height = $global:scroller.ActualHeight
    $delta = 0
    if ($global:dragScrollY -lt 42) { $delta = -12 }
    elseif ($global:dragScrollY -gt $height - 42) { $delta = 12 }
    if ($delta) { $global:scroller.ScrollToVerticalOffset($global:scroller.VerticalOffset + $delta) }
}
$scrollTimer = [Windows.Threading.DispatcherTimer]::new(); $scrollTimer.Interval = [TimeSpan]::FromMilliseconds(30)
$scrollTimer.Add_Tick({ Scroll-DragEdge }); $scrollTimer.Start()
function Toggle-List {
    $global:folded = -not $global:folded
    if ($global:folded) { $global:expandedHeight = $window.Height; $window.MinHeight = 60; $window.Height = 70 } else { $window.MinHeight = 280; $window.Height = $global:expandedHeight }
    foreach ($id in @('GroupInput','ItemInput','ListArea','HeightGrip')) { $window.FindName($id).Visibility = if ($global:folded) { 'Collapsed' } else { 'Visible' } }
}
$window.FindName('Date').Text = Get-Date -Format 'yyyy-MM-dd  HH:mm'
$timer = [Windows.Threading.DispatcherTimer]::new(); $timer.Interval = [TimeSpan]::FromSeconds(1)
$timer.Add_Tick({ $window.FindName('Date').Text = Get-Date -Format 'yyyy-MM-dd  HH:mm' }); $timer.Start()
$window.FindName('Header').Add_MouseLeftButtonDown({ $global:headerStart = [Windows.Point]::new($window.Left,$window.Top); if (-not $global:locked) { $window.DragMove() }; if ([Math]::Abs($window.Left-$global:headerStart.X)+[Math]::Abs($window.Top-$global:headerStart.Y) -lt 3) { Toggle-List }; $_.Handled = $true })
function Toggle-Lock {
    $global:locked = -not $global:locked
    $window.ResizeMode = if ($global:locked) { 'NoResize' } else { 'CanResize' }
    $window.FindName('HeightGrip').IsEnabled = -not $global:locked
    $window.FindName('HeightGrip').Opacity = if ($global:locked) { .25 } else { 1 }
    $window.FindName('Lock').Content = if ($global:locked) { '已锁定' } else { '锁定' }
    $window.FindName('Lock').Background = if ($global:locked) { '#5079BCA9' } else { 'Transparent' }
}
$window.FindName('Lock').Add_Click({ Toggle-Lock })
$window.FindName('Close').Add_Click({ $global:window.Close() })
function Delete-Record($id) {
    $global:items = @($global:items | Where-Object id -ne $id); Save-Data; Render-Rows
}
function Delete-Group($name) {
    if ($name -eq '日常') { return }
    if (@($global:items | Where-Object group -eq $name).Count -gt 0) {
        if (-not $SmokeTest) { $null = [Windows.MessageBox]::Show('请先删除组内所有事项（包括 archived），再删除此组。','组内仍有事项','OK','Information') }
        return
    }
    $global:groups = @($global:groups | Where-Object { $_ -ne $name })
    if ($global:selected -eq $name) { $global:selected = '' }
    Save-Data; Render-Rows
}
function Fade-In($element) {
    $animation = [Windows.Media.Animation.DoubleAnimation]::new(0.4,1,[Windows.Duration]::new([TimeSpan]::FromMilliseconds(180)))
    $element.BeginAnimation([Windows.UIElement]::OpacityProperty,$animation)
}
function Set-Archived($item, $done) {
    $item.done = $done
    $stamp = if ($done) { Get-Date -Format o } else { $null }
    $item | Add-Member -NotePropertyName archivedAt -NotePropertyValue $stamp -Force
}
function Duration-Label($item) {
    if (-not $item.created -or -not $item.archivedAt) { return '时长未知' }
    $days = ([datetime]$item.archivedAt).Date.Subtract(([datetime]$item.created).Date).Days
    return ([Math]::Max(0,$days).ToString() + ' 天')
}
function Make-Row($item) {
    $row = [Windows.Controls.DockPanel]::new(); $row.Margin = '0,3,0,3'; $row.Background = 'Transparent'
    $row.Add_MouseEnter({ $this.Background = '#35FFFFFF' }); $row.Add_MouseLeave({ $this.Background = 'Transparent' })
    $delete = [Windows.Controls.Button]::new(); $delete.Content = '×'; $delete.ToolTip = '删除事项'; $delete.Tag = $item.id; $delete.Padding = '6,3'; [Windows.Controls.DockPanel]::SetDock($delete,'Right'); $null = $row.Children.Add($delete)
    $delete.Add_Click({ Delete-Record ([string]$this.Tag) })
    $check = [Windows.Controls.CheckBox]::new(); $check.IsChecked = $item.done; $check.VerticalAlignment = 'Center'; $check.Margin = '9,0,3,0'
    $check.ToolTip = if ($item.done) { '恢复事项' } else { '归档事项' }
    [Windows.Controls.DockPanel]::SetDock($check,'Right'); $null = $row.Children.Add($check)
    $check.Add_Click({ Set-Archived $item ([bool]$this.IsChecked); Save-Data; Render-Rows }.GetNewClosure())
    $date = [Windows.Controls.TextBlock]::new(); $date.FontSize = 11; $date.Foreground = '#D4E2EB'; $date.VerticalAlignment = 'Center'
    $date.Text = if ($item.created) { ([datetime]$item.created).ToString('yyyy-MM-dd') } else { '—' }
    $date.ToolTip = if ($item.created) { ([datetime]$item.created).ToString('yyyy-MM-dd HH:mm') } else { '旧记录未保存创建日期' }
    if ($item.done) { $date.Text = Duration-Label $item; $date.ToolTip = if ($item.archivedAt) { '创建：' + $item.created + "`n归档：" + $item.archivedAt } else { '旧归档未记录归档时间，无法计算持续天数' } }
    [Windows.Controls.DockPanel]::SetDock($date,'Right'); $null = $row.Children.Add($date)
    $button = [Windows.Controls.Button]::new(); $button.HorizontalContentAlignment = 'Left'; $button.Padding = '4,8'; $button.Foreground = '#FFFFFF'; $button.ToolTip = $item.description
    $text = [Windows.Controls.TextBlock]::new(); $text.Text = $item.title; $text.TextTrimming = 'CharacterEllipsis'; $text.FontSize = 14
    if ($item.done) { $text.Opacity = .7 }
    $editor = [Windows.Controls.TextBox]::new(); $editor.Text = $item.description; $editor.Visibility = 'Collapsed'; $editor.AcceptsReturn = $true; $editor.TextWrapping = 'Wrap'; $editor.MinHeight = 55; $editor.Margin = '12,0,22,8'; $editor.Padding = '8'; $editor.Background = '#80404B58'; $editor.Foreground = 'White'; $editor.BorderThickness = '0'; $editor.FontSize = 13; $editor.ToolTip = '描述，编辑自动保存'; $editor.Tag = $item.id
    $editor.Add_TextChanged({ $record = $global:items | Where-Object id -eq ([string]$this.Tag) | Select-Object -First 1; if ($record) { $record.description = $this.Text; Save-Data } })
    $button.Content = $text; $button.Add_Click({ if (-not $global:dragging) { $editor.Visibility = if ($editor.Visibility -eq 'Visible') { 'Collapsed' } else { 'Visible' }; if ($editor.Visibility -eq 'Visible') { $null = $editor.Focus() } }; $global:dragging = $false }.GetNewClosure()); $null = $row.Children.Add($button)
    $button.Tag = $item.id
    $button.Add_PreviewMouseLeftButtonDown({ $global:dragOrigin = $_.GetPosition($this); $global:dragging = $false })
    $button.Add_PreviewMouseMove({
        if ($_.LeftButton -eq 'Pressed' -and $global:dragOrigin -and -not $global:dragging) {
            $pos = $_.GetPosition($this)
            if ([Math]::Abs($pos.X-$global:dragOrigin.X) + [Math]::Abs($pos.Y-$global:dragOrigin.Y) -gt 8) {
                $global:dragging = $true
                $data = [Windows.DataObject]::new('DiaryItem',[string]$this.Tag)
                $global:dragActive = $true
                try { $null = [Windows.DragDrop]::DoDragDrop($this,$data,[Windows.DragDropEffects]::Move) }
                finally { $global:dragActive = $false; $global:dragScrollY = -1; if ($global:dropSection) { $global:dropSection.Background = 'Transparent'; $global:dropSection = $null } }
                $global:dragOrigin = $null
            }
        }
    })
    $wrap = [Windows.Controls.StackPanel]::new(); $null = $wrap.Children.Add($row); $null = $wrap.Children.Add($editor); return $wrap
}
function Move-ItemToGroup($id, $target) {
    $record = $global:items | Where-Object id -eq $id | Select-Object -First 1
    if ($record -and $global:groups -contains $target) { $record.group = $target; $global:selected = $target; $global:groupClosed[$target] = $false; Save-Data; Render-Rows }
}
function Render-Rows {
    $global:rows.Children.Clear()
    $global:groups = @(@($global:groups) + @($global:items | ForEach-Object { $_.group }) | Where-Object { $_ } | Select-Object -Unique)
    $palette = @('#FFBA90','#D6B1FF','#A8C7FA','#FFAED4','#8BE4CF','#FFE08C'); $index = 0
    foreach ($name in $global:groups) {
        $section = [Windows.Controls.StackPanel]::new()
        $choose = [Windows.Controls.Button]::new(); $caption = [Windows.Controls.StackPanel]::new(); $caption.Orientation = 'Horizontal'
        $circle = [Windows.Shapes.Ellipse]::new(); $circle.Width = 10; $circle.Height = 10; $circle.Stroke = 'White'; $circle.StrokeThickness = 1.3; $circle.VerticalAlignment = 'Center'; $circle.Margin = '0,0,8,0'
        $circle.Fill = if ($global:groupClosed[$name]) { 'Transparent' } else { 'White' }
        $label = [Windows.Controls.TextBlock]::new(); $label.Text = $name; $label.VerticalAlignment = 'Center'; $label.TextTrimming = 'CharacterEllipsis'
        $null = $caption.Children.Add($circle); $null = $caption.Children.Add($label); $choose.Content = $caption; $choose.FontSize = 15; $choose.HorizontalContentAlignment = 'Left'
        $choose.Foreground = 'White'
        $color = $palette[$index % $palette.Count]; $index++

        $choose.ToolTip = '点击选择此组，新事项将添加到此组'
        $choose.Tag = $name
        $choose.Add_Click({ $key = [string]$this.Tag; $global:groupClosed[$key] = -not [bool]$global:groupClosed[$key]; $global:selected = $key; Render-Rows; $null = $global:window.FindName('QuickTitle').Focus() })
        $members = @($global:items | Where-Object group -eq $name | Sort-Object created)
        $archived = @($members | Where-Object done)
        $heading = [Windows.Controls.DockPanel]::new(); $heading.Height = 36
        $alpha = if ($global:selected -eq $name) { '50' } else { '12' }
        $baseColor = '#' + $alpha + $color.Substring(1)
        $heading.Background = $baseColor; $heading.Tag = $baseColor
        $heading.Add_MouseEnter({ $base = [string]$this.Tag; $alpha = [Convert]::ToInt32($base.Substring(1,2),16); $hover = [Math]::Min(255,$alpha+30); $this.Background = '#' + $hover.ToString('X2') + $base.Substring(3) })
        $heading.Add_MouseLeave({ $this.Background = [string]$this.Tag })
        $heading.Add_SizeChanged({ $this.Clip = [Windows.Media.RectangleGeometry]::new([Windows.Rect]::new(0,0,$this.ActualWidth,$this.ActualHeight),7,7) })

        $remove = [Windows.Controls.Button]::new(); $remove.Content = '×'; $remove.ToolTip = '删除组'; $remove.Padding = '6,3'; $remove.Tag = $name; [Windows.Controls.DockPanel]::SetDock($remove,'Right'); $null = $heading.Children.Add($remove); $remove.Add_Click({ Delete-Group ([string]$this.Tag) })
        $archiveButton = [Windows.Controls.Button]::new(); $archiveButton.Content = "archived · $($archived.Count)"; $archiveButton.FontSize = 11
        $archiveButton.Foreground = '#EDF3F7'
        $archiveButton.ToolTip = '显示 / 隐藏本组归档事项'
        $archiveButton.FontWeight = 'Normal'; $archiveButton.Width = 84
        $archiveButton.Tag = $name
        $archiveButton.Add_Click({ $key = [string]$this.Tag; $global:archiveOpen[$key] = -not $global:archiveOpen[$key]; Render-Rows })
        [Windows.Controls.DockPanel]::SetDock($archiveButton,'Right')
        $null = $heading.Children.Add($archiveButton)
        $count = [Windows.Controls.TextBlock]::new(); $count.Text = "active · $(@($members | Where-Object { -not $_.done }).Count)"; $count.FontSize = 11; $count.Foreground = '#EDF3F7'; $count.VerticalAlignment = 'Center'; $count.Margin = '4,0,4,0'
        [Windows.Controls.DockPanel]::SetDock($count,'Right'); $null = $heading.Children.Add($count)
        foreach ($control in @($remove,$archiveButton)) { $control.FontSize = 11; $control.Foreground = '#EDF3F7'; $control.Height = 36; $control.VerticalAlignment = 'Center'; $control.Padding = '5,0' }
        $remove.Width = 24; if ($members.Count -gt 0 -or $name -eq '日常') { $remove.Visibility = 'Hidden' }
        $count.Width = 60; $count.FontWeight = 'Normal'
        $choose.Foreground = $color; $circle.Stroke = $color; if (-not $global:groupClosed[$name]) { $circle.Fill = $color }; $count.Foreground = $color; $archiveButton.Foreground = $color; $remove.Foreground = $color
        $choose.Height = 36; $choose.Padding = '8,0'
        $null = $heading.Children.Add($choose)
        $section.AllowDrop = $true; $section.Background = 'Transparent'; $section.Tag = $name
        $section.Add_DragOver({
            if ($_.Data.GetDataPresent('DiaryItem')) {
                if ($global:dropSection -ne $this) {
                    if ($global:dropSection) { $global:dropSection.Background = 'Transparent' }
                    $global:dropSection = $this; $this.Background = '#284C91B8'
                }
                $_.Effects = 'Move'; $_.Handled = $true
            }
        })
        $section.Add_Drop({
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
    $global:selected = [string]$name; $global:groupClosed[$name] = $false; Save-Data; $box.Clear(); Render-Rows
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
    $global:items[-1].done = $false; Render-Rows
    $global:rows.Children[0].Children[0].Children[3].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    if ($global:selected -ne '研究 · Research') { throw 'Selection failed' }
    if (-not $global:groupClosed['研究 · Research']) { throw 'First click must collapse even when not selected' }
    $global:rows.Children[0].Children[0].Children[3].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    if ($global:groupClosed['研究 · Research']) { throw 'Second click must expand' }
    $beforeCount = $global:items.Count
    Delete-Group '研究 · Research'
    if ($global:groups -notcontains '研究 · Research' -or $global:items.Count -ne $beforeCount) { throw 'Nonempty group deletion must be blocked' }
    $global:groups += '空组检查'
    Delete-Group '空组检查'
    if ($global:groups -contains '空组检查') { throw 'Empty group deletion failed' }
    if ($window.FindName('ListArea').VerticalScrollBarVisibility -ne 'Hidden') { throw 'Scrollbar must be hidden' }
    $section = $global:rows.Children[0]
    if (-not $section.AllowDrop) { throw 'Full group drop target missing' }
    $section.Children[1].Children[0].Children[3].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    $editor = $section.Children[1].Children[1]
    if ($editor.Visibility -ne 'Visible') { throw 'Inline editor failed' }
    $editor.Text = '更新描述'
    if ($global:items[0].description -ne '更新描述') { throw 'Inline save failed' }
    Move-ItemToGroup 'test1' '检查组'
    if ($global:selected -ne '检查组') { throw 'Move selection failed' }
    Delete-Record 'test1'
    if (@($global:items | Where-Object id -eq 'test1').Count) { throw 'Delete failed' }
    Toggle-List
    if ($window.FindName('ListArea').Visibility -ne 'Collapsed') { throw 'Fold failed' }
    if ($global:rows.Children[0].Children[0].Background.Color.A -ne 18) { throw 'Unselected group must be subdued' }
    $global:selected = '研究 · Research'; Render-Rows
    $alphaBefore = $global:rows.Children[0].Children[0].Background.Color.A
    $global:groupClosed['研究 · Research'] = $true; Render-Rows
    if ($alphaBefore -ne 80 -or $global:rows.Children[0].Children[0].Background.Color.A -ne 80) { throw 'Selection color must not depend on expansion' }
    Toggle-List
    $global:groupClosed['研究 · Research'] = $false
    1..35 | ForEach-Object { $global:items += [pscustomobject]@{id="scroll$_";group='研究 · Research';title="测试 $_";done=$false;description='';created='2026-12-03'} }
    Render-Rows; $window.UpdateLayout()
    $global:scroller.ScrollToTop(); $window.UpdateLayout()
    $global:dragActive = $true; $global:dragScrollY = $global:scroller.ActualHeight - 2
    Scroll-DragEdge; $window.UpdateLayout()
    if ($global:scroller.VerticalOffset -le 0) { throw 'Downward drag scrolling failed' }
    $global:dragScrollY = 2; Scroll-DragEdge; $window.UpdateLayout()
    if ($global:scroller.VerticalOffset -ne 0) { throw 'Upward drag scrolling failed' }
    $global:dragActive = $false
    $sample = [pscustomobject]@{done=$false;created='2026-12-01T10:00:00';archivedAt=$null}
    Set-Archived $sample $true
    if (-not $sample.archivedAt) { throw 'Archive timestamp missing' }
    $sample.archivedAt = '2026-12-03T15:00:00'
    if ((Duration-Label $sample) -ne '2 天') { throw 'Duration calculation failed' }
    Set-Archived $sample $false
    if ($sample.archivedAt) { throw 'Restore must clear archive time' }
    $global:groups += '日常'; Render-Rows
    $daily = $global:rows.Children | Where-Object Tag -eq '日常'
    if ($daily.Children[0].Children[0].Visibility -ne 'Hidden') { throw 'Daily delete must be hidden' }
    Delete-Group '日常'
    if ($global:groups -notcontains '日常') { throw 'Daily group must be protected' }
    $head = $global:rows.Children[0].Children[0]
    if ($head.Children[0].Visibility -ne 'Hidden' -or $head.Children[1].Width -ne 84 -or $head.Children[2].Width -ne 60) { throw 'Header layout failed' }
    $oldHeight = $window.Height
    $window.FindName('HeightGrip').RaiseEvent([Windows.Controls.Primitives.DragDeltaEventArgs]::new(0,20))
    if ($window.Height -ne $oldHeight + 20) { throw 'Height grip failed' }
    Toggle-Lock
    if (-not $global:locked -or $window.ResizeMode -ne 'NoResize' -or $window.FindName('HeightGrip').IsEnabled) { throw 'Lock failed' }
    $h = $window.Height
    $window.FindName('HeightGrip').RaiseEvent([Windows.Controls.Primitives.DragDeltaEventArgs]::new(0,20))
    if ($window.Height -ne $h) { throw 'Locked resize must be ignored' }
    Toggle-Lock
    if ($window.ResizeMode -ne 'CanResize') { throw 'Unlock failed' }
    $head = $global:rows.Children[0].Children[0]
    $baseAlpha = $head.Background.Color.A
    $hoverEvent = [Windows.Input.MouseEventArgs]::new([Windows.Input.Mouse]::PrimaryDevice,0); $hoverEvent.RoutedEvent = [Windows.UIElement]::MouseEnterEvent; $head.RaiseEvent($hoverEvent)
    if ($head.Background.Color.A -le $baseAlpha) { throw 'Hover failed' }
    $hoverEvent.RoutedEvent = [Windows.UIElement]::MouseLeaveEvent; $head.RaiseEvent($hoverEvent)
    if ($head.Background.Color.A -ne $baseAlpha) { throw 'Hover restore failed' }
    $window.Close(); 'Group click, archive toggle, creation and restore checks OK'; exit
}
$null = $window.ShowDialog()
