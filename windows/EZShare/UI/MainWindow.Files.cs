using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Input;
using EZShare.Core;
using EZShare.Server;

namespace EZShare.UI
{
    public partial class MainWindow
    {
        private UIElement BuildFilesPage()
        {
            var root = new StackPanel();

            // 顶部操作栏
            var toolbar = new DockPanel { Margin = new Thickness(0, 0, 0, 12), LastChildFill = false };
            var title = new TextBlock {
                Text = _model.BrowseDisplayName, FontSize = 16, FontWeight = FontWeights.SemiBold,
                Foreground = Theme.InkBrush, VerticalAlignment = VerticalAlignment.Center
            };
            DockPanel.SetDock(title, Dock.Left);
            toolbar.Children.Add(title);

            var actions = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };

            var upButton = MakeIconTextButton("↑", "返回上级");
            upButton.Click += (s, e) => { if (!string.IsNullOrEmpty(_model.BrowsePath)) { _model.GoUp(); } };
            actions.Children.Add(upButton);

            var refreshButton = MakeIconTextButton("↻", "刷新");
            refreshButton.Click += (s, e) => { Theme.Spin((Button)s); _model.RefreshContent(); };
            actions.Children.Add(refreshButton);

            var sortButton = MakeIconTextButton("⇅", "排序方式");
            sortButton.Click += (s, e) => ShowSortMenu((Button)s);
            actions.Children.Add(sortButton);

            var addButton = MakeIconTextButton("＋", "添加文件");
            addButton.Click += AddFiles_Click;
            actions.Children.Add(addButton);

            var mkdirButton = MakeIconTextButton("▣", "新建文件夹");
            mkdirButton.Click += Mkdir_Click;
            actions.Children.Add(mkdirButton);

            var qrButton = MakeIconTextButton("▦", "二维码");
            qrButton.Click += (s, e) => ShowQr();
            actions.Children.Add(qrButton);

            DockPanel.SetDock(actions, Dock.Right);
            toolbar.Children.Add(actions);

            // 筛选：文件多的时候不必翻页找
            var searchBox = new TextBox {
                Width = 190, Height = 30, FontSize = 12, Text = _fileQuery,
                Padding = new Thickness(8, 5, 8, 5), BorderBrush = Theme.LineBrush, BorderThickness = new Thickness(1),
                VerticalContentAlignment = VerticalAlignment.Center, Margin = new Thickness(14, 0, 0, 0),
                ToolTip = "按名称筛选当前目录"
            };
            searchBox.TextChanged += (s, e) => { _fileQuery = searchBox.Text.Trim(); ApplyFileFilter(); };
            DockPanel.SetDock(searchBox, Dock.Left);
            toolbar.Children.Add(searchBox);

            root.Children.Add(toolbar);

            // 访问地址：在文件页直接给出，可复制可打开，不必先去找二维码
            if (!_model.IsJoined && _model.IsRunning && _model.Urls.Count > 0)
            {
                var bar = new Border {
                    Background = new SolidColorBrush(Color.FromRgb(0xF2, 0xF2, 0xF2)),
                    CornerRadius = new CornerRadius(10), Padding = new Thickness(12, 8, 12, 8),
                    Margin = new Thickness(0, 0, 0, 12)
                };
                var line = new DockPanel { LastChildFill = true };
                var openBtn = new Button { Content = "打开", Style = (Style)FindResource("GhostButton"), Margin = new Thickness(8, 0, 0, 0) };
                openBtn.Click += (s, e) => { try { System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(_model.PrimaryUrl) { UseShellExecute = true }); } catch { } };
                var copyBtn = new Button { Content = "复制链接", Style = (Style)FindResource("GhostButton"), Margin = new Thickness(8, 0, 0, 0) };
                copyBtn.Click += (s, e) => { _model.Copy(_model.PrimaryUrl); ShowToast("链接已复制"); };
                DockPanel.SetDock(openBtn, Dock.Right);
                DockPanel.SetDock(copyBtn, Dock.Right);
                line.Children.Add(openBtn);
                line.Children.Add(copyBtn);
                line.Children.Add(new TextBlock {
                    Text = _model.PrimaryUrl, FontSize = 12.5, FontFamily = new FontFamily("Consolas"),
                    Foreground = Theme.InkBrush, VerticalAlignment = VerticalAlignment.Center,
                    TextTrimming = TextTrimming.CharacterEllipsis, ToolTip = _model.PrimaryUrl
                });
                bar.Child = line;
                root.Children.Add(bar);
            }

