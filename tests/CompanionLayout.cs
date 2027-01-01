using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Windows.Forms;

namespace Offhand.Companion
{
    internal static class LayoutTest
    {
        private static IEnumerable<Control> Descendants(Control parent)
        {
            foreach (Control child in parent.Controls)
            {
                yield return child;
                foreach (Control nested in Descendants(child)) yield return nested;
            }
        }

        private static Rectangle BoundsInside(Control control, Control ancestor)
        {
            int x = control.Left;
            int y = control.Top;
            Control parent = control.Parent;
            while (parent != null && parent != ancestor)
            {
                x += parent.Left;
                y += parent.Top;
                parent = parent.Parent;
            }
            if (parent != ancestor) throw new Exception("Control is not inside the expected card.");
            return new Rectangle(x, y, control.Width, control.Height);
        }

        private static T One<T>(Control root, Func<T, bool> predicate) where T : Control
        {
            return Descendants(root).OfType<T>().Single(predicate);
        }

        private static void LayoutAll(Control parent)
        {
            foreach (Control child in parent.Controls) LayoutAll(child);
            parent.PerformLayout();
        }

        private static void RenderChildren(Control parent, Bitmap target, Point origin)
        {
            foreach (Control child in parent.Controls)
            {
                if (child.Width <= 0 || child.Height <= 0) continue;
                var table = parent as TableLayoutPanel;
                if (table != null && table.GetRowHeights()[table.GetRow(child)] == 0) continue;
                var toggle = parent.Controls.OfType<Button>().FirstOrDefault(button => button.Text == "Show" || button.Text == "Hide");
                if (toggle != null && ((toggle.Text == "Show" && child != toggle && child != parent.Controls[0]
                        && child.AccessibleName != "System status summary") ||
                    (toggle.Text == "Hide" && child.AccessibleName == "System status summary"))) continue;
                Point location = new Point(origin.X + child.Left, origin.Y + child.Top);
                using (var bitmap = new Bitmap(child.Width, child.Height))
                {
                    child.DrawToBitmap(bitmap, new Rectangle(Point.Empty, bitmap.Size));
                    RenderChildren(child, bitmap, Point.Empty);
                    using (var graphics = Graphics.FromImage(target)) graphics.DrawImageUnscaled(bitmap, location);
                }
            }
        }

        private static void CheckDisplayListHeight(CompanionForm form, Panel config)
        {
            var list = One<CheckedListBox>(config, control => true);
            var identify = One<Button>(config, button => button.Text == "Identify Displays");
            var flags = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;
            var refresh = typeof(CompanionForm).GetMethod("RefreshDisplayControls", flags);
            var original = typeof(CompanionForm).GetField("uiDisplays", flags).GetValue(form);
            var viewport = form.Controls.OfType<Panel>().Single(panel => panel.AutoScroll);
            var stack = viewport.Controls.OfType<TableLayoutPanel>().Single();
            int compactCard = 0;
            foreach (int count in new[] { 1, 2, 4, 7, 1 })
            {
                var displays = Enumerable.Range(0, count).Select(i => new MonitorSelection.Display {
                    Index = i, Primary = i == 0, DeviceName = "DISPLAY" + i, StableId = "TEST" + i,
                    Bounds = new Rectangle(i * 2496, 0, 2496, 1664)
                }).ToList();
                refresh.Invoke(form, new object[] { displays, true });
                if (form.Visible) Application.DoEvents(); // Allow the queued topology refit to run.
                else form.ResizeDashboardToWorkingArea(new Rectangle(0, 0, 2496, 1600));
                if (list.Items.Count != count)
                    throw new Exception("Simulated topology changed while refitting the display list.");
                int expected = list.ItemHeight * Math.Min(4, count);
                if (list.ClientSize.Height != expected || identify.Top != list.Bottom + list.Margin.Bottom)
                    throw new Exception("Display picker reserved excess space for " + count + " display(s): "
                        + list.ClientSize.Height + "px, expected " + expected + "px.");
                if (compactCard == 0) compactCard = config.Height;
                else if ((count == 1 && config.Height != compactCard) || (count >= 4 && config.Height <= compactCard))
                    throw new Exception("Configuration height did not follow the connected display count.");
                if (form.Visible && viewport.ClientSize.Height > stack.Height + viewport.Padding.Vertical + 1)
                    throw new Exception("Display change left unused height between Setup and the footer.");
                if (form.Visible && count == 1)
                    Console.WriteLine("Single-display Setup: list " + list.Height + "px, one native row "
                        + list.ItemHeight + "px, dashboard " + form.Width + "x" + form.Height + "px.");
            }
            refresh.Invoke(form, new object[] { original, true });
        }

