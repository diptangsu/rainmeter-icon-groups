# UiControls.ps1 - Shared WinForms dialogs and custom C# controls (ModernWin32, ModernListView, ModernCard, ModernButton, ModernSwatch, ModernSlider)

function Register-ModernUiControls {
if (-not ([System.Management.Automation.PSTypeName]'ModernSlider').Type) {
    Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public static class ModernWin32 {
    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, string lParam);

    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    public static void SetDarkTitleBar(IntPtr hwnd, bool enabled) {
        if (hwnd == IntPtr.Zero) return;
        try {
            int val = enabled ? 1 : 0;
            if (DwmSetWindowAttribute(hwnd, 20, ref val, sizeof(int)) != 0) {
                DwmSetWindowAttribute(hwnd, 19, ref val, sizeof(int));
            }
            // Force immediate non-client titlebar repaint (SWP_NOSIZE|SWP_NOMOVE|SWP_NOZORDER|SWP_NOACTIVATE|SWP_FRAMECHANGED)
            SetWindowPos(hwnd, IntPtr.Zero, 0, 0, 0, 0, 0x0037u);
        } catch { }
    }

    public static void SetCueBanner(IntPtr hwnd, string text) {
        if (hwnd == IntPtr.Zero) return;
        try {
            SendMessage(hwnd, 0x1501, new IntPtr(1), text ?? "");
        } catch { }
    }

    public static GraphicsPath CreateRoundRect(RectangleF rect, float radius) {
        GraphicsPath path = new GraphicsPath();
        if (radius <= 0.5f || rect.Width <= 1f || rect.Height <= 1f) {
            path.AddRectangle(rect);
            return path;
        }
        float d = Math.Min(radius * 2f, Math.Min(rect.Width, rect.Height));
        path.AddArc(rect.X, rect.Y, d, d, 180f, 90f);
        path.AddArc(rect.Right - d, rect.Y, d, d, 270f, 90f);
        path.AddArc(rect.Right - d, rect.Bottom - d, d, d, 0f, 90f);
        path.AddArc(rect.X, rect.Bottom - d, d, d, 90f, 90f);
        path.CloseFigure();
        return path;
    }
}

public class ListViewDropTarget {
    public bool IsValid { get; set; }
    public bool IsNoOp { get; set; }
    public int InsertSlot { get; set; }
    public int FinalIndex { get; set; }
    public int TargetItemIndex { get; set; }
    public bool InsertAfter { get; set; }
    public Rectangle BarRect { get; set; }
}

public class ModernListView : ListView {
    [DllImport("user32.dll")]
    private static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, IntPtr lParam);

    private const int WM_PAINT = 0x000F;
    private const int WM_HSCROLL = 0x0114;
    private const int WM_VSCROLL = 0x0115;
    private const int WM_MOUSEWHEEL = 0x020A;
    private const int SB_LINEUP = 0;
    private const int SB_LINEDOWN = 1;

    private int _dropInsertSlot = -1;
    private int _dragSourceIndex = -1;
    private Rectangle _dropBarRect = Rectangle.Empty;
    private long _lastAutoScrollTick = 0;

    public Color DropIndicatorColor { get; set; }

    public ModernListView() {
        this.DoubleBuffered = true;
        this.SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.EnableNotifyMessage, true);
        this.DropIndicatorColor = Color.FromArgb(59, 130, 246);
    }

    public ListViewDropTarget ComputeDropTarget(Point clientPt, int sourceIndex) {
        ListViewDropTarget res = new ListViewDropTarget();
        res.IsValid = false;
        res.IsNoOp = false;
        res.InsertSlot = -1;
        res.FinalIndex = -1;
        res.TargetItemIndex = -1;
        res.InsertAfter = false;
        res.BarRect = Rectangle.Empty;

        int count = this.Items.Count;
        if (count <= 0) return res;

        // Partition items into visual rows (items in LargeIcon/AutoArrange flow left-to-right, top-to-bottom)
        List<int> rowStarts = new List<int>();
        List<int> rowEnds = new List<int>();
        List<int> rowTops = new List<int>();
        List<int> rowBottoms = new List<int>();

        int curStart = 0;
        Rectangle firstB = this.Items[0].Bounds;
        int curTop = firstB.Top;
        int curBottom = firstB.Bottom;

        for (int i = 1; i < count; i++) {
            Rectangle b = this.Items[i].Bounds;
            int rowH = Math.Max(24, curBottom - curTop);
            if (Math.Abs(b.Top - curTop) > rowH / 2) {
                rowStarts.Add(curStart);
                rowEnds.Add(i - 1);
                rowTops.Add(curTop);
                rowBottoms.Add(curBottom);
                curStart = i;
                curTop = b.Top;
                curBottom = b.Bottom;
            } else {
                if (b.Top < curTop) curTop = b.Top;
                if (b.Bottom > curBottom) curBottom = b.Bottom;
            }
        }
        rowStarts.Add(curStart);
        rowEnds.Add(count - 1);
        rowTops.Add(curTop);
        rowBottoms.Add(curBottom);

        int rowCount = rowStarts.Count;
        int insertSlot = count;
        int targetItemIndex = count - 1;
        bool insertAfter = true;
        Rectangle barRect = Rectangle.Empty;

        // Dropping well below the last row always appends to the end
        if (clientPt.Y > rowBottoms[rowCount - 1] + 18) {
            Rectangle lastB = this.Items[count - 1].Bounds;
            Rectangle lastIcon = this.Items[count - 1].GetBounds(ItemBoundsPortion.Icon);
            int barX = Math.Min(Math.Max(4, this.ClientSize.Width - 6), lastB.Right + 4);
            int top = (lastIcon.Height > 0 ? lastIcon.Top : lastB.Top) - 2;
            int h = Math.Max(44, Math.Min(Math.Max(44, lastB.Height - 4), 68));
            barRect = new Rectangle(barX - 2, Math.Max(2, top), 4, h);
        } else {
            // Find the visual row containing or nearest vertically to clientPt.Y
            int chosenRow = rowCount - 1;
            if (clientPt.Y <= rowTops[0]) {
                chosenRow = 0;
            } else if (clientPt.Y >= rowBottoms[rowCount - 1]) {
                chosenRow = rowCount - 1;
            } else {
                int bestDist = int.MaxValue;
                for (int r = 0; r < rowCount; r++) {
                    if (clientPt.Y >= rowTops[r] && clientPt.Y <= rowBottoms[r]) {
                        chosenRow = r;
                        break;
                    }
                    int midY = (rowTops[r] + rowBottoms[r]) / 2;
                    int dist = Math.Abs(clientPt.Y - midY);
                    if (dist < bestDist) {
                        bestDist = dist;
                        chosenRow = r;
                    }
                }
            }

            int rStart = rowStarts[chosenRow];
            int rEnd = rowEnds[chosenRow];
            bool placed = false;

            for (int k = rStart; k <= rEnd; k++) {
                Rectangle b = this.Items[k].Bounds;
                Rectangle iconB = this.Items[k].GetBounds(ItemBoundsPortion.Icon);
                int midX = (iconB.Width > 0) ? (iconB.Left + iconB.Width / 2) : (b.Left + b.Width / 2);
                if (clientPt.X < midX) {
                    insertSlot = k;
                    targetItemIndex = k;
                    insertAfter = false;
                    int barX;
                    if (k == rStart) {
                        barX = Math.Max(4, b.Left - 4);
                    } else {
                        Rectangle prevB = this.Items[k - 1].Bounds;
                        barX = (prevB.Right + b.Left) / 2;
                    }
                    int top = (iconB.Height > 0 ? iconB.Top : b.Top) - 2;
                    int h = Math.Max(44, Math.Min(Math.Max(44, b.Height - 4), 68));
                    barRect = new Rectangle(barX - 2, Math.Max(2, top), 4, h);
                    placed = true;
                    break;
                }
            }

            if (!placed) {
                insertSlot = rEnd + 1;
                targetItemIndex = rEnd;
                insertAfter = true;
                Rectangle lastB = this.Items[rEnd].Bounds;
                Rectangle lastIcon = this.Items[rEnd].GetBounds(ItemBoundsPortion.Icon);
                int barX = Math.Min(Math.Max(4, this.ClientSize.Width - 6), lastB.Right + 4);
                int top = (lastIcon.Height > 0 ? lastIcon.Top : lastB.Top) - 2;
                int h = Math.Max(44, Math.Min(Math.Max(44, lastB.Height - 4), 68));
                barRect = new Rectangle(barX - 2, Math.Max(2, top), 4, h);
            }
        }

        int finalIdx = insertSlot;
        if (sourceIndex >= 0 && insertSlot > sourceIndex) {
            finalIdx = insertSlot - 1;
        }
        if (finalIdx < 0) finalIdx = 0;
        if (finalIdx >= count) finalIdx = count - 1;

        bool isNoOp = (sourceIndex >= 0 && (insertSlot == sourceIndex || insertSlot == sourceIndex + 1));

        res.IsValid = true;
        res.IsNoOp = isNoOp;
        res.InsertSlot = insertSlot;
        res.FinalIndex = finalIdx;
        res.TargetItemIndex = targetItemIndex;
        res.InsertAfter = insertAfter;
        res.BarRect = barRect;
        return res;
    }

    public void SetDragSource(int sourceIndex) {
        if (!this.IsHandleCreated || this.IsDisposed) {
            _dragSourceIndex = sourceIndex;
            return;
        }
        if (_dragSourceIndex == sourceIndex) return;
        int oldSource = _dragSourceIndex;
        _dragSourceIndex = sourceIndex;
        if (oldSource >= 0 && oldSource < this.Items.Count) {
            this.Invalidate(Rectangle.Inflate(this.Items[oldSource].Bounds, 4, 4));
        }
        if (_dragSourceIndex >= 0 && _dragSourceIndex < this.Items.Count) {
            this.Invalidate(Rectangle.Inflate(this.Items[_dragSourceIndex].Bounds, 4, 4));
        }
        this.Update();
    }

    public void SetDropIndicator(int insertSlot, Rectangle barRect, int sourceIndex) {
        if (!this.IsHandleCreated || this.IsDisposed) return;
        bool sameBar = (_dropInsertSlot == insertSlot && _dropBarRect == barRect);
        bool sameSrc = (_dragSourceIndex == sourceIndex);
        if (sameBar && sameSrc) return;

        Rectangle oldBar = _dropBarRect;
        int oldSrc = _dragSourceIndex;
        _dropInsertSlot = insertSlot;
        _dropBarRect = barRect;
        _dragSourceIndex = sourceIndex;

        if (!oldBar.IsEmpty) {
            this.Invalidate(Rectangle.Inflate(oldBar, 10, 10));
        }
        if (!_dropBarRect.IsEmpty) {
            this.Invalidate(Rectangle.Inflate(_dropBarRect, 10, 10));
        }
        if (!sameSrc) {
            if (oldSrc >= 0 && oldSrc < this.Items.Count) {
                this.Invalidate(Rectangle.Inflate(this.Items[oldSrc].Bounds, 4, 4));
            }
            if (_dragSourceIndex >= 0 && _dragSourceIndex < this.Items.Count) {
                this.Invalidate(Rectangle.Inflate(this.Items[_dragSourceIndex].Bounds, 4, 4));
            }
        }
        this.Update();
    }

    public void ClearDropIndicator() {
        if (_dropInsertSlot == -1 && _dropBarRect.IsEmpty) return;
        Rectangle oldBar = _dropBarRect;
        _dropInsertSlot = -1;
        _dropBarRect = Rectangle.Empty;
        if (this.IsHandleCreated && !this.IsDisposed && !oldBar.IsEmpty) {
            this.Invalidate(Rectangle.Inflate(oldBar, 10, 10));
            this.Update();
        }
    }

    public void ClearDragState() {
        Rectangle oldBar = _dropBarRect;
        int oldSrc = _dragSourceIndex;
        bool hadAny = (_dropInsertSlot != -1 || !_dropBarRect.IsEmpty || _dragSourceIndex != -1);
        _dropInsertSlot = -1;
        _dragSourceIndex = -1;
        _dropBarRect = Rectangle.Empty;
        if (hadAny && this.IsHandleCreated && !this.IsDisposed) {
            if (!oldBar.IsEmpty) {
                this.Invalidate(Rectangle.Inflate(oldBar, 10, 10));
            }
            if (oldSrc >= 0 && oldSrc < this.Items.Count) {
                this.Invalidate(Rectangle.Inflate(this.Items[oldSrc].Bounds, 4, 4));
            }
            this.Update();
        }
    }

    public void AutoScrollForDrag(Point clientPt) {
        if (!this.IsHandleCreated || this.IsDisposed) return;
        int edgeZone = 30;
        int dir = 0;
        if (clientPt.Y < edgeZone) dir = -1;
        else if (clientPt.Y > this.ClientSize.Height - edgeZone) dir = 1;
        if (dir == 0) return;

        long now = Environment.TickCount;
        if (Math.Abs(now - _lastAutoScrollTick) < 85) return;
        _lastAutoScrollTick = now;

        SendMessage(this.Handle, WM_VSCROLL, new IntPtr(dir < 0 ? SB_LINEUP : SB_LINEDOWN), IntPtr.Zero);
    }

    protected override void WndProc(ref Message m) {
        base.WndProc(ref m);
        if ((m.Msg == WM_VSCROLL || m.Msg == WM_HSCROLL || m.Msg == WM_MOUSEWHEEL) &&
            (_dropInsertSlot >= 0 || _dragSourceIndex >= 0)) {
            _dropBarRect = Rectangle.Empty;
            if (this.IsHandleCreated && !this.IsDisposed) {
                this.Invalidate();
            }
            return;
        }
        if (m.Msg == WM_PAINT && (_dragSourceIndex >= 0 || (_dropInsertSlot >= 0 && !_dropBarRect.IsEmpty))) {
            if (!this.IsHandleCreated || this.IsDisposed) return;
            try {
                using (Graphics g = Graphics.FromHwnd(this.Handle)) {
                    g.SmoothingMode = SmoothingMode.AntiAlias;

                    if (_dragSourceIndex >= 0 && _dragSourceIndex < this.Items.Count) {
                        Rectangle sb = this.Items[_dragSourceIndex].Bounds;
                        if (sb.Width > 2 && sb.Height > 2 && sb.IntersectsWith(this.ClientRectangle)) {
                            RectangleF rf = new RectangleF(sb.X + 1.5f, sb.Y + 1.5f, sb.Width - 3f, sb.Height - 3f);
                            using (GraphicsPath sp = ModernWin32.CreateRoundRect(rf, 8))
                            using (SolidBrush dim = new SolidBrush(Color.FromArgb(64, this.BackColor)))
                            using (Pen dashPen = new Pen(Color.FromArgb(150, this.DropIndicatorColor), 1.3f)) {
                                dashPen.DashStyle = DashStyle.Dash;
                                g.FillPath(dim, sp);
                                g.DrawPath(dashPen, sp);
                            }
                        }
                    }

                    if (_dropInsertSlot >= 0 && !_dropBarRect.IsEmpty) {
                        Rectangle r = _dropBarRect;
                        int cx = r.X + (r.Width / 2);
                        int y1 = r.Top + 4;
                        int y2 = r.Bottom - 4;
                        if (y2 > y1) {
                            using (Pen glowPen = new Pen(Color.FromArgb(72, this.DropIndicatorColor), 7f)) {
                                glowPen.StartCap = LineCap.Round;
                                glowPen.EndCap = LineCap.Round;
                                g.DrawLine(glowPen, cx, y1, cx, y2);
                            }
                            using (Pen corePen = new Pen(this.DropIndicatorColor, 3f)) {
                                corePen.StartCap = LineCap.Round;
                                corePen.EndCap = LineCap.Round;
                                g.DrawLine(corePen, cx, y1, cx, y2);
                            }
                            using (SolidBrush capBrush = new SolidBrush(this.DropIndicatorColor)) {
                                g.FillEllipse(capBrush, cx - 3.5f, y1 - 3.5f, 7f, 7f);
                                g.FillEllipse(capBrush, cx - 3.5f, y2 - 3.5f, 7f, 7f);
                            }
                        }
                    }
                }
            } catch { }
        }
    }
}