            if (!string.IsNullOrEmpty(_model.BrowsePath))
            {
                var crumb = new TextBlock {
                    Text = "共享根 / " + _model.BrowsePath.Replace("/", " / "),
                    FontSize = 11, Foreground = Theme.MutedBrush, Margin = new Thickness(0, 0, 0, 10)
                };
                root.Children.Add(crumb);
            }

            // 文件列表卡片
            var card = Theme.Card(16);
            _fileList = new WrapPanel { Margin = new Thickness(10) };
            _tileEntry.Clear();
            _orderedEntries.Clear();

            if (_model.FileEntries.Count == 0)
            {
                var empty = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 60, 0, 60) };
                empty.Children.Add(new TextBlock {
                    Text = "▢", FontSize = 40, Foreground = Theme.LineBrush,
                    HorizontalAlignment = HorizontalAlignment.Center
                });
                empty.Children.Add(new TextBlock {
                    Text = "这个目录还是空的", FontSize = 13, Foreground = Theme.MutedBrush,
                    HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 8, 0, 0)
                });
                empty.Children.Add(new TextBlock {
                    Text = "点击「添加文件」把文件放进共享目录",
                    FontSize = 11, Foreground = Theme.MutedBrush,
                    HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 4, 0, 0)
                });
                _fileList.Children.Add(empty);
            }
            else
            {
                var ordered = SortedEntries();
                for (int i = 0; i < ordered.Count; i++)
                    _fileList.Children.Add(BuildFileTile(ordered[i], i));
            }
            card.Child = _fileList;
            root.Children.Add(card);

            _selBar = BuildSelectionBar();
            root.Children.Add(_selBar);

            ApplyFileFilter();
            UpdateSelectionBar();

            // 启动/停止服务提示
            if (!_model.IsRunning && !_model.IsJoined)
            {
                var hint = new Border {
                    Background = new SolidColorBrush(Color.FromRgb(0xF2, 0xF2, 0xF2)),
                    CornerRadius = new CornerRadius(10), Padding = new Thickness(12, 9, 12, 9),
                    Margin = new Thickness(0, 12, 0, 0)
                };
                var hintPanel = new DockPanel();
                var startBtn = new Button { Content = "启动本机服务", Style = (Style)FindResource("PrimaryButton"), Padding = new Thickness(12, 6, 12, 6) };
                startBtn.Click += (s, e) => _model.Start();
                DockPanel.SetDock(startBtn, Dock.Right);
                hintPanel.Children.Add(startBtn);
                hintPanel.Children.Add(new TextBlock {
                    Text = "本机服务未启动，启动后局域网内其他设备可以发现并加入。",
                    FontSize = 11.5, Foreground = new SolidColorBrush(ColorFromHex(0x808080)), VerticalAlignment = VerticalAlignment.Center
                });
                hint.Child = hintPanel;
                root.Children.Add(hint);
            }

            return WrapInScroll(root);
        }

        private Border BuildFileTile(ShareEntry entry, int index)
        {
            var tile = new Border {
                Width = 132, Height = 96, Margin = new Thickness(5),
                Background = new SolidColorBrush(Color.FromRgb(0xF2, 0xF2, 0xF2)),
                CornerRadius = new CornerRadius(10), Padding = new Thickness(9),
                Cursor = Cursors.Hand
            };
            var sp = new StackPanel();
            var color = entry.IsDirectory ? Theme.Teal : MimeColor(entry.Name);
            var glyph = new TextBlock {
                Text = entry.IsDirectory ? "▣" : FileGlyph(entry.Name),
                FontSize = 24, Foreground = new SolidColorBrush(color),
                HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 2, 0, 8)
            };
            sp.Children.Add(glyph);
            var name = new TextBlock {
                Text = entry.Name, FontSize = 11.5, Foreground = Theme.InkBrush,
                HorizontalAlignment = HorizontalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis,
                ToolTip = entry.Name
            };
            sp.Children.Add(name);
            var meta = new TextBlock {
                Text = entry.IsDirectory ? "文件夹" : WebUI.SizeText(entry.Size),
                FontSize = 10, Foreground = Theme.MutedBrush,
                HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 3, 0, 0)
            };
            sp.Children.Add(meta);
            tile.Child = sp;
            tile.Tag = entry.Name;
            _tileEntry[tile] = entry;
            _orderedEntries.Add(entry);
            ApplyTileStyle(tile, entry);

            // 与资源管理器一致：单击选中，Ctrl 切换，Shift 连选，双击打开
            tile.MouseLeftButtonUp += (s, e) =>
            {
                if (e.ClickCount > 1) return;
                bool ctrl = (Keyboard.Modifiers & ModifierKeys.Control) != 0;
                bool shift = (Keyboard.Modifiers & ModifierKeys.Shift) != 0;
                if (shift && _lastClickedPath != null)
                {
                    SelectRange(entry.RelativePath);
                }
                else if (ctrl)
                {
                    ToggleSelection(entry.RelativePath);
                }
                else
                {
                    _selection.Clear();
                    _selection.Add(entry.RelativePath);
                    _lastClickedPath = entry.RelativePath;
                    ApplyTileStyles();
                    UpdateSelectionBar();
                }
            };
            tile.MouseLeftButtonDown += (s, e) =>
            {
                if (e.ClickCount == 2) { ClearSelection(); _model.OpenEntry(entry); }
            };
            tile.MouseRightButtonUp += (s, e) =>
            {
                if (!_selection.Contains(entry.RelativePath))
                {
                    _selection.Clear();
                    _selection.Add(entry.RelativePath);
                    _lastClickedPath = entry.RelativePath;
                    ApplyTileStyles();
                    UpdateSelectionBar();
                }
                ShowFileMenu(tile, entry);
            };
            Theme.AttachPress(tile);
            Theme.FadeIn(tile, index);
            return tile;
        }

        /// <summary>按名称筛选当前目录的磁贴，保持不重建列表，输入时不丢焦点。</summary>
        private void ApplyFileFilter()
        {
            if (_fileList == null) return;
            string query = (_fileQuery ?? "").ToLowerInvariant();
            foreach (var child in _fileList.Children)
            {
                var tile = child as Border;
                if (tile == null) continue;
                string name = (tile.Tag as string) ?? "";
                tile.Visibility = string.IsNullOrEmpty(query) || name.ToLowerInvariant().Contains(query)
                    ? Visibility.Visible
                    : Visibility.Collapsed;
            }
        }

        private void ShowFileMenu(FrameworkElement anchor, ShareEntry entry)
        {
            var menu = new ContextMenu();
            var open = new MenuItem { Header = entry.IsDirectory ? "进入文件夹" : "在资源管理器中显示" };
            open.Click += (s, e) => _model.OpenEntry(entry);
            menu.Items.Add(open);
            if (!entry.IsDirectory && !_model.IsJoined)
            {
                var copyPath = new MenuItem { Header = "复制本地路径" };
                copyPath.Click += (s, e) => { var p = _model.LocalPath(entry); if (p != null) _model.Copy(p); };
                menu.Items.Add(copyPath);
            }
            var copyLink = new MenuItem { Header = "复制链接" };
            copyLink.Click += (s, e) =>
            {
                var link = _model.EntryLink(entry);
                if (link == null) { ShowToast("共享未启动，暂无可用链接"); return; }
                _model.Copy(link);
                ShowToast("链接已复制");
            };
            menu.Items.Add(copyLink);
            menu.Items.Add(new Separator());
            var del = new MenuItem { Header = "删除", Foreground = Theme.RedBrush };
            del.Click += async (s, e) =>
            {
                if (MessageBox.Show("确定删除「" + entry.Name + "」吗？", "删除确认", MessageBoxButton.YesNo, MessageBoxImage.Question) == MessageBoxResult.Yes)
                {
                    bool ok = await _model.DeleteEntryAsync(entry);
                    ShowToast(ok ? "已删除" : "删除失败");
                }
            };
            menu.Items.Add(del);
            menu.PlacementTarget = anchor;
            menu.IsOpen = true;
        }

        private void AddFiles_Click(object sender, RoutedEventArgs e)
        {
            if (_fileDialog == null)
                _fileDialog = new System.Windows.Forms.OpenFileDialog { Multiselect = true, Title = "选择要添加到共享的文件" };
            if (_fileDialog.ShowDialog() == System.Windows.Forms.DialogResult.OK)
            {
                Task.Run(async () =>
                {
                    bool ok = await _model.AddFilesAsync(_fileDialog.FileNames);
                    Dispatcher.Invoke(() => ShowToast(ok ? "已添加到共享" : "添加失败"));
                });
            }
        }

        private void Mkdir_Click(object sender, RoutedEventArgs e)
        {
            var dialog = new InputDialog("新建文件夹", "文件夹名称：", "新建文件夹") { Owner = this };
            if (dialog.ShowDialog() == true && !string.IsNullOrWhiteSpace(dialog.Value))
            {
                Task.Run(async () =>
                {
                    bool ok = await _model.MkdirAsync(dialog.Value);
                    Dispatcher.Invoke(() => ShowToast(ok ? "已创建文件夹" : "创建失败（可能重名）"));
                });
            }
        }

        private void ShowQr()
        {
            var url = _model.PrimaryUrl;
            if (string.IsNullOrEmpty(url)) { ShowToast("请先启动本机服务"); return; }
            new QRWindow(url, _model.ShareName) { Owner = this }.ShowDialog();
        }

        // ---------- 排序 / 多选 ----------

        /// <summary>目录恒排在文件前，同组内按当前键排序。</summary>
        private List<ShareEntry> SortedEntries()
        {
            var dirs = SortGroup(_model.FileEntries.Where(en => en.IsDirectory));
            var files = SortGroup(_model.FileEntries.Where(en => !en.IsDirectory));
            dirs.AddRange(files);
            return dirs;
        }

        private List<ShareEntry> SortGroup(IEnumerable<ShareEntry> source)
        {
            var list = source.ToList();
            Comparison<ShareEntry> cmp;
            switch (_sortKey)
            {
                case "size": cmp = (a, b) => a.Size.CompareTo(b.Size); break;
                case "date": cmp = (a, b) => a.Modified.CompareTo(b.Modified); break;
                default: cmp = (a, b) => string.Compare(a.Name, b.Name, StringComparison.CurrentCultureIgnoreCase); break;
            }
            list.Sort((a, b) => _sortAsc ? cmp(a, b) : cmp(b, a));
            return list;
        }

        private void ShowSortMenu(FrameworkElement anchor)
        {
            var menu = new ContextMenu();
            AddSortItem(menu, "name", "名称");
            AddSortItem(menu, "size", "大小");
            AddSortItem(menu, "date", "修改时间");
            menu.PlacementTarget = anchor;
            menu.IsOpen = true;
        }

        private void AddSortItem(ContextMenu menu, string key, string label)
        {
            bool active = _sortKey == key;
            var item = new MenuItem { Header = label + (active ? (_sortAsc ? "  ↑" : "  ↓") : "") };
            item.Click += (s, e) =>
            {
                if (_sortKey == key) _sortAsc = !_sortAsc;
                else { _sortKey = key; _sortAsc = true; }
                ClearSelection();
                RenderPage();
            };
            menu.Items.Add(item);
        }

        private Border BuildSelectionBar()
        {
            var bar = new Border
            {
                Background = new SolidColorBrush(Color.FromRgb(0xE6, 0xF8, 0xF3)),
                CornerRadius = new CornerRadius(10),
                Padding = new Thickness(12, 7, 12, 7),
                Margin = new Thickness(0, 10, 0, 0),
                Visibility = Visibility.Collapsed
            };
            var row = new DockPanel { LastChildFill = true };
            var buttons = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };

            var clearButton = new Button { Content = "取消", Style = (Style)FindResource("GhostButton"), Margin = new Thickness(8, 0, 0, 0) };
            clearButton.Click += (s, e) => ClearSelection();
            buttons.Children.Add(clearButton);

            _copyLinkButton = new Button { Content = "复制链接", Style = (Style)FindResource("GhostButton"), Margin = new Thickness(8, 0, 0, 0) };
            _copyLinkButton.Click += (s, e) =>
            {
                var only = _tileEntry.Values.FirstOrDefault(en => _selection.Contains(en.RelativePath));
                if (only == null) return;
                var link = _model.EntryLink(only);
                if (link == null) { ShowToast("共享未启动，暂无可用链接"); return; }
                _model.Copy(link);
                ShowToast("链接已复制");
            };
            buttons.Children.Add(_copyLinkButton);

            var selectAllButton = new Button { Content = "全选", Style = (Style)FindResource("GhostButton"), Margin = new Thickness(8, 0, 0, 0) };
            selectAllButton.Click += (s, e) => SelectAllVisible();
            buttons.Children.Add(selectAllButton);

            var deleteButton = new Button
            {
                Content = "删除", Style = (Style)FindResource("GhostButton"),
                Foreground = Theme.RedBrush, Margin = new Thickness(8, 0, 0, 0)
            };
            deleteButton.Click += DeleteSelected_Click;
            buttons.Children.Add(deleteButton);

            _selText = new TextBlock
            {
                FontSize = 12, FontWeight = FontWeights.SemiBold, Foreground = Theme.InkBrush,
                VerticalAlignment = VerticalAlignment.Center
            };

            DockPanel.SetDock(buttons, Dock.Right);
            row.Children.Add(buttons);
            row.Children.Add(_selText);
            bar.Child = row;
            return bar;
        }

        private void ApplyTileStyle(Border tile, ShareEntry entry)
        {
            bool picked = _selection.Contains(entry.RelativePath);
            tile.Background = new SolidColorBrush(picked ? Color.FromRgb(0xE6, 0xF8, 0xF3) : Color.FromRgb(0xF2, 0xF2, 0xF2));
            tile.BorderBrush = new SolidColorBrush(picked ? Theme.Teal : Colors.Transparent);
            tile.BorderThickness = new Thickness(picked ? 1.5 : 0);
        }

        private void ApplyTileStyles()
        {
            foreach (var pair in _tileEntry) ApplyTileStyle(pair.Key, pair.Value);
        }

        private void ToggleSelection(string path)
        {
            if (!_selection.Remove(path)) _selection.Add(path);
            _lastClickedPath = path;
            ApplyTileStyles();
            UpdateSelectionBar();
        }

        private void SelectRange(string path)
        {
            int from = _orderedEntries.FindIndex(en => en.RelativePath == _lastClickedPath);
            int to = _orderedEntries.FindIndex(en => en.RelativePath == path);
            if (from < 0 || to < 0) { ToggleSelection(path); return; }
            int lo = Math.Min(from, to);
            int hi = Math.Max(from, to);
            _selection.Clear();
            for (int i = lo; i <= hi; i++) _selection.Add(_orderedEntries[i].RelativePath);
            ApplyTileStyles();
            UpdateSelectionBar();
        }

        private void SelectAllVisible()
        {
            _selection.Clear();
            foreach (var pair in _tileEntry)
            {
                if (pair.Key.Visibility == Visibility.Visible) _selection.Add(pair.Value.RelativePath);
            }
            ApplyTileStyles();
            UpdateSelectionBar();
        }

        private void ClearSelection()
        {
            _selection.Clear();
            _lastClickedPath = null;
            ApplyTileStyles();
            UpdateSelectionBar();
        }

        private void UpdateSelectionBar()
        {
            if (_selBar == null) return;

            // 丢掉刷新后已不存在的选中项
            var existing = new HashSet<string>();
            foreach (var entry in _tileEntry.Values) existing.Add(entry.RelativePath);
            _selection.RemoveWhere(path => !existing.Contains(path));

            int count = _selection.Count;
            _selBar.Visibility = count == 0 ? Visibility.Collapsed : Visibility.Visible;
            if (count == 0) return;

            long total = 0;
            foreach (var entry in _tileEntry.Values)
            {
                if (_selection.Contains(entry.RelativePath)) total += entry.Size;
            }
            _selText.Text = "已选 " + count + " 项" + (total > 0 ? " · " + WebUI.SizeText(total) : "");
            if (_copyLinkButton != null)
                _copyLinkButton.Visibility = count == 1 ? Visibility.Visible : Visibility.Collapsed;
        }

        private async void DeleteSelected_Click(object sender, RoutedEventArgs e)
        {
            var targets = new List<ShareEntry>();
            foreach (var entry in _tileEntry.Values)
            {
                if (_selection.Contains(entry.RelativePath)) targets.Add(entry);
            }
            if (targets.Count == 0) return;

            string message = targets.Count == 1
                ? "确定删除「" + targets[0].Name + "」吗？"
                : "确定删除选中的 " + targets.Count + " 项吗？";
            if (MessageBox.Show(message, "删除确认", MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;

            ClearSelection();
            int done = await _model.DeleteEntriesAsync(targets);
            ShowToast(done == targets.Count ? "已删除 " + done + " 项" : "已删除 " + done + " / " + targets.Count + " 项");
        }

        private Button MakeIconTextButton(string glyph, string tooltip)
        {
            var btn = new Button {
                Content = glyph, ToolTip = tooltip, Width = 30, Height = 30,
                FontSize = 15, Style = (Style)FindResource("RoundButton")
            };
            Theme.AttachPress(btn);
            return btn;
        }

        private static Color MimeColor(string name)
        {
            switch (MimeTypes.Category(name))
            {
                case FileCategory.Image: return Color.FromRgb(0x80, 0x80, 0x80);
                case FileCategory.Video: return Color.FromRgb(0x80, 0x80, 0x80);
                case FileCategory.Audio: return Color.FromRgb(0x80, 0x80, 0x80);
                case FileCategory.Archive: return Color.FromRgb(0x80, 0x80, 0x80);
                case FileCategory.Code: return Color.FromRgb(0x80, 0x80, 0x80);
                case FileCategory.Document: return Color.FromRgb(0x80, 0x80, 0x80);
                default: return Theme.Teal;
            }
        }

        private static string FileGlyph(string name)
        {
            switch (MimeTypes.Category(name))
            {
                case FileCategory.Image: return "▧";
                case FileCategory.Video: return "▶";
                case FileCategory.Audio: return "♫";
                case FileCategory.Archive: return "▤";
                case FileCategory.Code: return "⌘";
                case FileCategory.Document: return "▤";
                default: return "▢";
            }
        }

        private static Color ColorFromHex(uint hex)
        {
            return Color.FromRgb((byte)(hex >> 16), (byte)(hex >> 8), (byte)hex);
        }
    }
}