        private static void CheckScale(float factor, bool enlargedChildren = false)
        {
            // Synthetic work areas still obey WinForms' host MaxWindowTrackSize.
            // Verify scrolling at that native limit and full fit when space exists.
            using (var form = new CompanionForm())
            {
                form.CreateControl();
                form.Scale(new SizeF(factor, factor));
                LayoutAll(form);
                CheckHelpLayout(form, factor);

                Panel config = Descendants(form).OfType<Panel>().Single(panel =>
                    panel.Controls.OfType<Label>().Any(label => label.Text == "CONFIGURATION"));
                Panel advanced = Descendants(form).OfType<Panel>().Single(panel =>
                    panel.Controls.OfType<Label>().Any(label => label.Text == "WORKSPACE AND STARTUP"));
                if (!One<Button>(form, button => button.AccessibleName == "Setup tab").AccessibleDescription.StartsWith("Selected."))
                    throw new Exception("Setup must open first.");
                var delay = One<NumericUpDown>(advanced, control => true);
                var auto = One<CheckBox>(advanced, control => control.Text == "Auto-span WoW on launch");
                if (auto.Checked || Descendants(config).OfType<NumericUpDown>().Any()
                    || Descendants(config).OfType<Button>().Any(button => button.Text.StartsWith("Workspace")))
                    throw new Exception("Basic configuration exposes advanced controls or auto-span starts enabled.");
                form.SelectDashboardPage(true);
                LayoutAll(form);
                var displays = One<CheckedListBox>(config, control => true);
                var combos = Descendants(config).OfType<ComboBox>().ToArray();
                if (combos.Length != 2) throw new Exception("Expected Mainhand and game-side selectors.");
                ComboBox mainhand = combos.Single(control => control.AccessibleName == "Mainhand game display");
                ComboBox gameSide = combos.Single(control => control.AccessibleName == "Game side on single display");
                Button identify = One<Button>(config, control => control.Text == "Identify Displays");
                Button testSpan = One<Button>(config, control => control.Text == "Test WoW Span");
                CheckBox controllerAim = One<CheckBox>(config, control => control.Text == "Align Gamepad Aim");
                var flags = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;
                var updateAim = typeof(CompanionForm).GetMethod("UpdateControllerAimControl", flags);
                var stoppedPlan = new MonitorSelection.Plan
                {
                    Indices = new[] { 0, 1 },
                    MainhandBounds = new Rectangle(0, 0, 2560, 1440),
                    WorkspaceBounds = new Rectangle(2560, 0, 1920, 1080)
                };
                updateAim.Invoke(form, new object[] { true, null, stoppedPlan, false, false });
                if (!controllerAim.Enabled || !controllerAim.AccessibleDescription.Contains("Aligned span"))
                    throw new Exception("A new user must be able to configure eligible aim alignment before WoW starts.");
                updateAim.Invoke(form, new object[] { true, "_forever_", null, false, true });
                var aimStatus = (Label)typeof(CompanionForm).GetField("lblControllerAimStatus", flags).GetValue(form);
                if (!aimStatus.Text.Contains("two full displays") || !controllerAim.AccessibleDescription.Contains("Secondary Area"))
                    throw new Exception("An ineligible Forever layout must explain why aim alignment is unavailable.");
                LayoutAll(form);
                if (!testSpan.TabStop || !testSpan.AccessibleDescription.Contains("20 seconds"))
                    throw new Exception("Test WoW Span must expose its timing to keyboard and screen reader users.");
                if (enlargedChildren)
                {
                    form.Font = new Font("Segoe UI", 9f * factor);
                    displays.Scale(new SizeF(factor, factor));
                    delay.Parent.Controls[0].Scale(new SizeF(factor, factor));
                    LayoutAll(form);
                }

                Button custom = One<Button>(advanced, control => control.Text.StartsWith("Workspace layout ("));
                Button profiles = One<Button>(advanced, control => control.Text == "Workspace profiles...");
                foreach (Control control in new Control[] { delay, displays, mainhand, gameSide, identify, testSpan, controllerAim, aimStatus, custom, profiles })
                {
                    Panel owner = advanced.Contains(control) ? advanced : config;
                    Rectangle bounds = BoundsInside(control, owner);
                    if (bounds.Left < 0 || bounds.Top < 24 || bounds.Right > owner.ClientSize.Width
                        || bounds.Bottom > owner.ClientSize.Height)
                        throw new Exception(control.GetType().Name + " escaped the configuration card at " + factor + "x: " + bounds);
                    if (bounds.Width <= 0 || bounds.Height <= 0)
                        throw new Exception(control.GetType().Name + " collapsed at " + factor + "x.");
                    for (Control parent = control.Parent; parent != owner; parent = parent.Parent)
                    {
                        Rectangle inside = BoundsInside(control, parent);
                        if (!parent.ClientRectangle.Contains(inside))
                            throw new Exception(control.GetType().Name + " clipped by " + parent.GetType().Name
                                + " at " + factor + "x: " + inside);
                    }
                }

                Rectangle displayBounds = BoundsInside(displays, config);
                Rectangle mainhandBounds = BoundsInside(mainhand, config);
                Rectangle identifyBounds = BoundsInside(identify, config);
                if (displayBounds.Right >= mainhandBounds.Left || identifyBounds.Top < displayBounds.Bottom)
                    throw new Exception("Display list, Identify and Mainhand overlap at " + factor + "x.");
                var windowsSettings = BoundsInside(One<Button>(config, b => b.Text == "Windows Display Settings"), config);
                var testBounds = BoundsInside(testSpan, config);
                var aimBounds = BoundsInside(controllerAim, config);
                if (testBounds.Left != windowsSettings.Left || testBounds.Width != windowsSettings.Width
                    || testBounds.Top < windowsSettings.Bottom || aimBounds.Left != mainhandBounds.Left
                    || aimBounds.Top < BoundsInside(gameSide, config).Bottom)
                    throw new Exception("Setup actions and gamepad setting left their columns at " + factor + "x.");
                var customBounds = BoundsInside(custom, advanced);
                var profileBounds = BoundsInside(profiles, advanced);
                if (customBounds.Top != profileBounds.Top || customBounds.Height != profileBounds.Height
                    || customBounds.Right >= profileBounds.Left)
                    throw new Exception("Advanced layout/profile buttons are misaligned at " + factor + "x.");
                if (BoundsInside(gameSide, config).Top < mainhandBounds.Bottom)
                    throw new Exception("Game side overlaps Mainhand at " + factor + "x.");
                form.SelectDashboardPage(false);
                LayoutAll(form);
                CheckDisplayListHeight(form, config);
                foreach (Control field in new Control[] { delay, gameSide, mainhand })
                    if (!field.Parent.ClientRectangle.Contains(field.Bounds))
                        throw new Exception(field.AccessibleName + " is clipped by its own row at " + factor + "x.");

                Panel status = Descendants(form).OfType<Panel>().Single(panel =>
                    panel.Controls.OfType<Label>().Any(label => label.Text == "SYSTEM STATUS"));
                var summary = One<Label>(status, label => label.AccessibleName == "System status summary");
                if (!status.Controls.OfType<Button>().Any(button => button.Text == "Show") ||
                    !config.Controls.OfType<Button>().Any(button => button.Text == "Hide"))
                    throw new Exception("Fresh dashboard must collapse System Status and expand Configuration.");
                foreach (string heading in new[] { "DISPLAY DIAGNOSTICS", "ACTIVITY LOG" })
                {
                    Panel card = Descendants(form).OfType<Panel>().Single(panel =>
                        panel.Controls.OfType<Label>().Any(label => label.Text == heading));
                    if (!card.Controls.OfType<Button>().Any(button => button.Text == "Show"))
                        throw new Exception("Supporting panels must start collapsed.");
                }
                var span = One<Button>(form, button => button.Text == "Span WoW Now");
                var restore = One<Button>(form, button => button.Text == "Restore Window");
                if (span.Parent != restore.Parent || Math.Abs(span.Width-restore.Width)>1 ||
                    BoundsInside(span, form).Top >= BoundsInside(status, form).Top ||
                    span.Height < 44 * factor - 1 || Descendants(form).OfType<Button>().Any(button => button.Text == "Pause Monitor"))
                    throw new Exception("Primary actions must be prominent and precede System Status.");
                var expectation = One<Label>(form, label => label.AccessibleName == "Span guidance instructions");
                if (!expectation.Parent.Controls.OfType<Button>().Any(button => button.Text == "Hide") ||
                    !expectation.Text.Contains("Restore Window, set WoW graphics to Windowed, then click Span WoW Now"))
                    throw new Exception("The dashboard must show how to recover a blurry span beside the span controls.");
                Rectangle note = BoundsInside(expectation, form);
                if (note.Top < BoundsInside(span, form).Bottom || note.Bottom > BoundsInside(status, form).Top ||
                    expectation.GetPreferredSize(new Size(expectation.Width, 0)).Height > expectation.Height)
                    throw new Exception("The spanned-screen explanation must fit beneath the primary actions at " + factor + "x.");
                CheckActionGuidance(form);
                CheckLayoutReminder(form, span);
                form.UpdateClientStatus(null, false);
                if (!summary.Text.Contains("WoW not running")) throw new Exception("Collapsed status lost stopped-client text.");
                form.FitDashboardToWorkingArea(Screen.PrimaryScreen.WorkingArea);
                LayoutAll(form);
                var headingLabel = status.Controls.OfType<Label>().Single(label => label.Text == "SYSTEM STATUS");
                var showButton = status.Controls.OfType<Button>().Single(button => button.Text == "Show");
                if (!status.ClientRectangle.Contains(summary.Bounds) || summary.Left <= headingLabel.Right || summary.Right >= showButton.Left ||
                    TextRenderer.MeasureText(summary.Text, summary.Font).Width > summary.Width)
                    throw new Exception("Collapsed status summary must fit between its title and Show button at " + factor + "x.");
                string defaultPreview = Environment.GetEnvironmentVariable("OFFHAND_LAYOUT_PREVIEW");
                if (factor == 1f && !string.IsNullOrEmpty(defaultPreview))
                    using (var bitmap = new Bitmap(form.ClientSize.Width, form.ClientSize.Height))
                    {
                        using (var graphics = Graphics.FromImage(bitmap)) graphics.Clear(form.BackColor);
                        RenderChildren(form, bitmap, Point.Empty);
                        bitmap.Save(defaultPreview + ".default.png", System.Drawing.Imaging.ImageFormat.Png);
                    }
                form.UpdateClientStatus(new AddonStatus { Installed = false, SetupHint = "Install Offhand." }, true);
                if (!summary.Text.Contains("Check add-on")) throw new Exception("Collapsed status hid an addon problem.");
                Color attentionColor = summary.ForeColor;
                form.UpdateClientStatus(new AddonStatus { Installed = true }, true);
                if (!summary.Text.Contains("WoW running")) throw new Exception("Collapsed status lost running-client text.");
                var layoutLine = status.Controls.OfType<Label>().Single(label => label.Text.StartsWith("Display layout"));
                Color layoutColor = layoutLine.ForeColor;
                layoutLine.ForeColor = attentionColor;
                if (!summary.Text.Contains("Check display layout")) throw new Exception("Collapsed status hid a layout problem.");
                layoutLine.ForeColor = layoutColor;
                var tray = (NotifyIcon)typeof(CompanionForm).GetField("trayIcon",
                    System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic).GetValue(form);
                var monitorItem = tray.ContextMenuStrip.Items.OfType<ToolStripMenuItem>().Single(item => item.Text == "Pause background monitoring");
                monitorItem.PerformClick();
                if (!summary.Text.Contains("Monitoring paused")) throw new Exception("Tray pause must remain visible on dashboard.");
                if (monitorItem.Text != "Resume background monitoring") throw new Exception("Tray menu must allow resuming.");
                monitorItem.PerformClick();
                if (monitorItem.Text != "Pause background monitoring" || !summary.Text.Contains("WoW running"))
                    throw new Exception("Tray resume must restore launch monitoring and the client summary.");
                CompanionUi.PrimeScrollbars(form);
                var viewportBeforeToggles = form.Controls.OfType<Panel>().Single(panel => panel.AutoScroll);
                var stackBeforeToggles = viewportBeforeToggles.Controls.OfType<TableLayoutPanel>().Single();
                int stableContentWidth = stackBeforeToggles.Width;
                int transientResizes = 0, contentWidthChanges = 0, logHandleCreations = 0;
                var logControl = One<RichTextBox>(form, item => true);
                if (!logControl.IsHandleCreated) throw new Exception("Hidden Activity Log must be themed before its first Show.");
                EventHandler onOuterChange = (sender, args) => { transientResizes++; };
                EventHandler onContentChange = (sender, args) => { if (stackBeforeToggles.Width != stableContentWidth) contentWidthChanges++; };
                EventHandler onLogHandle = (sender, args) => { logHandleCreations++; };
                form.SizeChanged += onOuterChange;
                form.LocationChanged += onOuterChange;
                stackBeforeToggles.SizeChanged += onContentChange;
                logControl.HandleCreated += onLogHandle;
                for (int change = 0; change < 6; change++) {
                    form.SelectDashboardPage(change % 2 == 0);
                    LayoutAll(form);
                }
                foreach (Panel section in new[] { status,
                    Descendants(form).OfType<Panel>().Single(panel => panel.Controls.OfType<Label>().Any(label => label.Text == "DISPLAY DIAGNOSTICS")),
                    Descendants(form).OfType<Panel>().Single(panel => panel.Controls.OfType<Label>().Any(label => label.Text == "ACTIVITY LOG")) })
                {
                    bool expanded = section.Controls.OfType<Button>().Any(button => button.Text == "Hide");
                    Rectangle stableBounds = form.Bounds;
                    form.SetDashboardSectionExpanded(section, !expanded, true);
                    LayoutAll(form);
                    if (form.Bounds != stableBounds) throw new Exception("Toggling a panel resized or moved the dashboard.");
                    form.SetDashboardSectionExpanded(section, expanded, true);
                    LayoutAll(form);
                    if (form.Bounds != stableBounds) throw new Exception("Restoring a panel resized or moved the dashboard.");
                }
                form.SizeChanged -= onOuterChange;
                form.LocationChanged -= onOuterChange;
                stackBeforeToggles.SizeChanged -= onContentChange;
                logControl.HandleCreated -= onLogHandle;
                if (transientResizes != 0 || contentWidthChanges != 0 || logHandleCreations != 0)
                    throw new Exception("Show/Hide caused transient outer/content resizing or late log creation: "
                        + transientResizes + "/" + contentWidthChanges + "/" + logHandleCreations);
                form.SetDashboardSectionExpanded(status, true, false);
                var layoutStatus = status.Controls.OfType<Label>().Single(label => label.Text.StartsWith("Display layout"));
                var roomyDesktop = new Rectangle(0, 0, 2560, 2300);
                form.FitDashboardToWorkingArea(roomyDesktop);
                // Leave room for growth even when the runner caps native window height.
                form.Height = form.MinimumSize.Height;
                Rectangle startupBounds = form.Bounds;
                var legacy = new Dictionary<string, string> { { "DisplayIdentityVersion", "1" } };
                string review = CompanionForm.DisplaySelectionPrompt(legacy, true, true);
                if (!review.StartsWith("Confirm your saved displays\r\n") || !review.Contains("With WoW open") ||
                    !review.Contains("click Span WoW Now") || !review.Contains("when you click OK") ||
                    !review.Contains("\r\nTo change the layout, open Advanced > Workspace layout.") ||
                    CompanionForm.DisplaySelectionPrompt(legacy, false, true).Contains("Workspace layout"))
                    throw new Exception("Saved display review must explain when to open the confirmation and how to accept it.");
                layoutStatus.Text = review + string.Concat(Enumerable.Repeat("\r\nCheck your selected displays before applying the saved layout.", 12));
                form.UpdateClientStatus(null, false);
                Panel scrollPanel = form.Controls.OfType<Panel>().Single(panel => panel.AutoScroll);
                var cards = scrollPanel.Controls.OfType<TableLayoutPanel>().Single();
                if (cards.Height + scrollPanel.Padding.Vertical <= scrollPanel.ClientSize.Height)
                    throw new Exception("Fixture did not reproduce the initial status refresh outgrowing the startup window.");
                form.ResizeDashboardToWorkingArea(roomyDesktop);
                LayoutAll(form);
                bool contentOverflows = cards.Bottom > scrollPanel.ClientSize.Height - scrollPanel.Padding.Bottom;
                if (form.Width != startupBounds.Width || form.Left != startupBounds.Left
                    || form.Height <= startupBounds.Height || !roomyDesktop.Contains(form.Bounds)
                    || contentOverflows != scrollPanel.VerticalScroll.Visible)
                    throw new Exception("Status refresh must grow the Setup window within the work area at " + factor
                        + "x. Startup=" + startupBounds + ", current=" + form.Bounds
                        + ", viewport=" + scrollPanel.ClientSize + ", cardsBottom=" + cards.Bottom
                        + ", padding=" + scrollPanel.Padding + ", scrollbar=" + scrollPanel.VerticalScroll.Visible
                        + ", maximum=" + form.MaximumSize + ", host=" + SystemInformation.VirtualScreen);

                layoutStatus.Text = "Standard layout: full monitors\r\nSelected display layout\r\nGame 2560 × 1440  •  Workspace 1418 × 1440";
                form.UpdateClientStatus(null, false);
                if (!status.Controls.OfType<Label>().Any(label => label.Text == "WoW: Not running"))
                    throw new Exception("System Status omitted the stopped client state.");
                form.UpdateClientStatus(new AddonStatus {
                    WowDir = @"C:\Game\_forever_", Reason = @"Detailed diagnostic at C:\Game\_forever_\Interface\AddOns\Offhand",
                    SetupHint = "Install Offhand for the running WoW client."
                }, true);
                if (!status.Controls.OfType<Label>().Any(label => label.Text == "Install Offhand for the running WoW client.") ||
                    status.Controls.OfType<Label>().Any(label => label.Text.Contains(@"C:\Game")))
                    throw new Exception("System Status needs a next step without an installation path.");
                form.UpdateClientStatus(new AddonStatus {
                    Installed = true, WowDir = @"C:\Game\_forever_", ReleaseTag = "beta.26"
                }, true);
                if (!status.Controls.OfType<Label>().Any(label => label.Text == "WoW: Forever running") ||
                    !status.Controls.OfType<Label>().Any(label => label.Text == "Offhand addon: Installed (beta.26)"))
                    throw new Exception("System Status omitted the client or addon release.");
                // Reproduce the reported outer-scrollbar regression with the
                // complete dashboard, not only controls inside one card.
                foreach (Rectangle workArea in new[] { new Rectangle(0, 0, 2560, 1400),
                    new Rectangle(0, 0, 1920, 1000), new Rectangle(-1440, -1114, 1440, 2520) })
                {
                    form.FitDashboardToWorkingArea(workArea);
                    LayoutAll(form);
                    if (!workArea.Contains(form.Bounds))
                        throw new Exception("Dashboard escaped work area at " + factor + "x: " + form.Bounds);
                    Panel viewport = form.Controls.OfType<Panel>().Single(panel => panel.AutoScroll);
                    var stack = viewport.Controls.OfType<TableLayoutPanel>().Single();
                    var footer = form.Controls.OfType<TableLayoutPanel>().Single();
                    if (viewport.Bottom > footer.Top || footer.Bottom > form.ClientSize.Height)
                        throw new Exception("Scrolling dashboard overlaps pinned footer");
                    foreach (Control button in footer.Controls)
                        if (button.Bottom > footer.Height || button.Right > footer.Width || button.Height <= 0)
                            throw new Exception("Pinned footer control is clipped");
                    var help = One<Button>(form, button => button.Text == "?");
                    if (help.Left < 0 || help.Right > help.Parent.ClientSize.Width)
                        throw new Exception("Header help button escaped responsive layout");
                    var website = One<Button>(help.Parent, button => button.Text == "Website");
                    var discord = One<Button>(help.Parent, button => button.Text == "Discord");
                    var curseForge = One<Button>(help.Parent, button => button.Text == "CurseForge");
                    var version = One<Label>(help.Parent, label => label.Text.StartsWith("v2."));
                    if (website.Top < version.Bottom || discord.Top != website.Top || curseForge.Top != website.Top ||
                        website.Left != version.Left || website.Right >= discord.Left || discord.Right >= curseForge.Left ||
                        !help.Parent.ClientRectangle.Contains(website.Bounds) ||
                        !help.Parent.ClientRectangle.Contains(discord.Bounds) ||
                        !help.Parent.ClientRectangle.Contains(curseForge.Bounds) ||
                        help.Bounds.IntersectsWith(website.Bounds) || help.Bounds.IntersectsWith(discord.Bounds) ||
                        help.Bounds.IntersectsWith(curseForge.Bounds))
                        throw new Exception("Header links must fit in one aligned row below the version at " + factor + "x.");
                    if (stack.Right > viewport.ClientSize.Width - viewport.Padding.Right || viewport.HorizontalScroll.Visible || form.HorizontalScroll.Visible)
                        throw new Exception("Dashboard needs horizontal scrolling at " + factor + "x: stack=" + stack.Bounds + ", viewport=" + viewport.ClientSize);
                    var statusRows = status.Controls.OfType<Label>().Where(label => label != summary).OrderBy(label => label.Top).ToArray();
                    for (int i = 1; i < statusRows.Length; i++)
                        if (statusRows[i].Left != statusRows[0].Left ||
                            statusRows[i].Top < statusRows[i - 1].Bottom ||
                            !status.ClientRectangle.Contains(statusRows[i].Bounds))
                            throw new Exception("System Status rows overlap or escape the card at " + factor + "x.");
                    if (factor == 1f && workArea.Height >= 1400)
                    {
                        bool overflow = stack.Bottom > viewport.ClientSize.Height - viewport.Padding.Bottom;
                        bool atNativeLimit = form.Height >= SystemInformation.MaxWindowTrackSize.Height;
                        if (overflow ? !atNativeLimit || !viewport.VerticalScroll.Visible : viewport.VerticalScroll.Visible)
                            throw new Exception("Full dashboard should fit this work area without scrolling.");
                        string preview = Environment.GetEnvironmentVariable("OFFHAND_LAYOUT_PREVIEW");
                        if (!string.IsNullOrEmpty(preview) && workArea.Left == 0)
                        {
                            using (var bitmap = new Bitmap(form.ClientSize.Width, form.ClientSize.Height))
                            {
                                using (var graphics = Graphics.FromImage(bitmap)) graphics.Clear(form.BackColor);
                                RenderChildren(form, bitmap, Point.Empty);
                                bitmap.Save(preview, System.Drawing.Imaging.ImageFormat.Png);
                            }
                        }
                    }
                }
                form.SelectDashboardPage(true);
                foreach (Panel section in new[] { Descendants(form).OfType<Panel>().Single(panel =>
                    panel.Controls.OfType<Label>().Any(label => label.Text == "DISPLAY DIAGNOSTICS")) })
                {
                    form.SetDashboardSectionExpanded(section, true, false);
                    int expandedHeight = section.Height;
                    form.SetDashboardSectionExpanded(section, false, false);
                    if (section.Height >= expandedHeight) throw new Exception("Collapsing a section must release its space");
                    if (!section.Controls.OfType<Button>().Any(button => button.Text == "Show")) throw new Exception("Collapsed section needs keyboard-accessible Show action");
                    form.SetDashboardSectionExpanded(section, true, false);
                    if (section.Height != expandedHeight) throw new Exception("Expanded section failed to restore its layout");
                }
                foreach (int logicalWidth in new[] { 500, 640, 800 })
                {
                    form.ClientSize = new Size((int)(logicalWidth * factor), form.ClientSize.Height);
                    LayoutAll(form);
                    CheckActionGuidance(form);
                    Panel viewport = form.Controls.OfType<Panel>().Single(panel => panel.AutoScroll);
                    var stack = viewport.Controls.OfType<TableLayoutPanel>().Single();
                    foreach (Control section in stack.Controls)
                        if (stack.GetRowHeights()[stack.GetRow(section)] > 0 && Math.Abs(section.Width - stack.ClientSize.Width) > 2)
                            throw new Exception("Section does not use the available dashboard width");
                    if (viewport.HorizontalScroll.Visible || form.HorizontalScroll.Visible)
                        throw new Exception("Resizing introduced a horizontal scrollbar");
                }
                CheckWorkspaceLayoutCaption(form, config, advanced, custom, factor);
                CheckNavigation(form, config, advanced, factor);
                CheckHeaderBranding(form, factor);
                CheckTutorial(form, factor);
            }
        }