public class ModernCard : Panel {
    public int CornerRadius { get; set; }
    public Color OuterBackColor { get; set; }
    public Color CardBackColor { get; set; }
    public Color BorderColor { get; set; }
    public bool DrawBorder { get; set; }
    public bool DrawRightDivider { get; set; }

    public ModernCard() {
        this.DoubleBuffered = true;
        this.ResizeRedraw = true;
        this.CornerRadius = 10;
        this.DrawBorder = true;
        this.DrawRightDivider = false;
        this.OuterBackColor = Color.FromArgb(15, 18, 25);
        this.CardBackColor = Color.FromArgb(26, 31, 44);
        this.BorderColor = Color.FromArgb(41, 49, 69);
    }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        if (this.DrawRightDivider) {
            using (SolidBrush bg = new SolidBrush(this.CardBackColor)) {
                g.FillRectangle(bg, this.ClientRectangle);
            }
            using (Pen pen = new Pen(this.BorderColor, 1f)) {
                g.DrawLine(pen, this.Width - 1, 0, this.Width - 1, this.Height);
            }
            return;
        }

        using (SolidBrush outer = new SolidBrush(this.OuterBackColor)) {
            g.FillRectangle(outer, this.ClientRectangle);
        }

        RectangleF rect = new RectangleF(0.5f, 0.5f, Math.Max(1f, this.Width - 1.5f), Math.Max(1f, this.Height - 1.5f));
        using (GraphicsPath path = ModernWin32.CreateRoundRect(rect, this.CornerRadius)) {
            using (SolidBrush fill = new SolidBrush(this.CardBackColor)) {
                g.FillPath(fill, path);
            }
            if (this.DrawBorder) {
                using (Pen pen = new Pen(this.BorderColor, 1f)) {
                    g.DrawPath(pen, path);
                }
            }
        }
    }
}

public class ModernButton : Control {
    private bool _hover = false;
    private bool _pressed = false;
    private bool _isActive = false;
    private string _subtitle = "";

    public int CornerRadius { get; set; }
    public Color OuterBackColor { get; set; }
    public Color FillColor { get; set; }
    public Color HoverColor { get; set; }
    public Color PressColor { get; set; }
    public Color BorderColor { get; set; }
    public Color ActiveFillColor { get; set; }
    public Color ActiveBorderColor { get; set; }
    public Color ActiveTextColor { get; set; }
    public Color DisabledFillColor { get; set; }
    public Color DisabledTextColor { get; set; }
    public Color SubtitleColor { get; set; }
    public bool AlignLeft { get; set; }
    public bool ShowActiveBar { get; set; }
    public Color ActiveBarColor { get; set; }
    public int TextPaddingLeft { get; set; }

    public bool IsActive {
        get { return _isActive; }
        set {
            if (_isActive != value) {
                _isActive = value;
                this.Invalidate();
            }
        }
    }

    public string Subtitle {
        get { return _subtitle; }
        set {
            string v = value ?? "";
            if (_subtitle != v) {
                _subtitle = v;
                this.Invalidate();
            }
        }
    }

    public ModernButton() {
        this.SetStyle(
            ControlStyles.AllPaintingInWmPaint |
            ControlStyles.UserPaint |
            ControlStyles.OptimizedDoubleBuffer |
            ControlStyles.ResizeRedraw |
            ControlStyles.Selectable,
            true
        );
        // Disable built-in Control Click so OnMouseUp does not fire Click twice
        this.SetStyle(ControlStyles.StandardClick | ControlStyles.StandardDoubleClick, false);
        this.CornerRadius = 7;
        this.TextPaddingLeft = 12;
        this.OuterBackColor = Color.FromArgb(15, 18, 25);
        this.FillColor = Color.FromArgb(35, 42, 59);
        this.HoverColor = Color.FromArgb(46, 55, 76);
        this.PressColor = Color.FromArgb(29, 35, 49);
        this.BorderColor = Color.FromArgb(54, 64, 88);
        this.ActiveFillColor = Color.FromArgb(37, 99, 235);
        this.ActiveBorderColor = Color.FromArgb(59, 130, 246);
        this.ActiveTextColor = Color.White;
        this.DisabledFillColor = Color.FromArgb(22, 26, 37);
        this.DisabledTextColor = Color.FromArgb(86, 97, 118);
        this.SubtitleColor = Color.FromArgb(148, 163, 184);
        this.ActiveBarColor = Color.FromArgb(59, 130, 246);
        this.ForeColor = Color.FromArgb(241, 245, 249);
        this.Cursor = Cursors.Hand;
    }