        private static void CheckActionGuidance(CompanionForm form)
        {
            var span=One<Button>(form,button=>button.Text=="Span WoW Now");
            var restore=One<Button>(form,button=>button.Text=="Restore Window");
            if(span.Parent!=restore.Parent || Math.Abs(span.Width-restore.Width)>1 || span.Height!=restore.Height)
                throw new Exception("Primary actions must share an equal-width aligned row.");
            var setup=One<Button>(form,button=>button.AccessibleName=="Setup tab");
            var advanced=One<Button>(form,button=>button.AccessibleName=="Advanced tab");
            Rectangle left=BoundsInside(setup,form),right=BoundsInside(advanced,form);
            Rectangle spanBounds=BoundsInside(span,form),restoreBounds=BoundsInside(restore,form);
            if(Math.Abs(left.Width-right.Width)>1 || left.Left!=spanBounds.Left || right.Right!=restoreBounds.Right ||
                Math.Abs(left.Right-spanBounds.Right)>1 || Math.Abs(right.Left-restoreBounds.Left)>1 ||
                Math.Abs((setup.Left+advanced.Right)-setup.Parent.ClientSize.Width)>1 ||
                setup.Font.Size!=advanced.Font.Size || setup.Font.Style!=advanced.Font.Style)
                throw new Exception("Tabs/actions must share a centered, symmetric two-column grid and matching tab weight.");
            if(!span.Font.Bold || restore.Font.Bold || span.FlatAppearance.BorderColor==restore.FlatAppearance.BorderColor)
                throw new Exception("Span must retain primary styling within the balanced action row.");
            if(Math.Abs(setup.Height-span.Height*32f/44f)>2 || setup.Height!=advanced.Height)
                throw new Exception("Navigation must retain its smaller 32px height relative to 44px actions after scaling.");
            foreach(var tab in new[]{setup,advanced})
                if(TextRenderer.MeasureText(tab.Text,tab.Font).Height+4>tab.Height)
                    throw new Exception("Reduced tab height clips its unchanged text.");
            if(Descendants(form).OfType<Label>().Any(label=>label.AccessibleName=="Span guidance" || label.AccessibleName=="Restore guidance") ||
                Descendants(form).OfType<Panel>().Any(panel=>panel.AccessibleName=="Apply your layout guide"))
                throw new Exception("Persistent captions/guidance must be replaced by the replayable tutorial.");
        }