    public void PerformClick() {
        if (this.Enabled) {
            this.OnClick(EventArgs.Empty);
        }
    }

    protected override void OnEnabledChanged(EventArgs e) {
        base.OnEnabledChanged(e);
        this.Cursor = this.Enabled ? Cursors.Hand : Cursors.Default;
        if (!this.Enabled) {
            _hover = false;
            _pressed = false;
        }
        this.Invalidate();
    }

    protected override void OnTextChanged(EventArgs e) {
        base.OnTextChanged(e);
        this.Invalidate();
    }

    protected override void OnMouseEnter(EventArgs e) {
        base.OnMouseEnter(e);
        if (this.Enabled) { _hover = true; this.Invalidate(); }
    }

    protected override void OnMouseLeave(EventArgs e) {
        base.OnMouseLeave(e);
        _hover = false;
        _pressed = false;
        this.Invalidate();
    }

    protected override void OnMouseDown(MouseEventArgs e) {
        base.OnMouseDown(e);
        if (this.Enabled && e.Button == MouseButtons.Left) {
            _pressed = true;
            this.Focus();
            this.Invalidate();
        }
    }

    protected override void OnMouseUp(MouseEventArgs e) {
        base.OnMouseUp(e);
        if (_pressed) {
            _pressed = false;
            this.Invalidate();
            if (this.Enabled && e.Button == MouseButtons.Left && this.ClientRectangle.Contains(e.Location)) {
                this.OnClick(EventArgs.Empty);
            }
        }
    }

    protected override void OnKeyDown(KeyEventArgs e) {
        base.OnKeyDown(e);
        if (this.Enabled && (e.KeyCode == Keys.Space || e.KeyCode == Keys.Enter)) {
            this.OnClick(EventArgs.Empty);
            e.Handled = true;
        }
    }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;

        using (SolidBrush outer = new SolidBrush(this.OuterBackColor)) {
            g.FillRectangle(outer, this.ClientRectangle);
        }

        Color fill = this.FillColor;
        Color border = this.BorderColor;
        Color textCol = this.ForeColor;

        if (!this.Enabled) {
            fill = this.DisabledFillColor;
            border = (this.BorderColor.A > 0) ? Color.FromArgb(90, this.BorderColor) : Color.Transparent;
            textCol = this.DisabledTextColor;
        } else if (_isActive) {
            fill = _pressed ? this.PressColor : this.ActiveFillColor;
            border = this.ActiveBorderColor;
            textCol = this.ActiveTextColor;
        } else if (_pressed) {
            fill = this.PressColor;
        } else if (_hover) {
            fill = this.HoverColor;
        }

        RectangleF rect = new RectangleF(0.5f, 0.5f, Math.Max(1f, this.Width - 1.5f), Math.Max(1f, this.Height - 1.5f));
        using (GraphicsPath path = ModernWin32.CreateRoundRect(rect, this.CornerRadius)) {
            using (SolidBrush b = new SolidBrush(fill)) {
                g.FillPath(b, path);
            }
            if (border.A > 0) {
                using (Pen p = new Pen(border, _isActive ? 1.25f : 1f)) {
                    g.DrawPath(p, path);
                }
            }
        }

        if (_isActive && this.ShowActiveBar) {
            RectangleF barRect = new RectangleF(3f, 7f, 3.5f, Math.Max(6f, this.Height - 14f));
            using (GraphicsPath barPath = ModernWin32.CreateRoundRect(barRect, 2f)) {
                using (SolidBrush barBrush = new SolidBrush(this.ActiveBarColor)) {
                    g.FillPath(barBrush, barPath);
                }
            }
        }

        if (!string.IsNullOrEmpty(_subtitle)) {
            Rectangle titleRect = new Rectangle(10, 5, Math.Max(1, this.Width - 20), 18);
            Rectangle subRect = new Rectangle(10, 22, Math.Max(1, this.Width - 20), 16);
            TextFormatFlags tf = TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix;
            using (Font subFont = new Font(this.Font.FontFamily, 8f, FontStyle.Regular)) {
                TextRenderer.DrawText(g, this.Text, this.Font, titleRect, textCol, tf);
                Color sc = _isActive ? Color.FromArgb(215, textCol) : (this.Enabled ? this.SubtitleColor : this.DisabledTextColor);
                TextRenderer.DrawText(g, _subtitle, subFont, subRect, sc, tf);
            }
        } else {
            TextFormatFlags tf = TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix;
            Rectangle textRect;
            if (this.AlignLeft) {
                tf |= TextFormatFlags.Left;
                int padL = this.TextPaddingLeft;
                textRect = new Rectangle(padL, 0, Math.Max(1, this.Width - padL - 8), this.Height);
            } else {
                tf |= TextFormatFlags.HorizontalCenter;
                textRect = new Rectangle(4, 0, Math.Max(1, this.Width - 8), this.Height);
            }
            TextRenderer.DrawText(g, this.Text, this.Font, textRect, textCol, tf);
        }
    }
}

public class ModernSwatch : Control {
    private bool _hover = false;
    private bool _pressed = false;
    private bool _selected = false;

    public Color OuterBackColor { get; set; }
    public Color SwatchColor { get; set; }
    public Color RingColor { get; set; }
    public Color HoverRingColor { get; set; }
    public bool IsNeutralDefault { get; set; }

    public bool IsSelected {
        get { return _selected; }
        set {
            if (_selected != value) {
                _selected = value;
                this.Invalidate();
            }
        }
    }

    public ModernSwatch() {
        this.SetStyle(
            ControlStyles.AllPaintingInWmPaint |
            ControlStyles.UserPaint |
            ControlStyles.OptimizedDoubleBuffer |
            ControlStyles.ResizeRedraw,
            true
        );
        this.SetStyle(ControlStyles.StandardClick | ControlStyles.StandardDoubleClick, false);
        this.Size = new Size(24, 24);
        this.OuterBackColor = Color.FromArgb(26, 31, 44);
        this.SwatchColor = Color.FromArgb(59, 130, 246);
        this.RingColor = Color.White;
        this.HoverRingColor = Color.FromArgb(148, 163, 184);
        this.Cursor = Cursors.Hand;
    }

    protected override void OnEnabledChanged(EventArgs e) {
        base.OnEnabledChanged(e);
        this.Cursor = this.Enabled ? Cursors.Hand : Cursors.Default;
        this.Invalidate();
    }

    protected override void OnMouseEnter(EventArgs e) {
        base.OnMouseEnter(e);
        if (this.Enabled) { _hover = true; this.Invalidate(); }
    }

    protected override void OnMouseLeave(EventArgs e) {
        base.OnMouseLeave(e);
        _hover = false;
        _pressed = false;
        this.Invalidate();
    }

    protected override void OnMouseDown(MouseEventArgs e) {
        base.OnMouseDown(e);
        if (this.Enabled && e.Button == MouseButtons.Left) {
            _pressed = true;
            this.Invalidate();
        }
    }

    protected override void OnMouseUp(MouseEventArgs e) {
        base.OnMouseUp(e);
        if (_pressed) {
            _pressed = false;
            this.Invalidate();
            if (this.Enabled && e.Button == MouseButtons.Left && this.ClientRectangle.Contains(e.Location)) {
                this.OnClick(EventArgs.Empty);
            }
        }
    }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;

        using (SolidBrush outer = new SolidBrush(this.OuterBackColor)) {
            g.FillRectangle(outer, this.ClientRectangle);
        }

        float size = Math.Min(this.Width, this.Height) - 2f;
        float pad = 1f;

        if (_selected) {
            using (Pen ring = new Pen(this.RingColor, 2f)) {
                g.DrawEllipse(ring, pad + 0.5f, pad + 0.5f, size - 1f, size - 1f);
            }
        } else if (_hover && this.Enabled) {
            using (Pen ring = new Pen(this.HoverRingColor, 1.5f)) {
                g.DrawEllipse(ring, pad + 0.5f, pad + 0.5f, size - 1f, size - 1f);
            }
        }