        private static void CheckLayoutReminder(CompanionForm form, Button span)
        {
            var notice = One<Panel>(form, panel => panel.AccessibleName == "Layout reminder");
            var guidance = (Panel)notice.Parent;
            var stack = (TableLayoutPanel)guidance.Parent;
            var windowBounds = form.Bounds;
            int defaultWidth = stack.Width;
            int defaultHeight = guidance.Height;
            if (notice.Visible)
                throw new Exception("The layout reminder must take no space before a layout action.");

            var prompt = One<Label>(form, label => label.Name == "SetupPrompt");
            if (!prompt.Text.Contains("/offhand guide") || One<Button>(form, b => b.Name == "CheckAddon").Text != "Check again")
                throw new Exception("Setup must lead with the guide and offer a manual installation check.");
            string[] messages = {
                "Standard layout saved. WoW still has its previous layout. " + CompanionForm.StandardLayoutNextStep(1),
                "Standard layout saved. WoW still has its previous layout. " + CompanionForm.StandardLayoutNextStep(2),
                CompanionForm.ReloadLayoutInstruction
            };
            for (int i = 0; i < messages.Length; i++)
            {
                form.SetLayoutNotice(123, messages[i]);
                if (prompt.Text.Contains("/offhand guide"))
                    throw new Exception("Post-span guidance must replace the pre-span instructions.");
                form.SelectDashboardPage(i % 2 == 0);
                LayoutAll(form);
                var message = One<Label>(notice, label => label.AccessibleName == "Layout notice instructions");
                var dismiss = One<Button>(notice, button => button.AccessibleName == "Dismiss layout reminder");
                int textHeight = TextRenderer.MeasureText(message.Text, message.Font,
                    new Size(message.Width, int.MaxValue), TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix).Height;
                if (message.Text != messages[i] || !message.Text.Contains("/reload") ||
                    message.Height < textHeight || message.Right >= dismiss.Left ||
                    !notice.ClientRectangle.Contains(message.Bounds) || !notice.ClientRectangle.Contains(dismiss.Bounds) ||
                    guidance.Top < span.Parent.Bottom || guidance.Height <= defaultHeight ||
                    form.Bounds != windowBounds || stack.Width != defaultWidth)
                    throw new Exception("Layout reminder is clipped, hidden or changes the window geometry.");
            }
            form.SetDashboardSectionExpanded(guidance, false, false);
            int collapsedHeight = guidance.Height;
            form.SetLayoutNotice(123, "Latest span failure", spanFailed: true);
            if (notice.Visible || guidance.Height >= defaultHeight || guidance.Height != collapsedHeight)
                throw new Exception("Hidden guidance must stay collapsed when a new message arrives.");
            form.SetDashboardSectionExpanded(guidance, true, false);
            if (guidance.Height <= defaultHeight || !notice.Controls.OfType<Label>().Any(label => label.Text == "Latest span failure"))
                throw new Exception("Reopening guidance must show the latest notice.");
            form.SetLayoutNotice(0, "");
            if (!prompt.Text.Contains("/offhand guide"))
                throw new Exception("After restoration the unplaced client should see setup instructions again.");
            form.SelectDashboardPage(false);
            LayoutAll(form);
            if (notice.Visible || guidance.Height != defaultHeight || form.Bounds != windowBounds)
                throw new Exception("Clearing the layout reminder left a gap or resized the window.");
        }