        float inset = _selected ? 4f : 3f;
        RectangleF circle = new RectangleF(inset, inset, Math.Max(4f, this.Width - inset * 2f), Math.Max(4f, this.Height - inset * 2f));
        Color fillCol = this.Enabled ? this.SwatchColor : Color.FromArgb(110, this.SwatchColor);

        if (this.IsNeutralDefault) {
            Color topCol = Color.FromArgb(fillCol.A, Math.Min(255, fillCol.R + 40), Math.Min(255, fillCol.G + 44), Math.Min(255, fillCol.B + 54));
            using (LinearGradientBrush gb = new LinearGradientBrush(circle, topCol, fillCol, 135f)) {
                g.FillEllipse(gb, circle);
            }
        } else {
            using (SolidBrush sb = new SolidBrush(fillCol)) {
                g.FillEllipse(sb, circle);
            }
        }

        using (Pen edge = new Pen(Color.FromArgb(80, 0, 0, 0), 1f)) {
            g.DrawEllipse(edge, circle);
        }
    }
}

public class ModernSlider : Control {
    private int _min = 0;
    private int _max = 100;
    private int _val = 100;
    private bool _hover = false;
    private bool _dragging = false;

    public Color OuterBackColor { get; set; }
    public Color TrackColor { get; set; }
    public Color FillColor { get; set; }
    public Color ThumbColor { get; set; }
    public Color ThumbBorderColor { get; set; }

    public event EventHandler ValueChanged;
    public event EventHandler ValueCommitted;

    public int Minimum {
        get { return _min; }
        set { _min = value; if (_val < _min) _val = _min; this.Invalidate(); }
    }

    public int Maximum {
        get { return _max; }
        set { _max = value; if (_val > _max) _val = _max; this.Invalidate(); }
    }

    public int Value {
        get { return _val; }
        set {
            int clamped = Math.Max(_min, Math.Min(_max, value));
            if (_val != clamped) {
                _val = clamped;
                this.Invalidate();
            }
        }
    }

    public ModernSlider() {
        this.SetStyle(
            ControlStyles.AllPaintingInWmPaint |
            ControlStyles.UserPaint |
            ControlStyles.OptimizedDoubleBuffer |
            ControlStyles.ResizeRedraw |
            ControlStyles.Selectable,
            true
        );
        this.Height = 26;
        this.OuterBackColor = Color.FromArgb(26, 31, 44);
        this.TrackColor = Color.FromArgb(48, 57, 78);
        this.FillColor = Color.FromArgb(59, 130, 246);
        this.ThumbColor = Color.White;
        this.ThumbBorderColor = Color.FromArgb(59, 130, 246);
        this.Cursor = Cursors.Hand;
    }

    private void SetFromX(int mouseX) {
        int pad = 9;
        int trackW = Math.Max(1, this.Width - (pad * 2));
        double ratio = (double)(mouseX - pad) / (double)trackW;
        if (ratio < 0.0) ratio = 0.0;
        if (ratio > 1.0) ratio = 1.0;
        int nextVal = _min + (int)Math.Round(ratio * (_max - _min));
        if (nextVal != _val) {
            _val = nextVal;
            this.Invalidate();
            EventHandler h = ValueChanged;
            if (h != null) h(this, EventArgs.Empty);
        }
    }

    protected override void OnMouseEnter(EventArgs e) {
        base.OnMouseEnter(e);
        _hover = true;
        this.Invalidate();
    }

    protected override void OnMouseLeave(EventArgs e) {
        base.OnMouseLeave(e);
        _hover = false;
        this.Invalidate();
    }

    protected override void OnMouseDown(MouseEventArgs e) {
        base.OnMouseDown(e);
        if (e.Button == MouseButtons.Left) {
            _dragging = true;
            this.Focus();
            SetFromX(e.X);
            this.Invalidate();
        }
    }

    protected override void OnMouseMove(MouseEventArgs e) {
        base.OnMouseMove(e);
        if (_dragging) {
            SetFromX(e.X);
        }
    }

    protected override void OnMouseUp(MouseEventArgs e) {
        base.OnMouseUp(e);
        if (_dragging) {
            _dragging = false;
            SetFromX(e.X);
            this.Invalidate();
            EventHandler h = ValueCommitted;
            if (h != null) h(this, EventArgs.Empty);
        }
    }

    protected override bool IsInputKey(Keys keyData) {
        if (keyData == Keys.Left || keyData == Keys.Right) return true;
        return base.IsInputKey(keyData);
    }

    protected override void OnKeyDown(KeyEventArgs e) {
        base.OnKeyDown(e);
        int delta = 0;
        if (e.KeyCode == Keys.Left) delta = -2;
        else if (e.KeyCode == Keys.Right) delta = 2;
        if (delta != 0) {
            int nextVal = Math.Max(_min, Math.Min(_max, _val + delta));
            if (nextVal != _val) {
                _val = nextVal;
                this.Invalidate();
                EventHandler h1 = ValueChanged;
                if (h1 != null) h1(this, EventArgs.Empty);
                EventHandler h2 = ValueCommitted;
                if (h2 != null) h2(this, EventArgs.Empty);
            }
            e.Handled = true;
        }
    }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;

        using (SolidBrush outer = new SolidBrush(this.OuterBackColor)) {
            g.FillRectangle(outer, this.ClientRectangle);
        }

        int pad = 9;
        float trackW = Math.Max(4f, this.Width - (pad * 2f));
        float trackH = 5f;
        float trackY = (this.Height - trackH) / 2f;

        RectangleF trackRect = new RectangleF(pad, trackY, trackW, trackH);
        using (GraphicsPath tp = ModernWin32.CreateRoundRect(trackRect, 2.5f)) {
            using (SolidBrush tb = new SolidBrush(this.TrackColor)) {
                g.FillPath(tb, tp);
            }
        }