        private static void CheckNavigation(CompanionForm form, Panel config, Panel advanced, float factor)
        {
            const System.Reflection.BindingFlags flags = System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static;
            var field = typeof(CompanionForm).GetField("appSettings", flags);
            var settings = (Dictionary<string,string>)field.GetValue(null);
            var before = new Dictionary<string,string>(settings);
            var viewport = form.Controls.OfType<Panel>().Single(panel => panel.AutoScroll);
            var stack = viewport.Controls.OfType<TableLayoutPanel>().Single();
            var setup = One<Button>(form, button => button.AccessibleName == "Setup tab");
            var advancedTab = One<Button>(form, button => button.AccessibleName == "Advanced tab");
            if (setup.FlatAppearance.BorderSize != 1 || advancedTab.FlatAppearance.BorderSize != 1 ||
                setup.FlatAppearance.BorderColor != Color.FromArgb(43,43,49) ||
                advancedTab.FlatAppearance.BorderColor != setup.FlatAppearance.BorderColor || setup.BackColor != advancedTab.BackColor)
                throw new Exception("Navigation must remain visually separate from primary action buttons.");
            Rectangle outer = form.Bounds;
            int width = stack.Width;
            foreach (bool selectAdvanced in new[] { false, true, false, true, false }) {
                form.SelectDashboardPage(selectAdvanced);
                LayoutAll(form);
                int[] rows = stack.GetRowHeights();
                if ((rows[stack.GetRow(config)] > 0) == selectAdvanced ||
                    (rows[stack.GetRow(advanced)] > 0) != selectAdvanced)
                    throw new Exception("Navigation did not isolate Setup and Advanced content.");
                if (form.Bounds != outer || stack.Width != width ||
                    setup.AccessibleDescription.StartsWith("Selected.") == selectAdvanced ||
                    advancedTab.AccessibleDescription.StartsWith("Selected.") != selectAdvanced)
                    throw new Exception("Tab selection changed outer bounds/content width or lost selected state.");
                foreach (string title in new[] { "DISPLAY DIAGNOSTICS", "ACTIVITY LOG" }) {
                    var card = Descendants(form).OfType<Panel>().Single(panel => panel.Controls.OfType<Label>().Any(label => label.Text == title));
                    if ((rows[stack.GetRow(card)] > 0) != selectAdvanced)
                        throw new Exception("Troubleshooting content escaped the Advanced page.");
                }
                CheckActionGuidance(form);
                foreach (Button tab in new[] { setup, advancedTab })
                    if (TextRenderer.MeasureText(tab.Text, tab.Font).Width + 8 > tab.Width)
                        throw new Exception("Navigation text is clipped at " + factor + "x.");
            }
            var previewKey = typeof(Control).GetMethod("OnPreviewKeyDown", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
            var keyDown = typeof(Control).GetMethod("OnKeyDown", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
            foreach (Keys key in new[] { Keys.Right, Keys.Left, Keys.End, Keys.Home }) {
                var keyPreview = new PreviewKeyDownEventArgs(key);
                previewKey.Invoke(setup, new object[] { keyPreview });
                if (!keyPreview.IsInputKey) throw new Exception("Tab navigation key was treated as focus traversal: " + key);
                var input = new KeyEventArgs(key);
                keyDown.Invoke(setup, new object[] { input });
                bool shouldSelectAdvanced = key == Keys.Right || key == Keys.End;
                if (!input.Handled || !input.SuppressKeyPress ||
                    advancedTab.AccessibleDescription.StartsWith("Selected.") != shouldSelectAdvanced)
                    throw new Exception("Navigation keyboard handler lost its page selection: " + key);
            }
            if (settings.Count != before.Count || before.Any(pair => !settings.ContainsKey(pair.Key) || settings[pair.Key] != pair.Value))
                throw new Exception("Tab navigation changed existing saved preferences.");

        }

        private static void CheckTutorial(CompanionForm form, float factor)
        {
            if (!CompanionForm.TutorialNeeded(new Dictionary<string,string>()) ||
                CompanionForm.TutorialNeeded(new Dictionary<string,string>{{"CompanionTutorialSeen","True"}}) ||
                !CompanionForm.TutorialNeeded(new Dictionary<string,string>{{"CompanionTutorialSeen","invalid"}}))
                throw new Exception("First-run tutorial policy lost its dismissal boundary.");
            const System.Reflection.BindingFlags flags=System.Reflection.BindingFlags.NonPublic|System.Reflection.BindingFlags.Static;
            var settings=(Dictionary<string,string>)typeof(CompanionForm).GetField("appSettings",flags).GetValue(null);
            var before=new Dictionary<string,string>(settings);

            // WinForms ignores AutoScrollPosition until the control has been created.
            // DrawToBitmap can create a handle for a hidden control without doing that.
            settings["CompanionTutorialSeen"] = "True";
            CompanionForm.RememberCompanionVersion(settings);
            form.Opacity = 0;
            form.ShowInTaskbar = false;
            form.Show();
            settings.Clear();
            foreach (var pair in before) settings[pair.Key] = pair.Value;

            // Force scrolling even on hosts with a tall desktop.
            form.ClientSize = new Size(form.ClientSize.Width, (int)Math.Ceiling(420 * factor));
            form.SelectDashboardPage(false);
            LayoutAll(form);
            var bounds=form.Bounds;
            var viewport=form.Controls.OfType<Panel>().Single(panel=>panel.AutoScroll);
            viewport.AutoScrollPosition = new Point(0, 32);
            var savedScroll=viewport.AutoScrollPosition;
            if (savedScroll.Y >= 0) throw new Exception("The tutorial fixture must start with a scrolled dashboard.");
            var content=new System.Text.StringBuilder();
            var previewControl = One<DisplayPreview>(form, preview=>preview.Name=="SetupPreview");
            var swap = One<Button>(form,b=>b.Text=="Swap screens");
            if (!previewControl.Visible || !swap.Visible || previewControl.Height < 90 * factor ||
                BoundsInside(previewControl,form).Right > BoundsInside(swap,form).Left)
                throw new Exception("Setup needs a visible display review beside the swap control.");
            var samplePair = new List<MonitorSelection.Display> {new MonitorSelection.Display {StableId="A"}, new MonitorSelection.Display {StableId="B"}};
            if (!CompanionForm.OrdinaryPair(samplePair)) throw new Exception("Missing valid swap target");
            samplePair[0].StableId="b";
            if (CompanionForm.OrdinaryPair(samplePair)) throw new Exception("Cannot swap duplicate displays");
            samplePair[0].StableId=null;
            if (CompanionForm.OrdinaryPair(samplePair)) throw new Exception("Cannot swap unknown displays");
            form.StartDashboardTutorial();
            const int steps = 13;
            for(int step=0;step<steps;step++) {
                var overlay=One<Panel>(form,panel=>panel.AccessibleName=="Companion tutorial");
                var card=One<Panel>(overlay,panel=>panel.AccessibleName=="Tutorial explanation");
                bool advanced = One<Button>(form,button=>button.AccessibleName=="Advanced tab").AccessibleDescription.StartsWith("Selected.");
                if(advanced != (step >= 8 && step <= 11) || One<DisplayPreview>(form,preview=>preview.Name=="DiagnosticPreview").Visible != (step == 11))
                    throw new Exception("Tutorial did not reveal the expected dashboard section at step "+(step+1));
                var highlight=(Rectangle)overlay.GetType().GetField("Highlight",System.Reflection.BindingFlags.Instance|System.Reflection.BindingFlags.NonPublic).GetValue(overlay);
                var snapshot=(Bitmap)overlay.GetType().GetField("Snapshot",System.Reflection.BindingFlags.Instance|System.Reflection.BindingFlags.NonPublic).GetValue(overlay);
                if(snapshot.GetPixel(0,0).ToArgb()!=form.BackColor.ToArgb())
                    throw new Exception("Tutorial snapshot included non-client window borders/title bar.");
                if(highlight.IsEmpty||!overlay.ClientRectangle.Contains(highlight)||highlight.IntersectsWith(card.Bounds))
                    throw new Exception("Tutorial target was not brought into view at step " + step + " at " + factor
                        + "x. Highlight=" + highlight + ", viewport=" + viewport.ClientSize
                        + ", scroll=" + viewport.AutoScrollPosition);
                if(!overlay.ClientRectangle.Contains(card.Bounds) || form.Bounds!=bounds || viewport.Enabled)
                    throw new Exception("Tutorial must fit and block underlying controls at "+factor+"x, step "+step+": "+card.Bounds+" / "+overlay.ClientRectangle);
                foreach(Control item in card.Controls) {
                    if(!card.ClientRectangle.Contains(item.Bounds)) throw new Exception("Tutorial child escaped its card.");
                    var label=item as Label;
                    if(label!=null) {
                        content.Append(label.Text).Append(' ');
                        var text=TextRenderer.MeasureText(label.Text,label.Font,new Size(label.Width,int.MaxValue),TextFormatFlags.WordBreak|TextFormatFlags.NoPrefix);
                        if(text.Height>label.Height) throw new Exception("Tutorial explanation is clipped.");
                    }
                }
                if(settings.Count!=before.Count || before.Any(pair=>!settings.ContainsKey(pair.Key)||settings[pair.Key]!=pair.Value))
                    throw new Exception("Tutorial navigation changed saved settings.");
                var back=One<Button>(card,button=>button.Text=="Back");
                var next=One<Button>(card,button=>button.Text==(step==steps-1?"Finish":"Next"));
                if(next.AccessibleName!=next.Text) throw new Exception("Tutorial final action must expose its visible Finish label.");
                var skip=One<Button>(card,button=>button.Text=="Skip tour");
                if(back.Enabled!=(step>0)||skip.Right>=back.Left||back.Right>=next.Left)
                    throw new Exception("Tutorial navigation buttons overlap or lose Back state.");
                if(step<steps-1) form.MoveDashboardTutorial(1);
            }
            foreach(string text in new[]{"Language","WoW client","Span WoW Now","/reload","Windows Display Settings","Mainhand",
                "/offhand guide","calibration","Test WoW Span","Restore Window","Workspace layout","Workspace profiles",
                "Auto-span WoW on launch","Display Diagnostics","replay the tour"})
                if(!content.ToString().Contains(text)) throw new Exception("Tutorial omitted a required action: "+text);
            form.MoveDashboardTutorial(-1);
            if(!One<DisplayPreview>(form,preview=>preview.Name=="DiagnosticPreview").Visible)
                throw new Exception("Back from Help must reopen Display Diagnostics.");
            form.EndDashboardTutorial(false);
            if(!viewport.Enabled||viewport.AutoScrollPosition!=savedScroll||form.Bounds!=bounds||
                settings.Count!=before.Count||before.Any(pair=>!settings.ContainsKey(pair.Key)||settings[pair.Key]!=pair.Value))
                throw new Exception("Tutorial cancel failed to restore the prior dashboard state.");
            form.StartDashboardTutorial();
            form.EndDashboardTutorial(true);
            if(CompanionForm.TutorialNeeded(settings)) throw new Exception("Skipping/finishing must suppress the next automatic tour.");
            form.SelectDashboardPage(true);
            var storeInfo = One<Label>(form, label => label.AccessibleName == "Store update check status");
            if (storeInfo.Visible) throw new Exception("Standalone dashboard shows Store status behind the workspace heading.");
            var picker = One<ComboBox>(form, combo => combo.AccessibleName == "WoW client");
            if (!picker.Parent.ClientRectangle.Contains(picker.Bounds))
                throw new Exception("Client selector border is clipped at " + factor + "x: " + picker.Bounds);
            form.StartDashboardTutorial();
            if(!Descendants(form).OfType<Panel>().Any(panel=>panel.AccessibleName=="Companion tutorial"))
                throw new Exception("Seen tutorial must remain replayable.");
            form.EndDashboardTutorial(false);
            if(!One<Button>(form,button=>button.AccessibleName=="Advanced tab").AccessibleDescription.StartsWith("Selected."))
                throw new Exception("Replayed tutorial failed to restore the previous Advanced page.");
            form.StartDashboardTutorial();
            for(int step=0;step<steps;step++)form.MoveDashboardTutorial(1);
            if(Descendants(form).OfType<Panel>().Any(panel=>panel.AccessibleName=="Companion tutorial"))
                throw new Exception("Finish did not close the tutorial.");
            form.Hide();
            settings.Clear();foreach(var pair in before)settings[pair.Key]=pair.Value;
        }

        private static void CheckHeaderBranding(CompanionForm form, float factor)
        {
            var version = One<Label>(form, label => label.AccessibleName == "Companion and detected addon versions");
            var tagline = One<Label>(form, label => label.AccessibleName == "Brand tagline");
            var title = One<Label>(tagline.Parent, label => label.Text == "OFFHAND");
            var subtitle = One<Label>(tagline.Parent, label => label.Text == "Multi-Monitor Companion for World of Warcraft");
            var website = One<Button>(tagline.Parent, button => button.Text == "Website");
            Rectangle stable = form.Bounds;
            foreach (AddonStatus status in new[] {
                new AddonStatus { Installed = true, Version = "2.1.5", ReleaseTag = "beta.28" },
                new AddonStatus { Installed = false },
                new AddonStatus { Installed = true, Version = "2.1.5 Pre-Release Beta 28 compatible development build" },
                null }) {
                form.UpdateClientStatus(status, status != null);
                LayoutAll(form);
                if (!version.Text.EndsWith("| Crafted by: N4UX") || !version.Text.Contains("| Addon: ") ||
                    version.Text != CompanionForm.HeaderVersionText(status, status != null))
                    throw new Exception("Header versions and creator credit did not follow addon detection.");
                if (title.Bottom > tagline.Top || tagline.Bottom > subtitle.Top || subtitle.Bottom > version.Top ||
                    version.Bottom >= website.Top || !tagline.Parent.ClientRectangle.Contains(version.Bounds) || form.Bounds != stable)
                    throw new Exception("Brand header rows overlap or resize the window at " + factor + "x: "
                        + title.Bounds + "/" + tagline.Bounds + "/" + subtitle.Bounds + "/" + version.Bounds + "/" + website.Bounds
                        + "; header=" + tagline.Parent.ClientRectangle + "; bounds=" + form.Bounds + "; expected=" + stable);
                var measured = TextRenderer.MeasureText(version.Text, version.Font, new Size(version.Width, int.MaxValue),
                    TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix);
                if (measured.Height > version.Height) throw new Exception("Detected addon version or credit is clipped.");
            }
            if (!version.Text.Contains("waiting for WoW") || version.Text.Contains("Beta 28"))
                throw new Exception("Stopped client retained stale detected addon metadata.");
            if (!CompanionForm.HeaderVersionText(new AddonStatus { Installed = true, Version = "2.1.5", ReleaseTag = "beta.28" }, true)
                .Contains("Addon: 2.1.5 Beta 28")) throw new Exception("Header lost the addon version or beta increment.");
        }

        private static void CheckWorkspaceLayoutCaption(CompanionForm form, Panel config, Panel advanced, Button workspaceLayout, float factor)
        {
            const System.Reflection.BindingFlags privateMembers = System.Reflection.BindingFlags.NonPublic;
            var settingsField = typeof(CompanionForm).GetField("appSettings", privateMembers | System.Reflection.BindingFlags.Static);
            var refresh = typeof(CompanionForm).GetMethod("UpdatePartialControls", privateMembers | System.Reflection.BindingFlags.Instance);
            var original = settingsField.GetValue(null);
            var settings = new Dictionary<string, string>();
            try
            {
                settingsField.SetValue(null, settings);
                form.ClientSize = new Size((int)(500 * factor), form.ClientSize.Height);
                LayoutAll(form);
                var standard = One<Button>(advanced, button => button.Text == "Use standard display layout");
                var savedBounds = form.Bounds;
                int standardHeight = config.Height;
                settings["AutoSpan"]="True";
                settings["WorkspaceProfiles"]= "preserve named plans";
                foreach (bool custom in new[] { false, true, false })
                {
                    settings["WorkspaceRegionsEnabled"] = custom.ToString();
                    refresh.Invoke(form, null);
                    LayoutAll(form);
                    string caption = custom ? "Workspace layout (custom)…" : "Workspace layout (standard)…";
                    var beforeDisclosure=new Dictionary<string,string>(settings);
                    form.SelectDashboardPage(true);
                    LayoutAll(form);
                    var textSize = TextRenderer.MeasureText(caption, workspaceLayout.Font);
                    if (workspaceLayout.Text != caption || workspaceLayout.AccessibleName != caption ||
                        textSize.Width + workspaceLayout.Padding.Horizontal + 8 > workspaceLayout.Width ||
                        textSize.Height + workspaceLayout.Padding.Vertical > workspaceLayout.Height ||
                        config.Height != standardHeight || standard.Enabled != custom
                        || One<Button>(form, button => button.AccessibleName == "Advanced tab").Text.Contains("Custom layout saved") != custom || form.Bounds != savedBounds)
                        throw new Exception("The custom state/reset action is wrong or clipped at " + factor + "x.");
                    form.SelectDashboardPage(false);
                    LayoutAll(form);
                    if (settings.Count!=beforeDisclosure.Count || beforeDisclosure.Any(pair=>!settings.ContainsKey(pair.Key)||settings[pair.Key]!=pair.Value))
                        throw new Exception("Opening/closing Advanced options changed the saved layout or auto-span preference.");
                    var tab = One<Button>(form, button => button.AccessibleName == "Advanced tab");
                    if (TextRenderer.MeasureText(tab.Text, tab.Font).Width + 8 > tab.Width)
                        throw new Exception("Shared custom-layout tab indication is clipped at " + factor + "x.");

                }
            }
            finally { settingsField.SetValue(null, original); }
        }

        private static void CheckHelpLayout(CompanionForm form, float factor)
        {
            foreach (bool troubleshooting in new[] { false, true })
            {
                using (var dialog = form.CreateHelpDialog(troubleshooting))
                {
                    dialog.CreateControl();
                    dialog.Scale(new SizeF(factor, factor));
                    dialog.Size = dialog.MinimumSize;
                    LayoutAll(dialog);
                    var guide = One<RichTextBox>(dialog, control => true);
                    if (!guide.Text.Contains(DisplayScaling.BlurrySpanRecovery) || !guide.Text.Contains("Fullscreen (Windowed)"))
                        throw new Exception("Both help views must explain fullscreen blur and the Windowed recovery steps.");
                    var close = One<Button>(dialog, button => button.Text == "Close");
                    if (!troubleshooting && !Descendants(dialog).OfType<Button>().Any(button=>button.Text=="Start Companion tutorial"))
                        throw new Exception("Help must offer tutorial replay.");
                    if (!troubleshooting && !Descendants(dialog).OfType<Button>().Any(button=>button.Text=="What's new"))
                        throw new Exception("Help must offer update-note replay.");
                    var heading = One<Label>(dialog, label => true);
                    Rectangle bounds = BoundsInside(guide, dialog);
                    if (!guide.ReadOnly || bounds.Top <= heading.Bottom || bounds.Bottom >= BoundsInside(close, dialog).Top ||
                        dialog.AcceptButton != close || dialog.CancelButton != close)
                        throw new Exception("Help text must scroll between its title and the pinned Close button.");
                    string section = troubleshooting ? "Color and HDR" : "First-time setup: use Companion only";
                    if (!guide.Text.StartsWith(section))
                        throw new Exception("Help must start with the relevant section.");
                    guide.Select(0, section.Length);
                    if (!guide.SelectionFont.Bold || guide.SelectionColor.ToArgb() == guide.ForeColor.ToArgb())
                        throw new Exception("Help section headings must stand out from the steps.");
                    guide.Select(section.Length + 1, 1);
                    if (guide.SelectionFont.Bold || guide.SelectionColor.ToArgb() != guide.ForeColor.ToArgb())
                        throw new Exception("Help body text must use the regular guide style.");
                    if (!troubleshooting)
                    {
                        foreach (string sectionText in new[] { "Keep span", "Undo", "Span displays", "Workspace layout",
                            "physical pixels", "Copy Display Diagnostics", "matching earlier Restore Window", "macOS and Linux",
                            "Offhand Discord", "title-bar X hides", "Exit Companion from the tray menu to stop monitoring",
                            "Measure a manually positioned window", "Auto-span can stay off", "/offhand wizard", "/offhand diag",
                            "Display Diagnostics", "Improved display alignment", "If a Forever span shrinks" })
                            if (!guide.Text.Contains(sectionText)) throw new Exception("Missing setup help: " + sectionText);
                        string[] orderedSections = { "First-time setup:", "click Reload UI", "Confirm & open map", "Confirm & set up HUD", "click Confirm and use this layout", "Adjust alignment and scale", "Calibration: finish", "After calibration:", "Optional: custom", "Recovery: choose", "Updates and support" };
                        int previous = -1;
                        foreach (string expected in orderedSections)
                        {
                            int position = guide.Text.IndexOf(expected, StringComparison.Ordinal);
                            if (position <= previous) throw new Exception("Help section missing or out of sequence: " + expected);
                            previous = position;
                        }
                        if (!guide.Text.Contains("Span WoW Now at the top") ||
                            !guide.Text.Contains("Load selected, then Save changes") || !guide.Text.Contains("Installed files do not confirm"))
                            throw new Exception("Help must match dashboard controls, calibration handoff and staged profile saving.");
                    }
                    foreach (Control button in Descendants(dialog).OfType<Button>())
                        if (!button.Parent.ClientRectangle.Contains(button.Bounds))
                            throw new Exception("Help footer button is clipped at " + factor + "x.");
                }
            }
            using (var dialog = form.CreateWhatsNewDialog()) {
                dialog.CreateControl(); dialog.Scale(new SizeF(factor, factor)); dialog.Size=dialog.MinimumSize;
                LayoutAll(dialog);
                var guide=One<RichTextBox>(dialog, control=>true);
                var close=One<Button>(dialog, button=>button.Text=="Got it");
                var heading=One<Label>(dialog, label=>true);
                if (!heading.Text.Contains(CompanionForm.BaseVersion) || !guide.Text.Contains("/offhand guide"))
                    throw new Exception("Update notes must explain how to start spanning.");
                string[] sections = { "WoW Forever", "New features", "Memory warnings", "Language", "Bug fixes" };
                if (guide.Text.Contains("Conquest of Azeroth")) throw new Exception("Release guide must keep the platform test-build notice separate from client support documentation.");
                int previousHeading = -1;
                foreach (string section in sections) {
                    int index = guide.Text.IndexOf(section, StringComparison.Ordinal);
                    if (index <= previousHeading) throw new Exception("Update notes missing section: " + section);
                    guide.Select(index, section.Length);
                    if (!guide.SelectionFont.Bold) throw new Exception("Update notes must distinguish the heading: " + section);
                    previousHeading = index;
                }
                if (!guide.ReadOnly || !guide.TabStop || dialog.ActiveControl != guide || !guide.WordWrap ||
                    guide.ScrollBars != RichTextBoxScrollBars.Vertical || string.IsNullOrEmpty(guide.AccessibleName))
                    throw new Exception("Update notes must allow keyboard reading and vertical scrolling on opening.");
                foreach (string action in new[] { "Setup opens first", "Swap screens", "high contrast", "Don't ask again", "pauses auto-span", "11 languages", "Exit and reopen", "Forever recovery", "backup" })
                    if (!guide.Text.Contains(action)) throw new Exception("Update notes missing the player action: " + action);
                if (BoundsInside(guide,dialog).Top<=heading.Bottom || BoundsInside(guide,dialog).Bottom>=BoundsInside(close,dialog).Top
                    || dialog.AcceptButton!=close || dialog.CancelButton!=close)
                    throw new Exception("Update notes must fit between title and pinned dismissal.");
                foreach (Button button in Descendants(dialog).OfType<Button>()) {
                    if (!button.Parent.ClientRectangle.Contains(button.Bounds)
                        || TextRenderer.MeasureText(button.Text,button.Font).Width+8>button.Width)
                        throw new Exception("Update-note buttons clipped at "+factor+"x.");
                }
            }
        }

        private static void CheckHostWorkingArea()
        {
            using (var form = new CompanionForm())
            {
                form.CreateControl();
                Rectangle host = Screen.PrimaryScreen.WorkingArea;
                form.FitDashboardToWorkingArea(host);
                LayoutAll(form);
                if (!host.Contains(form.Bounds))
                    throw new Exception("Native dashboard escaped the actual host work area: " + form.Bounds + ", host=" + host);
                var viewport = form.Controls.OfType<Panel>().Single(panel => panel.AutoScroll);
                var stack = viewport.Controls.OfType<TableLayoutPanel>().Single();
                var footer = form.Controls.OfType<TableLayoutPanel>().Single();
                if (viewport.Bottom > footer.Top || footer.Bottom > form.ClientSize.Height)
                    throw new Exception("Actual-host scrolling overlaps the native footer.");
                foreach (Control button in footer.Controls)
                    if (!footer.ClientRectangle.Contains(button.Bounds))
                        throw new Exception("Actual-host footer action is clipped: " + button.Text);
                if (stack.Bottom > viewport.ClientSize.Height - viewport.Padding.Bottom && !viewport.VerticalScroll.Visible)
                    throw new Exception("Actual-host overflow has no scrollbar.");
            }
        }

        private static void CheckSpanNotice()
        {
            if (!CompanionForm.ReloadLayoutInstruction.Contains("/reload only for a new, changed or unloaded layout"))
                throw new Exception("Span guidance must distinguish layout loading from an unchanged re-span.");
            using (var form = new CompanionForm())
            {
                form.Show();
                // Pumping messages below must not replace synthetic status and display
                // counts with the host's real topology. CheckIdlePolling exercises the timer.
                typeof(CompanionForm).GetMethod("SuspendUiPolling",
                    System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic).Invoke(form, null);
                LayoutAll(form);
                form.Height = form.MinimumSize.Height;
                var startup = form.Bounds;
                var roomyDesktop = new Rectangle(startup.Left, startup.Top, startup.Width, 1700);
                var status = One<Panel>(form, panel => panel.Controls.OfType<Label>().Any(label => label.Text == "SYSTEM STATUS"));
                var showStatus = One<Button>(status, button => button.Text == "Show");
                showStatus.PerformClick();
                form.UpdateClientStatus(new AddonStatus { Installed = true, Version = "2.1.5", ReleaseTag = "beta.36" }, true);
                form.ResizeDashboardToWorkingArea(roomyDesktop);
                if (form.Width != startup.Width || form.Height <= startup.Height || !roomyDesktop.Contains(form.Bounds))
                    throw new Exception("Setup must grow when the detected client adds status content.");
                var grown = form.Bounds;
                form.UpdateClientStatus(null, false);
                form.ResizeDashboardToWorkingArea(roomyDesktop);
                if (form.Height > grown.Height || form.Width != grown.Width || form.Left != grown.Left)
                    throw new Exception("Setup must refit vertically when WoW closes.");

                form.SelectDashboardPage(true);
                // Setup may already have reached the host's maximum track height.
                // Exercise Advanced growth from its own compact starting size.
                form.Height = form.MinimumSize.Height;
                var advancedStart = form.Bounds;
                form.SetLayoutNotice(123, string.Concat(Enumerable.Repeat("Review the display layout. ", 25)));
                form.ResizeDashboardToWorkingArea(roomyDesktop);
                LayoutAll(form);
                if (form.Height <= advancedStart.Height || !roomyDesktop.Contains(form.Bounds))
                    throw new Exception("Advanced must grow to fit its content within the working area.");
                form.SetLayoutNotice(123, "WoW did not keep the span. Restore Window, then reload and try again.", spanFailed: true);
                form.UpdateClientStatus(null, true);
                form.SelectDashboardPage(false);
                form.SelectDashboardPage(true);
                LayoutAll(form);
                var warning = One<Panel>(form, panel => panel.AccessibleName == "Span failure warning");
                var warningHeading = One<Label>(warning, label => label.AccessibleName == "Span failed");
                var message = One<Label>(warning, label => label.AccessibleName == "Layout notice instructions");
                var dismiss = One<Button>(warning, button => button.AccessibleName == "Dismiss span failure warning");
                if (!warning.Visible || warningHeading.Bottom > message.Top || message.Right >= dismiss.Left
                    || !warning.ClientRectangle.Contains(message.Bounds))
                    throw new Exception("The span failure warning must remain visible and fit across dashboard updates.");
                var guidance = (Panel)warning.Parent;
                var toggle = One<Button>(guidance, button => button.Text == "Hide");
                int expandedHeight = guidance.Height;
                toggle.PerformClick();
                form.SetLayoutNotice(123, CompanionForm.ReloadLayoutInstruction);
                form.SelectDashboardPage(false);
                if (toggle.Text != "Show" || warning.Visible || guidance.Height >= expandedHeight)
                    throw new Exception("A new notice or changing tabs reopened hidden span guidance.");
                using (var reopened = new CompanionForm())
                {
                    var body = One<Label>(reopened, label => label.AccessibleName == "Span guidance instructions");
                    if (!body.Parent.Controls.OfType<Button>().Any(button => button.Text == "Show"))
                        throw new Exception("A reopened dashboard lost its span guidance preference.");
                }
                toggle.PerformClick();
                if (!warning.Visible || toggle.Text != "Hide")
                    throw new Exception("Showing guidance must reveal the current notice.");
                if (warning.AccessibleName != "Layout reminder" || message.Text != CompanionForm.ReloadLayoutInstruction)
                    throw new Exception("A successful span must replace the warning with the normal reminder.");
                form.SetLayoutNotice(0, "");
                form.SelectDashboardPage(false);

                Application.DoEvents();
                form.EndDashboardTutorial(false);
                form.SetDashboardSectionExpanded(status, false, false);
                Application.DoEvents();
                // On short desktops both tabs can reach the same working-area limit.
                // Compare navigation against the fitted height of compact Setup.
                form.ResizeDashboardToWorkingArea(Screen.FromControl(form).WorkingArea);
                int setupHeight = form.Height;
                var activity = One<Panel>(form, panel => panel.Controls.OfType<Label>().Any(label => label.Text.Trim() == "ACTIVITY LOG"));
                form.SelectDashboardPage(true);
                form.SetDashboardSectionExpanded(activity, true, false);
                Application.DoEvents();
                int advancedHeight = form.Height;
                int dashboardWidth = form.Width;
                form.SelectDashboardPage(false);
                Application.DoEvents();
                if (form.Height != setupHeight || form.Width != dashboardWidth || advancedHeight < setupHeight)
                    throw new Exception("Switching from Advanced (" + advancedHeight + ") must fit Setup (" + setupHeight + "), got " + form.Size);
                form.SelectDashboardPage(true);
                Application.DoEvents();
                if (form.Height != advancedHeight)
                    throw new Exception("Returning to expanded Advanced must restore its content height.");
                form.SelectDashboardPage(false);
                form.SetDashboardSectionExpanded(status, false, true);
                form.SetDashboardSectionExpanded(guidance, false, false);
                CheckDisplayListHeight(form, One<Panel>(form, panel =>
                    panel.Controls.OfType<Label>().Any(label => label.Text == "CONFIGURATION")));
                form.Hide();
            }
            Console.WriteLine("PASS: dashboard grows in Setup and Advanced; span failure warning fits and survives status updates");
        }

        private static void CheckIdlePolling()
        {
            using (var form = new CompanionForm())
            {
                var flags = System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance;
                var type = typeof(CompanionForm);
                var timer = (Timer)type.GetField("monitorTimer", flags).GetValue(form);
                timer.Dispose();
                type.GetField("monitorTimer", flags).SetValue(form, null);
                form.ShowInTaskbar = false;
                form.Show();
                var diagnostics = (Panel)type.GetField("diagnosticsPanel", flags).GetValue(form);
                var scale = (Label)type.GetField("lblScaleInfo", flags).GetValue(form);
                var edges = (Label)type.GetField("lblDisplayAlignment", flags).GetValue(form);
                var preview = (Control)type.GetField("displayPreview", flags).GetValue(form);
                var refresh = type.GetMethod("RefreshColorStatus", flags);
                var game = new Rectangle(0, 0, 2560, 1440);
                var work = new Rectangle(-1440, -1114, 1440, 2560);
                var displays = new List<MonitorSelection.Display> {
                    new MonitorSelection.Display { Index = 0, DeviceName = "FixtureGame", Bounds = game, Primary = true },
                    new MonitorSelection.Display { Index = 1, DeviceName = "FixtureWork", Bounds = work }
                };
                var plan = new MonitorSelection.Plan { MainhandIndex = 0, WorkspaceIndex = 1, Indices = new[] {0, 1},
                    Bounds = Rectangle.Union(game, work), MainhandBounds = game, WorkspaceBounds = work };
                var client = new AddonStatus { Installed = true, WowDir = "_forever_", Version = "2.1.5", ReleaseTag = "beta.45" };
                Action poll = () => {
                    refresh.Invoke(form, new object[] { displays, plan, null });
                    form.UpdateClientStatus(client, true);
                    Application.DoEvents();
                };
                int layouts = 0, paints = 0, textChanges = 0, previewInvalidations = 0;
                foreach (Control control in Descendants(form))
                {
                    control.Layout += (s, e) => layouts++;
                    control.Paint += (s, e) => paints++;
                    if (control is Label) control.TextChanged += (s, e) => textChanges++;
                }
                preview.Invalidated += (s, e) => previewInvalidations++;
                bool quiet = true;
                foreach (bool custom in new[] {false,true})
                {
                    if (custom)
                        plan.Workspaces = new[] { new MonitorSelection.WorkspaceRegion { Id = "left", DisplayIndex = 1, Bounds = work } };
                    foreach (bool advanced in new[] {false,true})
                    {
                        form.SelectDashboardPage(advanced);
                        form.SetDashboardSectionExpanded(diagnostics, true, false);
                        poll();
                        Application.DoEvents();
                        layouts = paints = textChanges = previewInvalidations = 0;
                        for (int i = 0; i < 6; i++) poll();
                        Console.WriteLine("Idle {0} {1}: {2} layouts, {3} paints, {4} label changes, {5} preview invalidations in 6 polls.",
                            advanced ? "Advanced" : "Setup", custom ? "multi-region" : "standard",
                            layouts, paints, textChanges, previewInvalidations);
                        quiet &= layouts == 0 && textChanges == 0 && previewInvalidations == 0;
                    }
                }
                if (!quiet) throw new Exception("Unchanged display snapshots caused dashboard updates.");
                string detail = (string)type.GetField("colorDiagnostics", flags).GetValue(form);
                if (edges.Text.Length != 0 || scale.Text.Contains("pixel area")
                    || !detail.Contains("6 px apart") || !detail.Contains("pixel area"))
                    throw new Exception("Minor alignment and pixel details should be available in copied diagnostics only.");
                displays[1].Bounds = new Rectangle(-1440, 240, 1440, 2560);
                plan.Workspaces[0].Bounds = displays[1].Bounds;
                plan.Bounds = Rectangle.Union(game, displays[1].Bounds);
                layouts = paints = textChanges = previewInvalidations = 0;
                poll();
                if (!edges.Text.Contains("Windows Display Settings") || previewInvalidations == 0 || paints == 0)
                    throw new Exception("Changed geometry must refresh the preview and actionable guidance.");
                Console.WriteLine("Changed layout refreshed guidance and preview ({0} layouts, {1} paints).", layouts, paints);
                plan = null;
                client.Installed = false;
                client.SetupHint = "Install the addon for this test client.";
                poll();
                if (scale.Text.Length != 0 || edges.Text.Length != 0 ||
                    !Descendants(form).OfType<Label>().Any(label => label.Text == client.SetupHint))
                    throw new Exception("Losing the plan and addon must clear the display status and refresh client guidance.");
            }
        }

        private static void CheckDashboardTrayMenuDisposal()
        {
            using (var form = new CompanionForm())
            {
                var tray = (NotifyIcon)typeof(CompanionForm).GetField("trayIcon",
                    System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic).GetValue(form);
                ContextMenuStrip menu = tray.ContextMenuStrip;
                IntPtr popupWindow = menu.Handle;
                if (popupWindow == IntPtr.Zero) throw new Exception("The tray menu fixture requires a native handle.");
                form.Dispose();
                if (!menu.IsDisposed || menu.IsHandleCreated)
                    throw new Exception("The dashboard left its tray menu or its native window alive after disposal.");
            }
            Console.WriteLine("PASS: disposing the dashboard releases its tray menu and native window");
        }

        private static void CheckDisposedPolling()
        {
            const System.Reflection.BindingFlags flags = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;
            using (var form = new CompanionForm())
            {
                var timer = (Timer)typeof(CompanionForm).GetField("monitorTimer", flags).GetValue(form);
                var log = (RichTextBox)typeof(CompanionForm).GetField("logBox", flags).GetValue(form);
                if (!timer.Enabled || log.Handle == IntPtr.Zero) throw new Exception("Expected a running monitor and live log window.");
                form.Dispose();
                if (timer.Enabled || !log.IsDisposed) throw new Exception("Dashboard disposal left its monitor or log active.");
                typeof(CompanionForm).GetMethod("ResumeUiPolling", flags).Invoke(form, null);
                typeof(CompanionForm).GetMethod("OnTimerTick", flags).Invoke(form, null);
                typeof(CompanionForm).GetMethod("AddLog", flags).Invoke(form, new object[]{"late dashboard callback"});
                if (timer.Enabled || log.IsHandleCreated) throw new Exception("Late dashboard work reactivated a disposed control.");
            }
            Console.WriteLine("PASS: disposing an active dashboard stops polling and ignores late ticks, resume requests and Activity Log updates");
        }

        [STAThread]
        internal static int Main(string[] options)
        {
            Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException);
            Application.ThreadException += (sender, args) => {
                Console.Error.WriteLine(args.Exception);
                Environment.Exit(1);
            };
            try { Run(options); return 0; }
            catch (Exception ex) { Console.Error.WriteLine(ex); return 1; }
        }

        private static void Run(string[] options)
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            // Never inherit or write the owner's real dashboard preferences.
            string isolated = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "Offhand-layout-" + Guid.NewGuid().ToString("N") + ".ini");
            foreach (string field in new[] { "configPath", "publicConfigPath" })
                typeof(CompanionForm).GetField(field, System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static)
                    .SetValue(null, isolated);
            AppDomain.CurrentDomain.ProcessExit += (sender, args) => { if (System.IO.File.Exists(isolated)) System.IO.File.Delete(isolated); };
            CheckDashboardTrayMenuDisposal();
            CheckDisposedPolling();
            if (options.Length == 1 && options[0] == "--disposed-polling") return;
            if (options.Length == 1 && options[0] == "--idle-polling") { CheckIdlePolling(); return; }
            CheckSpanNotice();
            if (options.Length == 1 && options[0] == "--span-notice") return;
            CheckIdlePolling();
            CheckHostWorkingArea();
            CheckScale(1f);
            CheckScale(1.25f);
            CheckScale(1.5f);
            CheckScale(1.75f);
            CheckScale(2.0f);
            CheckScale(1.75f, true);
            foreach (float factor in new float[] { 1f, 1.25f, 1.5f, 2f })
            foreach (string mode in new string[] { "standard", "single", "secondary" })
            foreach (bool smallHost in new[] { false, true })
            using (var choice = new CustomRegionModeDialog(new Dictionary<string,string> {
                {"PartialSpanEnabled", mode == "single" ? "True" : "False"},
                {"SecondaryAreaEnabled", mode == "secondary" ? "true" : "False"}
            })) {
                choice.CreateControl(); choice.Scale(new SizeF(factor, factor));
                // Reproduce the hosted Windows runner's window-track limit on
                // larger developer desktops too, including scroll-to-last-row.
                if (smallHost) choice.Size = new Size(Math.Min(1044, choice.Width), Math.Min(788, choice.Height));
                LayoutAll(choice);
                if (choice.AcceptButton != (mode == "standard" ? choice.StandardButton : mode == "secondary" ? choice.SecondaryButton : choice.SingleButton))
                    throw new Exception("Layout chooser does not default to the saved custom mode.");
                if (choice.ActiveControl != choice.AcceptButton)
                    throw new Exception("Layout chooser focuses a different mode than its default Enter action.");
                if (!choice.StandardButton.Enabled || choice.EnableCustom.Checked != (mode != "standard") ||
                    choice.SecondaryButton.Enabled != (mode != "standard"))
                    throw new Exception("Standard must always be available; fresh custom choices must require opt-in.");
                if (BoundsInside(choice.StandardButton, choice).Top >= BoundsInside(choice.SingleButton, choice).Top)
                    throw new Exception("Standard layout must precede custom editor choices.");
                foreach (Control c in Descendants(choice).Where(c => c is Button || c is Label)) {
                    Rectangle bounds = BoundsInside(c, choice);
                    bool reachableByScroll = false;
                    for (Control ancestor = c.Parent; ancestor != choice; ancestor = ancestor.Parent)
                    {
                        var scroll = ancestor as ScrollableControl;
                        if (scroll != null && scroll.AutoScroll && scroll.VerticalScroll.Visible)
                        {
                            scroll.ScrollControlIntoView(c);
                            LayoutAll(scroll);
                            reachableByScroll = scroll.ClientRectangle.Contains(BoundsInside(c, scroll));
                            scroll.AutoScrollPosition = Point.Empty;
                            LayoutAll(scroll);
                        }
                    }
                    if (bounds.Left < 0 || bounds.Top < 0 || bounds.Right > choice.ClientSize.Width ||
                        (bounds.Bottom > choice.ClientSize.Height && !reachableByScroll))
                        throw new Exception("Layout chooser clipped at " + factor + "x: " + c.Text
                            + ", bounds=" + bounds + ", client=" + choice.ClientSize
                            + ", scroll=" + reachableByScroll + ", parent=" + c.Parent.Bounds);
                }
                string preview = Environment.GetEnvironmentVariable("OFFHAND_LAYOUT_PREVIEW");
                if (factor == 1f && mode == "secondary" && !string.IsNullOrEmpty(preview))
                    using (var bitmap = new Bitmap(choice.ClientSize.Width, choice.ClientSize.Height)) {
                        using (var graphics = Graphics.FromImage(bitmap)) graphics.Clear(choice.BackColor);
                        RenderChildren(choice, bitmap, Point.Empty);
                        bitmap.Save(preview + ".mode.png", System.Drawing.Imaging.ImageFormat.Png);
                    }
                // Exercise both explicit choices, including a change from the saved mode.
                bool secondary = mode != "secondary";
                choice.EnableCustom.Checked = true;
                typeof(Button).GetMethod("OnClick", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic)
                    .Invoke(secondary ? choice.SecondaryButton : choice.SingleButton, new object[] { EventArgs.Empty });
                if (choice.DialogResult != DialogResult.OK || choice.Secondary != secondary)
                    throw new Exception("Layout chooser returned the wrong editor selection.");
            }
            foreach (float factor in new float[] { 1f, 1.25f, 1.5f, 2f })
            using (var dialog = new PartialSpanDialog(new List<MonitorSelection.Display> {
                new MonitorSelection.Display {Index=0, DeviceName="fixture", StableId="fixture", Bounds=new Rectangle(0,0,5120,1440)}
            }, new Dictionary<string,string>()))
            {
                dialog.CreateControl(); dialog.Scale(new SizeF(factor, factor)); LayoutAll(dialog);
                var scroll = dialog.Controls.OfType<Panel>().Single(p => p.AutoScroll);
                foreach (Control c in new Control[] {dialog.DisplaySelector, dialog.OccupiedWidth, dialog.WorkspaceWidth,
                    Descendants(dialog).OfType<Button>().Single(b => b.Text == "Select area on monitor...")}) {
                    Rectangle b = BoundsInside(c, scroll);
                    if (b.Left < 0 || b.Right > scroll.ClientSize.Width)
                        throw new Exception("Custom region control clipped at " + factor + "x: " + b);
                }
                if (dialog.Settings != null) throw new Exception("Opening editor must not commit settings.");
                string preview = Environment.GetEnvironmentVariable("OFFHAND_LAYOUT_PREVIEW");
                if (factor == 1f && !string.IsNullOrEmpty(preview))
                    using (var bitmap = new Bitmap(dialog.ClientSize.Width, dialog.ClientSize.Height)) {
                        using (var graphics = Graphics.FromImage(bitmap)) graphics.Clear(dialog.BackColor);
                        RenderChildren(dialog, bitmap, Point.Empty);
                        bitmap.Save(preview + ".custom.png", System.Drawing.Imaging.ImageFormat.Png);
                    }
            }
            foreach (Keys finish in new Keys[] { Keys.Enter, Keys.Escape })
            using (var overlay = new PartialRegionOverlay(new Rectangle(-2560,0,2560,1440),
                new PartialRegionSelection(2560,1920,640,false,false))) {
                var keyHandler = typeof(PartialRegionOverlay).GetMethod("ProcessCmdKey",
                    System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
                var message = new Message();
                keyHandler.Invoke(overlay, new object[] {message, Keys.Right});
                if (!overlay.Selection.OccupiedRight) throw new Exception("Overlay Right key did not select right monitor edge.");
                keyHandler.Invoke(overlay, new object[] {message, Keys.Left});
                if (overlay.Selection.OccupiedRight) throw new Exception("Overlay Left key did not select left monitor edge.");
                keyHandler.Invoke(overlay, new object[] {message, finish});
                if (overlay.DialogResult != (finish == Keys.Enter ? DialogResult.OK : DialogResult.Cancel))
                    throw new Exception("Overlay keyboard completion depends on focused button.");
            }
            foreach(float factor in new float[] {1f,1.25f,1.5f,2f})
            using(var dialog=new SecondaryAreaDialog(new List<MonitorSelection.Display> {
                new MonitorSelection.Display {Index=0,StableId="game",DeviceName="game",Bounds=new Rectangle(0,0,2560,1440)},
                new MonitorSelection.Display {Index=1,StableId="work",DeviceName="work",Bounds=new Rectangle(-1440,-1114,1440,2560)}
            },new Dictionary<string,string>())) {
                dialog.CreateControl();dialog.Scale(new SizeF(factor,factor));LayoutAll(dialog);
                var scroll=dialog.Controls.OfType<Panel>().Single(p=>p.AutoScroll);
                foreach(Control c in Descendants(dialog).Where(c=>c is NumericUpDown || c is ComboBox || c is CheckBox || (c is Button && c.Text.StartsWith("Select workspace")))) {
                    Rectangle b=BoundsInside(c,scroll);
                    if(b.Left<0||b.Right>scroll.ClientSize.Width)throw new Exception("Secondary area editor clipped at "+factor+"x: "+c.Text);
                }
                if(dialog.Settings!=null)throw new Exception("Opening secondary editor committed settings.");
                string preview=Environment.GetEnvironmentVariable("OFFHAND_LAYOUT_PREVIEW");
                if(factor==1f&&!string.IsNullOrEmpty(preview))using(var bitmap=new Bitmap(dialog.ClientSize.Width,dialog.ClientSize.Height)) {
                    using(var graphics=Graphics.FromImage(bitmap))graphics.Clear(dialog.BackColor);
                    RenderChildren(dialog,bitmap,Point.Empty);bitmap.Save(preview+".secondary.png",System.Drawing.Imaging.ImageFormat.Png);
                }
            }
            foreach(Keys finish in new Keys[] {Keys.Enter,Keys.Escape})
            using(var overlay=new WorkspaceAreaOverlay(new Rectangle(-1440,-1114,1440,2560),
                new WorkspaceAreaSelection(new Size(1440,2560),new Rectangle(100,200,640,1440)))) {
                var handler=typeof(WorkspaceAreaOverlay).GetMethod("ProcessCmdKey",System.Reflection.BindingFlags.Instance|System.Reflection.BindingFlags.NonPublic);
                handler.Invoke(overlay,new object[] {new Message(),Keys.Right});handler.Invoke(overlay,new object[] {new Message(),Keys.Down});
                if(overlay.Selection.Area.Location!=new Point(110,210))throw new Exception("Secondary overlay arrow movement failed.");
                handler.Invoke(overlay,new object[] {new Message(),finish});
                if(overlay.DialogResult!=(finish==Keys.Enter?DialogResult.OK:DialogResult.Cancel))throw new Exception("Secondary overlay keyboard completion failed.");
            }
            Console.WriteLine("PASS: dashboard alignment, status and working-area fit at 100%, 125%, 150%, 175%, and 200% scaling");
        }
    }
}