        float ratio = (_max > _min) ? (float)(_val - _min) / (float)(_max - _min) : 0f;
        float thumbX = pad + (ratio * trackW);
        float fillW = Math.Max(0f, thumbX - pad);

        if (fillW > 1f) {
            RectangleF fillRect = new RectangleF(pad, trackY, fillW, trackH);
            using (GraphicsPath fp = ModernWin32.CreateRoundRect(fillRect, 2.5f)) {
                using (SolidBrush fb = new SolidBrush(this.FillColor)) {
                    g.FillPath(fb, fp);
                }
            }
        }

        float thumbR = (_dragging || _hover) ? 7.5f : 6.5f;
        if (_hover || _dragging) {
            float haloR = thumbR + 3.5f;
            using (SolidBrush hb = new SolidBrush(Color.FromArgb(45, this.FillColor))) {
                g.FillEllipse(hb, thumbX - haloR, (this.Height / 2f) - haloR, haloR * 2f, haloR * 2f);
            }
        }

        RectangleF thumbRect = new RectangleF(thumbX - thumbR, (this.Height / 2f) - thumbR, thumbR * 2f, thumbR * 2f);
        using (SolidBrush thb = new SolidBrush(this.ThumbColor)) {
            g.FillEllipse(thb, thumbRect);
        }
        using (Pen thp = new Pen(this.ThumbBorderColor, 2f)) {
            g.DrawEllipse(thp, thumbRect);
        }
    }
}
"@
}
}

function Show-BrokenShortcutDialog([string]$AppName, [string]$TargetPath, [string]$Reason = "", [bool]$DarkMode = $true) {
    $dlg = New-Object Windows.Forms.Form
    $fTitle = New-Object Drawing.Font("Segoe UI Semibold", 11)
    $fBody  = New-Object Drawing.Font("Segoe UI", 9.25)
    $fMono  = New-Object Drawing.Font("Consolas", 8.75)
    $fBtn   = New-Object Drawing.Font("Segoe UI Semibold", 9)
    try {
        $bg      = if ($DarkMode) { [Drawing.Color]::FromArgb(20, 24, 34) } else { [Drawing.Color]::FromArgb(248, 250, 252) }
        $fg      = if ($DarkMode) { [Drawing.Color]::FromArgb(241, 245, 249) } else { [Drawing.Color]::FromArgb(15, 23, 42) }
        $muted   = if ($DarkMode) { [Drawing.Color]::FromArgb(148, 163, 184) } else { [Drawing.Color]::FromArgb(100, 116, 139) }
        $boxBg   = if ($DarkMode) { [Drawing.Color]::FromArgb(14, 17, 25) } else { [Drawing.Color]::White }
        $danger  = if ($DarkMode) { [Drawing.Color]::FromArgb(248, 113, 113) } else { [Drawing.Color]::FromArgb(220, 38, 38) }
        $btnBg   = if ($DarkMode) { [Drawing.Color]::FromArgb(35, 42, 59) } else { [Drawing.Color]::FromArgb(226, 232, 240) }
        $btnBdr  = if ($DarkMode) { [Drawing.Color]::FromArgb(54, 64, 88) } else { [Drawing.Color]::FromArgb(198, 208, 223) }
        $accBg   = [Drawing.Color]::FromArgb(37, 99, 235)
        $delBg   = if ($DarkMode) { [Drawing.Color]::FromArgb(52, 24, 32) } else { [Drawing.Color]::FromArgb(254, 226, 226) }
        $delBdr  = if ($DarkMode) { [Drawing.Color]::FromArgb(120, 46, 62) } else { [Drawing.Color]::FromArgb(248, 113, 113) }

        $dlg.Text = "Broken Shortcut"
        $dlg.ClientSize = New-Object Drawing.Size(468, 204)
        $dlg.StartPosition = "CenterScreen"
        $dlg.FormBorderStyle = "FixedDialog"
        $dlg.MaximizeBox = $false
        $dlg.MinimizeBox = $false
        $dlg.TopMost = $true
        $dlg.BackColor = $bg
        $dlg.ForeColor = $fg

        $lblHead = New-Object Windows.Forms.Label
        $lblHead.Text = "Target not found: $AppName"
        $lblHead.Location = New-Object Drawing.Point(18, 16)
        $lblHead.Size = New-Object Drawing.Size(432, 24)
        $lblHead.Font = $fTitle
        $lblHead.ForeColor = $danger
        $lblHead.UseMnemonic = $false

        $lblDesc = New-Object Windows.Forms.Label
        $lblDesc.Text = if (![string]::IsNullOrWhiteSpace($Reason)) { $Reason } else { "The target file or folder may have been moved or uninstalled." }
        $lblDesc.Location = New-Object Drawing.Point(18, 44)
        $lblDesc.Size = New-Object Drawing.Size(432, 34)
        $lblDesc.Font = $fBody
        $lblDesc.ForeColor = $muted
        $lblDesc.UseMnemonic = $false

        $txtPath = New-Object Windows.Forms.TextBox
        $txtPath.Text = if ([string]::IsNullOrWhiteSpace($TargetPath)) { "(empty path)" } else { $TargetPath }
        $txtPath.Location = New-Object Drawing.Point(18, 86)
        $txtPath.Size = New-Object Drawing.Size(432, 46)
        $txtPath.Multiline = $true
        $txtPath.ReadOnly = $true
        $txtPath.BorderStyle = "FixedSingle"
        $txtPath.Font = $fMono
        $txtPath.BackColor = $boxBg
        $txtPath.ForeColor = $fg

        $btnRelocate = New-Object Windows.Forms.Button
        $btnRelocate.Text = "Relocate..."
        $btnRelocate.Location = New-Object Drawing.Point(18, 150)
        $btnRelocate.Size = New-Object Drawing.Size(112, 34)
        $btnRelocate.Font = $fBtn
        $btnRelocate.FlatStyle = "Flat"
        $btnRelocate.BackColor = $accBg
        $btnRelocate.ForeColor = [Drawing.Color]::White
        $btnRelocate.FlatAppearance.BorderColor = $accBg
        $btnRelocate.DialogResult = [Windows.Forms.DialogResult]::Yes

        $btnRemove = New-Object Windows.Forms.Button
        $btnRemove.Text = "Remove Shortcut"
        $btnRemove.Location = New-Object Drawing.Point(140, 150)
        $btnRemove.Size = New-Object Drawing.Size(134, 34)
        $btnRemove.Font = $fBtn
        $btnRemove.FlatStyle = "Flat"
        $btnRemove.BackColor = $delBg
        $btnRemove.ForeColor = $danger
        $btnRemove.FlatAppearance.BorderColor = $delBdr
        $btnRemove.DialogResult = [Windows.Forms.DialogResult]::No

        $btnClose = New-Object Windows.Forms.Button
        $btnClose.Text = "Close"
        $btnClose.Location = New-Object Drawing.Point(364, 150)
        $btnClose.Size = New-Object Drawing.Size(86, 34)
        $btnClose.Font = $fBtn
        $btnClose.FlatStyle = "Flat"
        $btnClose.BackColor = $btnBg
        $btnClose.ForeColor = $fg
        $btnClose.FlatAppearance.BorderColor = $btnBdr
        $btnClose.DialogResult = [Windows.Forms.DialogResult]::Cancel

        $dlg.Controls.AddRange(@($lblHead, $lblDesc, $txtPath, $btnRelocate, $btnRemove, $btnClose))
        $dlg.AcceptButton = $btnRelocate
        $dlg.CancelButton = $btnClose
        $dlg.Add_Shown({
            [IconExtractor]::SetDarkTitleBar($dlg.Handle, $DarkMode)
            $dlg.Activate()
        })

        $res = $dlg.ShowDialog()
        if ($res -eq [Windows.Forms.DialogResult]::Yes) { return "Relocate" }
        if ($res -eq [Windows.Forms.DialogResult]::No) { return "Remove" }
        return "Cancel"
    } finally {
        $fTitle.Dispose(); $fBody.Dispose(); $fMono.Dispose(); $fBtn.Dispose()
        $dlg.Dispose()
    }
}

function Show-TextPrompt([string]$Title, [string]$Prompt, [string]$Default = "") {
    $form = New-Object Windows.Forms.Form
    $form.Text = $Title; $form.Width = 420; $form.Height = 155
    $form.TopMost = $true
    $form.StartPosition = "CenterScreen"; $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false; $form.MinimizeBox = $false
    $label = New-Object Windows.Forms.Label
    $label.Text = $Prompt; $label.Left = 12; $label.Top = 12; $label.Width = 380; $label.Height = 22
    $box = New-Object Windows.Forms.TextBox
    $box.Left = 12; $box.Top = 40; $box.Width = 380; $box.Text = $Default
    $ok = New-Object Windows.Forms.Button
    $ok.Text = "OK"; $ok.Left = 226; $ok.Top = 76; $ok.Width = 78; $ok.DialogResult = "OK"
    $cancel = New-Object Windows.Forms.Button
    $cancel.Text = "Cancel"; $cancel.Left = 314; $cancel.Top = 76; $cancel.Width = 78; $cancel.DialogResult = "Cancel"
    $form.Controls.AddRange(@($label,$box,$ok,$cancel))
    $form.AcceptButton = $ok; $form.CancelButton = $cancel
    $result = $form.ShowDialog()
    $value = if ($result -eq "OK") { $box.Text.Trim() } else { $null }
    $form.Dispose()
    return $value
}

function Select-Item([string]$Title, [string[]]$Items) {
    if (!$Items -or $Items.Count -eq 0) { [Windows.Forms.MessageBox]::Show("Nothing to select yet.","Icon Groups Launcher") | Out-Null; return $null }
    $form = New-Object Windows.Forms.Form
    $form.Text = $Title; $form.Width = 430; $form.Height = 155
    $form.TopMost = $true
    $form.StartPosition = "CenterScreen"; $form.FormBorderStyle = "FixedDialog"
    $label = New-Object Windows.Forms.Label
    $label.Text = "Choose an item:"; $label.Left = 12; $label.Top = 12; $label.Width = 390
    $combo = New-Object Windows.Forms.ComboBox
    $combo.Left = 12; $combo.Top = 38; $combo.Width = 390
    $combo.DropDownStyle = "DropDownList"
    [void]$combo.Items.AddRange([object[]]$Items)
    $combo.SelectedIndex = 0
    $ok = New-Object Windows.Forms.Button
    $ok.Text = "OK"; $ok.Left = 236; $ok.Top = 76; $ok.Width = 78; $ok.DialogResult = "OK"
    $cancel = New-Object Windows.Forms.Button
    $cancel.Text = "Cancel"; $cancel.Left = 324; $cancel.Top = 76; $cancel.Width = 78; $cancel.DialogResult = "Cancel"
    $form.Controls.AddRange(@($label,$combo,$ok,$cancel))
    $form.AcceptButton = $ok; $form.CancelButton = $cancel
    $result = $form.ShowDialog()
    $value = if ($result -eq "OK") { [string]$combo.SelectedItem } else { $null }
    $form.Dispose()
    return $value
}

function Get-Folder($Data) {
    $labels = @($Data.folders | ForEach-Object { [string]$_.name })
    $chosen = Select-Item "Choose folder" $labels
    if ($null -eq $chosen) { return $null }
    return @($Data.folders | Where-Object { $_.name -eq $chosen })[0]
}
