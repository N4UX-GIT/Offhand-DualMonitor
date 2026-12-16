using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace Offhand.Companion
{
    internal static class SpanRollbackTest
    {
        private static int assertions;
        [DllImport("gdi32.dll")] private static extern bool EqualRgn(IntPtr a, IntPtr b);
        private static void Check(bool value, string message)
        { assertions++; if (!value) throw new Exception(message); }

        private static IntPtr Shape()
        {
            IntPtr a = NativeMethods.CreateRectRgn(0, 0, 80, 120);
            IntPtr b = NativeMethods.CreateRectRgn(80, 60, 180, 120);
            try { Check(NativeMethods.CombineRgn(a, a, b, 2) != 0, "synthetic L region"); }
            finally { NativeMethods.DeleteObject(b); }
            return a;
        }

        private static void Verify(IntPtr handle, NativeMethods.RECT bounds, int style, IntPtr expected)
        {
            NativeMethods.RECT actual;
            Check(NativeMethods.GetWindowRect(handle, out actual)
                && actual.Left == bounds.Left && actual.Top == bounds.Top
                && actual.Width == bounds.Width && actual.Height == bounds.Height,
                "exact prior outer bounds: actual " + actual.Left + "," + actual.Top + " " + actual.Width + "x" + actual.Height
                + " expected " + bounds.Left + "," + bounds.Top + " " + bounds.Width + "x" + bounds.Height);
            Check(NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE) == style, "prior style");
            Check(!NativeMethods.IsWindowVisible(handle), "synthetic window remains hidden");
            IntPtr read = NativeMethods.CreateRectRgn(0,0,0,0);
            try
            {
                int type = NativeMethods.GetWindowRgn(handle, read);
                Check(expected == IntPtr.Zero ? type == 0 : type != 0 && EqualRgn(read, expected),
                    "exact prior region, including holes or absence");
            }
            finally { NativeMethods.DeleteObject(read); }
        }

        private static void CheckCustomRollback(string root)
        {
            string core = Path.Combine(root, "Interface", "AddOns", "Offhand", "Core");
            Directory.CreateDirectory(core);
            string path = Path.Combine(core, "CompanionTopology.lua");
            foreach (Point origin in new Point[] { Point.Empty, new Point(-5120, -1440) })
            foreach (string edge in new string[] { "LEFT", "RIGHT" })
            foreach (string side in new string[] { "LEFT", "RIGHT" })
            foreach (bool secondary in new bool[] {false,true})
            for (int clipped = 0; clipped < 2; clipped++)
            for (int stage = 0; stage < 5; stage++)
            // The topology is synthetic and can be wider than the host monitor.
            // A default WinForms maximum inherits Windows' local tracking limit,
            // which would clamp the fixture before rollback can be exercised.
            // Keep exact readback assertions and explicitly permit this test size.
            using (var window = new Form { MaximumSize = new Size(16384, 16384) })
            {
                var displays = new List<MonitorSelection.Display> {
                    new MonitorSelection.Display { Index=0, StableId="custom", DeviceName="custom",
                        Bounds=new Rectangle(origin, new Size(2560,1440)), Primary=true }
                };
                var settings = new Dictionary<string,string> {
                    {"DisplayIdentityVersion","1"}, {"MonitorIdentities","custom"}, {"MainhandIdentity","custom"},
                    {"PartialSpanEnabled","True"}, {"PartialDisplayIdentity","custom"},
                    {"PartialMonitorWidth","2560"}, {"PartialMonitorHeight","1440"},
                    {"PartialWidth","1920"}, {"PartialWorkspaceWidth","640"},
                    {"PartialEdge",edge}, {"PartialGameSide",side}
                };
                if(secondary) {
                    displays.Add(new MonitorSelection.Display {Index=1,StableId="secondary",DeviceName="secondary",
                        Bounds=new Rectangle(origin.X-1440,origin.Y-1114,1440,2560)});
                    settings["PartialSpanEnabled"]="False";settings["SecondaryAreaEnabled"]="True";
                    settings["MonitorIdentities"]="custom|secondary";settings["SecondaryAreaIdentity"]="secondary";
                    settings["SecondaryMonitorWidth"]="1440";settings["SecondaryMonitorHeight"]="2560";
                    settings["SecondaryAreaX"]="800";settings["SecondaryAreaY"]="1114";
                    settings["SecondaryAreaWidth"]="640";settings["SecondaryAreaHeight"]="1440";
                }
                var plan = MonitorSelection.CreatePlan(settings, displays);
                IntPtr handle = window.Handle;
                IntPtr expected = clipped == 1 ? Shape() : IntPtr.Zero;
                try {
                    if (clipped == 1) Check(NativeMethods.SetWindowRgn(handle, Shape(), false) != 0, "custom prior clipping");
                    NativeMethods.RECT prior;
                    Check(NativeMethods.GetWindowRect(handle, out prior), "custom prior bounds");
                    int style = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE);
                    byte[] original = new byte[] { 255,254,0,16,200 };
                    File.WriteAllBytes(path, original);
                    using (var rollback = new SpanRollback(path, handle)) {
                        string message; byte[] written;
                        Check(CompanionTopologyBridge.TryWrite(root, plan, displays, out message, out written), "custom production topology write: " + message);
                        rollback.TopologyWritten(written);
                        if (stage > 0) {
                            rollback.WindowChanged = true;
                            NativeMethods.SetWindowLong(handle, NativeMethods.GWL_STYLE, style & ~(NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME));
                        }
                        if (stage > 1) {
                            IntPtr region = SpanClipRegion.Create(plan, plan.Bounds);
                            if (NativeMethods.SetWindowRgn(handle, region, false) == 0) {
                                NativeMethods.DeleteObject(region);
                                throw new Exception("Could not install production custom clipping.");
                            }
                        }
                        if (stage > 2)
                            Check(NativeMethods.SetWindowPos(handle, IntPtr.Zero, plan.Bounds.X, plan.Bounds.Y,
                                plan.Bounds.Width, plan.Bounds.Height, 0x0034), "custom native resize");
                        if (stage > 3) {
                            NativeMethods.RECT actual;
                            Check(NativeMethods.GetWindowRect(handle, out actual) && actual.Left == plan.Bounds.X
                                && actual.Top == plan.Bounds.Y && actual.Width == plan.Bounds.Width
                                && actual.Height == plan.Bounds.Height, "custom applied bounds before verification failure: "
                                + actual.Left + "," + actual.Top + " " + actual.Width + "x" + actual.Height + " expected " + plan.Bounds);
                        }
                        // Fail at file, style, clipping, bounds or readback verification.
                        Check(rollback.Rollback() == null, "custom rollback after stage " + stage);
                        Check(rollback.Rollback() == null, "custom rollback remains idempotent");
                    }
                    Check(SpanRollback.SameBytes(File.ReadAllBytes(path), original), "custom raw topology bytes restored");
                    Verify(handle, prior, style, expected);
                } finally { if (expected != IntPtr.Zero) NativeMethods.DeleteObject(expected); }
            }
            Console.WriteLine("PASS: 160 single/secondary custom native rollback cases, both origins, prior clipping or none, five failure stages");
        }

        private static void CheckCustomDpiResize()
        {
            var requested = new Rectangle(-2160, -611, 4720, 2069);
            var plan = new MonitorSelection.Plan {
                Bounds = requested, MainhandBounds = new Rectangle(0, 0, 2560, 1440),
                WorkspaceBounds = new Rectangle(-2160, -611, 2160, 2069),
            };
            var observed = new ClassicGraphicsRecovery.Observation {
                Bounds = new Rectangle(-2160, -611, 6660, 3104), Client = new Size(6660, 3104),
                Region = new Rectangle(Point.Empty, requested.Size), Style = 0x140B0000, Usable = true,
            };
            Check(SpanDpiRetry.Matches(requested, observed, 96, 144), "150% custom span with capped width");
            Check(!SpanDpiRetry.Matches(requested, observed, 144, 144), "unchanged DPI does not trigger a retry");
            Check(!SpanDpiRetry.Matches(requested, observed, 0, 144), "unavailable DPI does not trigger a retry");
            observed.Bounds.Offset(1, 0);
            Check(!SpanDpiRetry.Matches(requested, observed, 96, 144), "different origin does not trigger a retry");
            observed.Bounds.Offset(-1, 0);
            observed.Bounds.Height = 3000;
            observed.Client = observed.Bounds.Size;
            Check(!SpanDpiRetry.Matches(requested, observed, 96, 144), "height must match the measured DPI ratio");
            observed.Bounds.Height = 3104;
            observed.Client = observed.Bounds.Size;
            observed.Style |= NativeMethods.WS_THICKFRAME;
            Check(!SpanDpiRetry.Matches(requested, observed, 96, 144), "changed window style does not trigger a retry");
            observed.Style = 0x140B0000;
            observed.Region = Rectangle.Empty;
            Check(!SpanDpiRetry.Matches(requested, observed, 96, 144), "missing clipping does not trigger a retry");
            observed.Region = new Rectangle(Point.Empty, requested.Size);
            Check(!SpanDpiRetry.IsExact(requested, observed, 0x140B0000), "oversized retry cannot commit");
            observed.Bounds = requested;
            Check(!SpanDpiRetry.IsExact(requested, observed, 0x140B0000),
                "exact window with an oversized client cannot commit");
            observed.Client = requested.Size;
            Check(SpanDpiRetry.IsExact(requested, observed, 0x140B0000),
                "exact window, client and region can commit");

            // A span that lands mostly on a lower-scale monitor shrinks instead of growing.
            var shrunk = new ClassicGraphicsRecovery.Observation {
                Bounds = new Rectangle(-2160, -611, 3147, 1379), Client = new Size(3147, 1379),
                Region = new Rectangle(Point.Empty, requested.Size), Style = 0x140B0000, Usable = true,
            };
            Check(SpanDpiRetry.Matches(requested, shrunk, 144, 96), "150% to 100% shrink triggers a retry");
            Check(!SpanDpiRetry.Matches(requested, shrunk, 96, 144), "a shrink does not match a scale increase");
            shrunk.Bounds.Width = 3000;
            shrunk.Client = shrunk.Bounds.Size;
            Check(!SpanDpiRetry.Matches(requested, shrunk, 144, 96), "a shrink cannot pass the scaled request");
            Check(!SpanDpiRetry.Matches(requested, observed, 144, 96), "an exact window is not a DPI shrink");

            // Every way of spanning gets the retry; only the graphics-recovery test candidate does not.
            Check(SpanDpiRetry.Allowed(false), "manual, automatic, standard, custom, remote and recovery spans retry");
            Check(!SpanDpiRetry.Allowed(true), "the graphics-recovery test candidate does not retry");
            Check(SpanDpiRetry.SameSession(false, RemoteDesktop.State.Local, false, true), "local span, same displays");
            Check(!SpanDpiRetry.SameSession(false, RemoteDesktop.State.Local, false, false), "local span, displays changed");
            Check(!SpanDpiRetry.SameSession(false, RemoteDesktop.State.Active, false, true), "local span, session went remote");
            Check(SpanDpiRetry.SameSession(true, RemoteDesktop.State.Active, true, true), "remote span, same connection");
            Check(!SpanDpiRetry.SameSession(true, RemoteDesktop.State.Active, false, true), "remote span, connection changed");
            Check(!SpanDpiRetry.SameSession(true, RemoteDesktop.State.Local, true, true), "remote span, session ended");

            using (var window = new Form())
            {
                IntPtr handle = window.Handle;
                Check(!SpanClipRegion.Matches(handle, plan, requested), "no clipping does not match");
                Check(NativeMethods.SetWindowRgn(handle, NativeMethods.CreateRectRgn(0, 0, 4720, 2069), false) != 0,
                    "install clipping with the same bounds but a different shape");
                Check(!SpanClipRegion.Matches(handle, plan, requested),
                    "matching clipping bounds alone cannot authorize a retry");
                Check(NativeMethods.SetWindowRgn(handle, SpanClipRegion.Create(plan, requested), false) != 0,
                    "install exact custom clipping");
                Check(SpanClipRegion.Matches(handle, plan, requested), "exact clipping shape matches");
            }
            Console.WriteLine("PASS: reported custom span DPI signature and exact native clipping verification");
        }

        private static void CheckRestoreDpiResize()
        {
            foreach (string scenario in new[] { "success", "same DPI", "unknown DPI", "different origin",
                "wrong size", "changed style", "clipped", "window changed", "retry rejected", "late DPI change" })
            using (var window = new NativeRestoreFixture())
            {
                IntPtr handle = window.Handle;
                NativeMethods.RECT before;
                Check(NativeMethods.GetWindowRect(handle, out before), "pre-restore DPI fixture bounds");
                int style = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE);
                int targetStyle = style | NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME;
                // Keep this replay inside small CI desktops and away from real
                // monitor seams. The 2/3 resize still includes fractional
                // rounding, just as the live 1920x968 -> 1280x645 case did.
                var target = new Rectangle(64, 48, 600, 448);
                var shrunk = new Size(400, 298);
                IntPtr clipping = Shape();
                try
                {
                    Check(NativeMethods.SetWindowRgn(handle, Shape(), false) != 0, "DPI fixture pre-restore clipping");
                    uint dpi = 144;
                    int retryCount = 0;
                    string failure = null;
                    bool retried = false;
                    uint flags = NativeMethods.SWP_NOZORDER | NativeMethods.SWP_NOACTIVATE | NativeMethods.SWP_FRAMECHANGED;
                    try
                    {
                        retried = WindowRestore.Apply(handle, target, targetStyle, stage =>
                        {
                            // Mimic WoW applying the suggested smaller rectangle
                            // during the first resize. The next call is real Win32.
                            if (stage == "bounds")
                            {
                                dpi = scenario == "same DPI" ? 144u : scenario == "unknown DPI" ? 0u : 96u;
                                Check(NativeMethods.SetWindowPos(handle, IntPtr.Zero,
                                    target.X + (scenario == "different origin" ? 1 : 0), target.Y, shrunk.Width,
                                    shrunk.Height + (scenario == "wrong size" ? 6 : 0), flags), "DPI fixture first shrink");
                                if (scenario == "changed style")
                                    NativeMethods.SetWindowLong(handle, NativeMethods.GWL_STYLE, style);
                                if (scenario == "clipped")
                                    Check(NativeMethods.SetWindowRgn(handle, Shape(), false) != 0, "DPI fixture retained clipping");
                            }
                            if (stage == "dpi-retry")
                            {
                                retryCount++;
                                if (scenario == "retry rejected")
                                    Check(NativeMethods.SetWindowPos(handle, IntPtr.Zero, target.X, target.Y,
                                        shrunk.Width, shrunk.Height, flags),
                                        "DPI fixture second shrink");
                                if (scenario == "late DPI change") dpi = 120;
                            }
                        }, _ => dpi, () => scenario != "window changed");
                    }
                    catch (IOException ex) { failure = ex.Message; }
                    bool succeeds = scenario == "success";
                    bool shouldRetry = succeeds || scenario == "retry rejected" || scenario == "late DPI change";
                    Check(retryCount == (shouldRetry ? 1 : 0), "bound restore DPI retry: " + scenario + " " + failure);
                    Check(retried == succeeds, "expected DPI restore outcome: " + scenario + " " + failure);
                    if (succeeds)
                    {
                        var restored = new NativeMethods.RECT { Left = target.Left, Top = target.Top,
                            Right = target.Right, Bottom = target.Bottom };
                        Verify(handle, restored, targetStyle, IntPtr.Zero);
                    }
                    else
                    {
                        Check(failure != null && failure.Contains("Window DPI before/after")
                            && (!shouldRetry || failure.Contains("DPI retry observed")),
                            "restore error retains actionable readback: " + scenario);
                        Verify(handle, before, style, clipping);
                    }
                }
                finally { NativeMethods.DeleteObject(clipping); }
            }
            Console.WriteLine("PASS: reverse-DPI Restore retries once, verifies exact normal size or restores prior span");
        }

        private sealed class NativeRestoreFixture : NativeWindow, IDisposable
        {
            internal NativeRestoreFixture()
            {
                // A Form can reapply its managed clipping after a native resize.
                // A hidden top-level native window keeps this a Win32-only replay.
                CreateHandle(new CreateParams { X = 80, Y = 64, Width = 540, Height = 420 });
            }

            public void Dispose()
            {
                DestroyHandle();
            }
        }

        [STAThread]
        private static void CheckStandardRespanRollback(string root)
        {
            string path = Path.Combine(root, "standard-respan.lua");
            byte[] original = { 7, 10, 12 };
            byte[] written = { 14, 15 };
            File.WriteAllBytes(path, original);
            using (var window = new Form { StartPosition = FormStartPosition.Manual, Bounds = new Rectangle(210, 110, 650, 450) })
            {
                IntPtr handle = window.Handle;
                using (var rollback = new SpanRollback(path, handle))
                {
                    Check(rollback.IsRestoredNormalWindow(), "capture an unclipped single-screen window");
                    int borders = NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME;
                    int originalStyle = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE);
                    var span = new Rectangle(50, 50, 1150, 800);
                    IntPtr clip = Shape();
                    try
                    {
                        // Model a span that succeeds and then shrinks at the span origin.
                        File.WriteAllBytes(path, written);
                        rollback.TopologyWritten(written);
                        rollback.WindowChanged = true;
                        NativeMethods.SetWindowLong(handle, NativeMethods.GWL_STYLE, originalStyle & ~borders);
                        Check(NativeMethods.SetWindowPos(handle, IntPtr.Zero, span.X, span.Y, span.Width, span.Height, 0x0034), "apply the spanned bounds");
                        Check(NativeMethods.SetWindowRgn(handle, clip, false) != 0, "apply the span clip");
                        clip = IntPtr.Zero;
                        NativeMethods.SetWindowLong(handle, NativeMethods.GWL_STYLE, originalStyle);
                        Check(NativeMethods.SetWindowPos(handle, IntPtr.Zero, span.X, span.Y, 600, 400, 0x0034), "shrink the window in place while leaving the clip");
                        Check(!rollback.IsRestoredNormalWindow(), "the shrunken window is still clipped and misplaced");
                        Check(rollback.Rollback() == null, "revert the delayed failure");
                        Check(rollback.IsRestoredNormalWindow(), "restore the prior position, size and unclipped borders");
                        Check(SpanRollback.SameBytes(File.ReadAllBytes(path), original), "restore the previous topology");
                    }
                    finally { if (clip != IntPtr.Zero) NativeMethods.DeleteObject(clip); }
                }
            }
        }

        private static void DialogKey(Form dialog, Keys key)
        {
            var method = typeof(Form).GetMethod("ProcessDialogKey",
                System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
            Check((bool)method.Invoke(dialog, new object[] { key }), "trial handles " + key);
        }

        private static Button OtherAction(Form dialog)
        {
            var dismiss = (Button)dialog.CancelButton;
            foreach (Control control in dismiss.Parent.Controls)
                if (control != dismiss && control is Button) return (Button)control;
            throw new Exception("Missing explicit proceed action.");
        }

        private static void CheckSpanPreflight(string root)
        {
            var settings = new Dictionary<string, string> { { "AutoSpan", "True" } };
            Check(SpanPreflight.BeforeSpan(settings, true, false) == SpanPreflight.Readiness.Confirm, "first manual span asks");
            Check(SpanPreflight.BeforeSpan(settings, false, false) == SpanPreflight.Readiness.WaitForUser, "auto launch waits without a modal");
            Check(SpanPreflight.BeforeSpan(settings, false, true) == SpanPreflight.Readiness.Proceed, "owned graphics recovery can continue");
            settings[SpanPreflight.Setting] = "invalid";
            Check(SpanPreflight.Ask(settings), "corrupt preference asks");
            settings[SpanPreflight.Setting] = "False";
            string path = Path.Combine(root, "span-prompt.ini");
            PreferenceFile.Write(path, settings);
            settings = PreferenceFile.Read(path);
            Check(SpanPreflight.BeforeSpan(settings, false, false) == SpanPreflight.Readiness.Proceed
                && SpanPreflight.BeforeSpan(settings, true, false) == SpanPreflight.Readiness.Proceed, "opt-out survives restart");
            settings[SpanPreflight.Setting] = "True";
            PreferenceFile.Write(path, settings);
            Check(SpanPreflight.Ask(PreferenceFile.Read(path)), "tray preference restored");

            const ulong gib = 262144;
            Check(SpanPreflight.Classify(0, 0, 0) == SpanPreflight.Pressure.Unknown, "unavailable counters");
            Check(SpanPreflight.Classify(9, 8, 4096) == SpanPreflight.Pressure.Critical, "no underflow at limit");
            Check(SpanPreflight.Classify(6*gib+1, 8*gib, 4096) == SpanPreflight.Pressure.Critical, "below 2 GiB");
            Check(SpanPreflight.Classify(6*gib, 8*gib, 4096) == SpanPreflight.Pressure.Low, "2 GiB");
            Check(SpanPreflight.Classify(4*gib, 8*gib, 4096) == SpanPreflight.Pressure.Normal, "4 GiB");
            Check(SpanPreflight.Read() != SpanPreflight.Pressure.Unknown, "Windows system commit query");
            foreach (SpanPreflight.Pressure pressure in Enum.GetValues(typeof(SpanPreflight.Pressure)))
            {
                int prompts = 0;
                Func<SpanPreflight.Pressure, DialogResult> cancel = p => { prompts++; return DialogResult.Cancel; };
                Check(SpanPreflight.AllowMemory(false, () => pressure, cancel) == (pressure != SpanPreflight.Pressure.Critical)
                    && prompts == 0, "silent automatic memory guard " + pressure);
                Check(SpanPreflight.AllowMemory(true, () => pressure, cancel) == !SpanPreflight.Warn(pressure)
                    && prompts == (SpanPreflight.Warn(pressure) ? 1 : 0), "manual warning " + pressure);
            }
            int reads = 0;
            Check(!SpanPreflight.AllowMemory(true,
                () => ++reads == 1 ? SpanPreflight.Pressure.Critical : SpanPreflight.Pressure.Normal,
                p => p == SpanPreflight.Pressure.Critical ? DialogResult.Retry : DialogResult.Cancel)
                && reads == 2, "recheck still needs consent");
            Check(SpanPreflight.AllowMemory(true, () => SpanPreflight.Pressure.Critical, p => DialogResult.OK),
                "explicit override for one attempt");

            var target = new Rectangle(-1440, -1114, 4000, 2560);
            var window = new ClassicGraphicsRecovery.Observation { Usable = true, Bounds = target, Client = target.Size };
            var stability = new SpanStability();
            Check(!stability.Observe(0, true, window, target, true), "first readback is provisional");
            Check(!stability.Observe(2000, true, window, target, false), "wrong clip resets settling");
            Check(!stability.Observe(2250, true, window, target, true), "wait after a reset");
            Check(stability.Observe(4250, true, window, target, true), "stable geometry");
            window.Client = new Size(2560,1440);
            Check(!stability.Observe(4500, true, window, target, true), "late client shrink");
            window.Client = target.Size;
            window.Style = NativeMethods.WS_CAPTION;
            Check(!stability.Observe(6750, true, window, target, true), "unexpected borders");
        }

        private static void CheckReadyDialogs()
        {
            var client = new WoWClientWindow(123, 42, IntPtr.Zero, "World of Warcraft", "Wow");
            foreach (var action in new[] { "confirm", "remember", "cancel", "enter", "escape", "close" })
            using (var dialog = new SpanReadyDialog(client, action == "confirm"))
            {
                Check(dialog.AcceptButton == dialog.CancelButton && dialog.ActiveControl == dialog.CancelButton, "cancel is the default");
                CheckBox skip = null;
                foreach (Control item in dialog.Controls[0].Controls) if (item is CheckBox) skip = (CheckBox)item;
                Check(skip != null && !skip.Checked, "opt-out is explicit");
                dialog.Opacity = 0;
                dialog.Shown += (s, e) => dialog.BeginInvoke(new Action(() => {
                    skip.Checked = action != "confirm";
                    if (action == "close") dialog.Close();
                    else if (action == "escape") { OtherAction(dialog).Select(); DialogKey(dialog, Keys.Escape); }
                    else if (action == "enter") DialogKey(dialog, Keys.Enter);
                    else if (action == "cancel") dialog.CancelButton.PerformClick();
                    else OtherAction(dialog).PerformClick();
                }));
                Check(dialog.ShowDialog() == (action == "confirm" || action == "remember" ? DialogResult.OK : DialogResult.Cancel),
                    "readiness decision " + action);
                Check(dialog.SkipNextTime == (action == "remember"), "dismissals never suppress readiness " + action);
            }
            foreach (var pressure in new[] { SpanPreflight.Pressure.Low, SpanPreflight.Pressure.Critical, SpanPreflight.Pressure.Normal })
            using (var warning = new SpanMemoryDialog(pressure))
            {
                var row = ((Button)warning.CancelButton).Parent;
                Check(row.Controls.Count == 3 && warning.AcceptButton == warning.CancelButton, "warning has three choices and defaults to cancel");
                warning.Opacity = 0;
                warning.Shown += (s, e) => warning.BeginInvoke(new Action(() => ((Button)row.Controls[1]).PerformClick()));
                Check(warning.ShowDialog() == DialogResult.Retry, "check again returns to preflight");
            }
        }

        private static void CheckReview(MonitorSelection.Plan plan)
        {
            var current = new Size(1600, 1000);
            string detail = LayoutTrialReviewDialog.DescribeLayout(plan, current);
            Check(detail.Contains("Mainhand (game) on display 2") && detail.Contains("Offhand (panels) on display 1")
                && detail.Contains("1600 × 1000 now, 4000 × 1000 during the test"), "trial names the selected displays and window sizes");
            var custom = new MonitorSelection.Plan { MainhandIndex = 0, Bounds = plan.Bounds, Workspaces = new[] {
                new MonitorSelection.WorkspaceRegion { DisplayIndex = 2 }, new MonitorSelection.WorkspaceRegion { DisplayIndex = 2 },
                new MonitorSelection.WorkspaceRegion { DisplayIndex = 0 } } };
            Check(LayoutTrialReviewDialog.DescribeLayout(custom, Size.Empty).Contains("Offhand (panels) on displays 1, 3"),
                "review includes each workspace display once");
            var split = new MonitorSelection.Plan { MainhandIndex = 1, WorkspaceIndex = 1, SplitSingle = true, Bounds = plan.Bounds };
            string splitDetail = LayoutTrialReviewDialog.DescribeLayout(split, Size.Empty);
            Check(splitDetail.Contains("game) on display 2, right side") && splitDetail.Contains("panels) on display 2, left side"),
                "a single-screen test identifies both sides");

            foreach (string action in new[] { "start", "cancel", "enter", "escape", "close" })
            using (var dialog = new LayoutTrialReviewDialog(plan, current))
            {
                Button cancel = (Button)dialog.CancelButton, start = OtherAction(dialog);
                Check(dialog.ActiveControl == cancel && dialog.AcceptButton == cancel && cancel.Text == "&Cancel",
                    "review starts focused on Cancel");
                Check(start.Text == "&Start test" && start.TabIndex > cancel.TabIndex && !string.IsNullOrEmpty(start.AccessibleDescription),
                    "Start test is explicitly accessible");
                dialog.Opacity = 0;
                dialog.Shown += (s, e) => dialog.BeginInvoke(new Action(() => {
                    if (action == "start") start.PerformClick();
                    else if (action == "cancel") cancel.PerformClick();
                    else if (action == "close") dialog.Close();
                    else if (action == "enter") DialogKey(dialog, Keys.Enter);
                    else { start.Select(); DialogKey(dialog, Keys.Escape); }
                }));
                Check(dialog.ShowDialog() == (action == "start" ? DialogResult.OK : DialogResult.Cancel), "preflight decision " + action);
            }
        }

        private static void CheckLayoutTrials(string root)
        {
            var plan = new MonitorSelection.Plan {
                Bounds = new Rectangle(-2000, 300, 4000, 1000), MainhandBounds = new Rectangle(0, 300, 2000, 1000),
                WorkspaceBounds = new Rectangle(-2000, 300, 2000, 1000), Indices = new[] { 0, 1 }, MainhandIndex = 1
            };
            var displays = new List<MonitorSelection.Display> {
                new MonitorSelection.Display { Index = 0, DeviceName = "DISPLAY1", StableId = "first", Bounds = plan.WorkspaceBounds },
                new MonitorSelection.Display { Index = 1, DeviceName = "DISPLAY2", StableId = "second", Bounds = plan.MainhandBounds }
            };
            var prefs = Path.Combine(root, "trial-holds.ini");
            PreferenceFile.Write(prefs, new Dictionary<string, string> { { AutoSpanAttemptPolicy.TrialHoldKey(plan, displays), "True" } });
            var reloaded = PreferenceFile.Read(prefs);
            Check(reloaded.ContainsKey(AutoSpanAttemptPolicy.TrialHoldKey(plan, displays)), "unconfirmed arrangement remains held after relaunch");
            displays[0].StableId = "replacement";
            Check(!reloaded.ContainsKey(AutoSpanAttemptPolicy.TrialHoldKey(plan, displays)), "trial hold is specific to the display arrangement");
            string preview = MonitorSelection.CompareWindowPixels(plan, new Size(1600, 1000));
            Check(preview.Contains("4000 × 1000") && preview.Contains("2×")
                && preview.Contains(2400000.ToString("N0")) && preview.Contains("+150%"), "pixel cost uses actual rectangular client geometry");
            Check(MonitorSelection.CompareWindowPixels(plan, new Size(5000, 1000)).Contains("-20%"), "smaller trial reports a pixel saving");
            Check(MonitorSelection.CompareWindowPixels(plan, Size.Empty).Contains("unavailable"), "missing client size is explicit");
            CheckReview(plan);
            foreach (string action in new[] { "keep", "undo", "enter", "escape", "close", "timeout", "late keep", "disconnect", "exit", "externally edited" })
            using (var window = new Form())
            {
                string path = Path.Combine(root, "Interface", "AddOns", "Offhand", "Core", "CompanionTopology.lua");
                string coveragePath = Path.Combine(Path.GetDirectoryName(path), "CompanionWindowCoverage.lua");
                File.WriteAllText(coveragePath, WindowCoverageBridge.Marker + "\nOffhandCompanionWindowCoverage = nil\n");
                var coverage = new WindowCoverageBridge();
                byte[] original = { 1 }, external = { 3 };
                File.WriteAllBytes(path, original);
                window.Opacity = 0;
                window.ShowInTaskbar = false;
                window.Show();
                IntPtr handle = window.Handle;
                string priorClient = WindowCoverageBridge.ReadGeometry(handle, displays);
                Check(priorClient != null, "measure a real drawable client before " + action);
                coverage.Update(root, priorClient, 100);
                Check(File.ReadAllText(coveragePath).Contains(priorClient), "publish initial manual coverage " + action);
                NativeMethods.RECT prior;
                Check(NativeMethods.GetWindowRect(handle, out prior), "read test window " + action);
                using (var rollback = new SpanRollback(path, handle))
                {
                    Check(rollback.PrepareTopology(root, plan, displays, true) == null, "defer the addon handoff " + action);
                    Check(coverage.BeginSpanTest(), "withdraw owned manual measurement " + action);
                    rollback.WindowChanged = true;
                    Check(NativeMethods.SetWindowPos(handle, IntPtr.Zero, prior.Left + 20, prior.Top + 10, 420, 250, 0x0014),
                        "move test window for trial " + action);
                    string provisionalClient = WindowCoverageBridge.ReadGeometry(handle, displays);
                    Check(provisionalClient != null && provisionalClient != priorClient, "measure changed test window " + action);
                    coverage.Update(root, provisionalClient, 101);
                    Check(File.ReadAllText(coveragePath).Contains("Coverage = nil") && SpanRollback.SameBytes(File.ReadAllBytes(path), original),
                        "neither measurement nor addon topology records the provisional window " + action);
                    int undoCount = 0;
                    string failure = null;
                    var elapsed = TimeSpan.Zero;
                    bool connected = true;
                    using (var dialog = new LayoutTrialDialog(() => connected, () => elapsed,
                        reason => { undoCount++; failure = rollback.Rollback(); }))
                    {
                        dialog.Opacity = 0;
                        Check(dialog.AcceptButton == dialog.CancelButton, "default trial action is Undo");
                        dialog.Shown += (s, e) => dialog.BeginInvoke(new Action(() =>
                        {
                            if (action == "externally edited") File.WriteAllBytes(path, external);
                            if (action == "timeout" || action == "late keep") elapsed = TimeSpan.FromSeconds(LayoutTrialDialog.DurationSeconds);
                            if (action == "disconnect") connected = false;
                            if (action == "keep") OtherAction(dialog).PerformClick();
                            else if (action == "undo") ((Button)dialog.CancelButton).PerformClick();
                            else if (action == "enter") DialogKey(dialog, Keys.Enter);
                            else if (action == "escape") { OtherAction(dialog).Select(); DialogKey(dialog, Keys.Escape); }
                            else if (action == "close") dialog.Close();
                            else if (action == "exit" || action == "externally edited") dialog.Undo();
                            else dialog.CheckLayout(action != "timeout");
                        }));
                        bool kept = dialog.Confirm(null);
                        Check(kept == (action == "keep"), "keep decision " + action);
                        if (kept) { rollback.PublishTopology(root, plan, displays); rollback.Commit(); }
                    }
                    Check(undoCount == (action == "keep" ? 0 : 1), "single native decision " + action);
                    Check(failure == null, "report rollback outcome " + action);
                    Check(action == "keep" ? File.ReadAllText(path).Contains("physicalWidth = 4000")
                        : SpanRollback.SameBytes(File.ReadAllBytes(path), action == "externally edited" ? external : original),
                        "topology after " + action);
                    NativeMethods.RECT after;
                    Check(NativeMethods.GetWindowRect(handle, out after) && (action == "keep"
                        ? after.Width == 420 && after.Height == 250
                        : after.Left == prior.Left && after.Top == prior.Top && after.Width == prior.Width && after.Height == prior.Height),
                        "native bounds after " + action);
                    if (action == "exit") coverage.Stop();
                    coverage.EndSpanTest();
                    string settled = WindowCoverageBridge.ReadGeometry(handle, displays);
                    Check(settled == (action == "keep" ? provisionalClient : priorClient), "settled native drawable geometry " + action);
                    coverage.Update(root, settled, 102);
                    Check(File.ReadAllText(coveragePath).Contains(action == "exit" ? "Coverage = nil" : settled),
                        "next poll refreshes measured geometry unless monitoring has exited " + action);
                }
            }
        }

        // This mode never shows a form. The abrupt-exit child owns only a hidden synthetic HWND.
        private static void CheckSilentTrial(string root, string mode)
        {
            string core = Path.Combine(root, "Interface", "AddOns", "Offhand", "Core");
            Directory.CreateDirectory(core);
            string topology = Path.Combine(core, "CompanionTopology.lua");
            string prefs = Path.Combine(root, "trial.ini");
            var plan = new MonitorSelection.Plan { Indices = new[] { 0 }, SplitSingle = true, PartialSingle = true,
                GameOnLeft = true, Bounds = new Rectangle(0, 0, 900, 500), MainhandBounds = new Rectangle(0, 0, 600, 500),
                WorkspaceBounds = new Rectangle(600, 0, 300, 500) };
            var displays = new List<MonitorSelection.Display> { new MonitorSelection.Display { Index = 0,
                DeviceName = "SYNTHETIC", StableId = "lab", Bounds = plan.Bounds, WorkArea = plan.Bounds } };
            string hold = AutoSpanAttemptPolicy.TrialHoldKey(plan, displays);
            if (mode == "--reopen-trial")
            {
                var reopened = PreferenceFile.Read(prefs);
                Check(File.ReadAllText(topology).Contains("physicalWidth = 900") && !reopened.ContainsKey(hold)
                    && CustomAutoSpan.Refusal(true, false, false, reopened[CustomAutoSpan.SettingKey],
                        CustomAutoSpan.Fingerprint(plan, displays)) == null, "new process accepts the kept layout");
                return;
            }
            if (mode == "--abrupt-trial")
            {
                using (var fixture = new Form())
                using (var trial = new SpanRollback(topology, fixture.Handle))
                {
                    Check(trial.PrepareTopology(root, plan, displays, true) == null, "preview does not publish topology");
                    trial.WindowChanged = true;
                    Check(NativeMethods.SetWindowPos(fixture.Handle, IntPtr.Zero, 12, 20, 400, 270, 0x0014), "hidden preview move");
                    Check(!NativeMethods.IsWindowVisible(fixture.Handle), "crash fixture remains hidden");
                    Environment.Exit(0);
                }
            }
            byte[] original = { 0, 255, 4 }, external = { 7, 8 };
            File.WriteAllBytes(topology, original);
            var settings = new Dictionary<string,string> { { hold, "True" }, { "Other", "retained" } };
            PreferenceFile.Write(prefs, settings);
            var start = new System.Diagnostics.ProcessStartInfo(System.Reflection.Assembly.GetExecutingAssembly().Location,
                "--abrupt-trial \"" + root + "\"") { UseShellExecute = false, CreateNoWindow = true };
            using (var child = System.Diagnostics.Process.Start(start))
            {
                Check(child.WaitForExit(10000) && child.ExitCode == 0, "isolated trial child stopped before confirmation");
            }
            Check(SpanRollback.SameBytes(File.ReadAllBytes(topology), original) && PreferenceFile.Read(prefs).ContainsKey(hold),
                "unconfirmed topology and auto-span hold survive abrupt process termination");

            using (var fixture = new Form())
            {
                IntPtr handle = fixture.Handle;
                Check(!NativeMethods.IsWindowVisible(handle), "native fixture starts hidden");
                using (var trial = new SpanRollback(topology, handle))
                {
                    trial.PrepareTopology(root, plan, displays, true);
                    var elapsed = TimeSpan.Zero;
                    using (var dialog = new LayoutTrialDialog(() => true, () => elapsed,
                        reason => { Check(trial.Rollback() == null, "timeout rolls back"); }))
                    {
                        var undo = (Button)dialog.CancelButton;
                        Check(dialog.Text == "Test WoW Span" && undo.Text == "&Undo"
                            && dialog.AcceptButton == undo && dialog.ActiveControl == undo && undo.TabStop,
                            "Undo owns default focus, Enter and Escape");
                        Button keep = null;
                        foreach (Control item in undo.Parent.Controls) if (item != undo) keep = item as Button;
                        Check(keep != null && keep.TabStop && keep.TabIndex > undo.TabIndex && keep.Text == "&Keep span",
                            "Keep follows Undo in tab order and has a keyboard mnemonic");
                        elapsed = TimeSpan.FromSeconds(LayoutTrialDialog.DurationSeconds - 0.5);
                        dialog.CheckLayout(false);
                        bool oneSecond = false;
                        foreach (Control child in undo.Parent.Parent.Controls)
                            if (child is Label && child.Text.Contains("1 second.")) oneSecond = true;
                        Check(oneSecond && dialog.DialogResult == DialogResult.None, "countdown stays readable until the deadline");
                        elapsed = TimeSpan.FromSeconds(LayoutTrialDialog.DurationSeconds);
                        dialog.CheckLayout(true);
                        Check(dialog.DialogResult == DialogResult.Cancel && !dialog.Visible, "Keep at the deadline is rejected without showing a window");
                    }
                    Check(SpanRollback.SameBytes(File.ReadAllBytes(topology), original), "ordinary cancellation leaves original file");
                }
                using (var trial = new SpanRollback(topology, handle))
                {
                    trial.PrepareTopology(root, plan, displays, true);
                    File.WriteAllBytes(topology, external);
                    bool refused = false;
                    try { trial.PublishTopology(root, plan, displays); }
                    catch (IOException ex) { refused = ex.Message.Contains("changed during"); }
                    Check(refused && trial.Rollback() == null && SpanRollback.SameBytes(File.ReadAllBytes(topology), external),
                        "Keep preserves a competing file edit");
                }
                using (var trial = new SpanRollback(topology, handle))
                {
                    trial.PrepareTopology(root, plan, displays, true);
                    trial.PublishTopology(root, plan, displays);
                    Check(File.ReadAllText(topology).Contains("physicalWidth = 900"), "accepted topology published");
                    trial.Commit();
                }
                Check(!NativeMethods.IsWindowVisible(handle), "all native checks remained hidden");
            }
            using (var locked = new FileStream(prefs, FileMode.Open, FileAccess.Read, FileShare.Read))
            {
                bool rejected = false;
                try { AutoSpanAttemptPolicy.SaveManualConfirmation(prefs, settings, plan, displays); }
                catch (IOException) { rejected = true; }
                Check(rejected && settings.ContainsKey(hold) && !settings.ContainsKey(CustomAutoSpan.SettingKey),
                    "failed Keep does not change in-memory auto-span permission");
            }
            Check(PreferenceFile.Read(prefs).ContainsKey(hold), "failed permission write preserves the prior on-disk hold");
            Check(AutoSpanAttemptPolicy.SaveManualConfirmation(prefs, settings, plan, displays), "retry saves custom Keep");
            var relaunched = PreferenceFile.Read(prefs);
            Check(!relaunched.ContainsKey(hold) && relaunched["Other"] == "retained" &&
                CustomAutoSpan.Refusal(true, false, false, relaunched[CustomAutoSpan.SettingKey],
                    CustomAutoSpan.Fingerprint(plan, displays)) == null, "relaunch accepts exactly the kept custom plan");
            Check(!AutoSpanAttemptPolicy.SaveManualConfirmation(prefs, relaunched, plan, displays), "repeated confirmation is idempotent");
            start.Arguments = "--reopen-trial \"" + root + "\"";
            using (var child = System.Diagnostics.Process.Start(start))
                Check(child.WaitForExit(10000) && child.ExitCode == 0, "fresh executable launch accepts Keep and published topology");

            // A CoA span may use a padded game window after the desk layout has
            // been reviewed. Keep must clear the original hold for the next launch.
            relaunched[hold] = "True";
            plan.Bounds = CoACanvas.Fit(plan.Bounds, new Size(16, 9));
            Check(AutoSpanAttemptPolicy.TrialHoldKey(plan, displays) != hold, "aspect padding changes the applied fingerprint");
            AutoSpanAttemptPolicy.SaveManualConfirmation(prefs, relaunched, plan, displays, hold);
            var padded = PreferenceFile.Read(prefs);
            Check(!padded.ContainsKey(hold) && padded[CustomAutoSpan.SettingKey] == CustomAutoSpan.Fingerprint(plan, displays),
                "CoA Keep clears the reviewed arrangement's hold and remembers the padded layout");
        }

        public static void Main(string[] args)
        {
            if (args.Length == 2 && (args[0] == "--abrupt-trial" || args[0] == "--reopen-trial"))
            { CheckSilentTrial(args[1], args[0]); return; }
            Check(Marshal.SizeOf(typeof(NativeMethods.WINDOWPLACEMENT)) == 44, "Windows SDK placement ABI");
            CheckWindowedModeGuard();
            string root = Path.Combine(Path.GetTempPath(), "Offhand-span-rollback-" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(root);
            try
            {
                CheckSpanPreflight(root);
                CheckSilentTrial(root, null);
                if (args.Length == 1 && args[0] == "--trial-headless")
                {
                    Console.WriteLine("PASS: {0} hidden trial checks ({1} bit), including abrupt process exit and persisted Keep", assertions, IntPtr.Size * 8);
                    return;
                }
                // This fixture verifies that the native window is responsive.
                // Run it before the lengthy cases that do not pump UI messages.
                CheckRestoreDpiResize();
                CheckReadyDialogs();
                CheckWrathWindowPublication(root);
                CheckLayoutTrials(root);
                CheckStandardRespanRollback(root);
                CheckCustomRollback(root);
                CheckCustomRestore();
                CheckCustomDpiResize();
                for (int clipped = 0; clipped < 2; clipped++)
                for (int stage = 0; stage < 5; stage++)
                using (var window = new Form())
                {
                    IntPtr handle = window.Handle;
                    IntPtr expected = clipped == 1 ? Shape() : IntPtr.Zero;
                    if (clipped == 1) Check(NativeMethods.SetWindowRgn(handle, Shape(), false) != 0, "install prior clipping");
                    NativeMethods.RECT prior;
                    Check(NativeMethods.GetWindowRect(handle, out prior), "capture prior bounds");
                    int priorStyle = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE);
                    string path = Path.Combine(root, "topology.lua");
                    byte[] original = new byte[] { 255, 254, 0, 16, 200 };
                    byte[] written = new byte[] { 1, 2, 3 };
                    File.WriteAllBytes(path, original);
                    using (var rollback = new SpanRollback(path, handle))
                    {
                        try
                        {
                            File.WriteAllBytes(path, written); rollback.TopologyWritten(written);
                            if (stage == 0) throw new IOException("injected after file write");
                            rollback.WindowChanged = true;
                            NativeMethods.SetWindowLong(handle, NativeMethods.GWL_STYLE,
                                priorStyle & ~(NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME));
                            if (stage == 1) throw new IOException("injected after style");
                            Check(NativeMethods.SetWindowRgn(handle, NativeMethods.CreateRectRgn(0,0,400,300), false) != 0, "new region");
                            if (stage == 2) throw new IOException("injected after clipping");
                            Check(NativeMethods.SetWindowPos(handle, IntPtr.Zero, 100, 120, 400, 300, 0x0034), "new bounds");
                            if (stage == 3) throw new IOException("injected after resize");
                            throw new IOException("injected verification failure");
                        }
                        catch (IOException) { Check(rollback.Rollback() == null, "complete rollback after stage " + stage); }
                        Check(rollback.Rollback() == null, "rollback is idempotent");
                    }
                    Check(SpanRollback.SameBytes(File.ReadAllBytes(path), original), "restore raw bytes without decoding");
                    Verify(handle, prior, priorStyle, expected);
                    if (expected != IntPtr.Zero) NativeMethods.DeleteObject(expected);
                }

                // Exercise the same native restore transaction used by the UI,
                // including failure after clipping has already been removed.
                for (int clipped = 0; clipped < 2; clipped++)
                foreach (string stage in new string[] { "style", "clipping", "bounds", "verification" })
                using (var window = new Form())
                {
                    IntPtr handle = window.Handle;
                    int borderless = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE)
                        & ~(NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME);
                    NativeMethods.SetWindowLong(handle, NativeMethods.GWL_STYLE, borderless);
                    IntPtr expected = clipped == 1 ? Shape() : IntPtr.Zero;
                    if (clipped == 1) Check(NativeMethods.SetWindowRgn(handle, Shape(), false) != 0, "prior restore clipping");
                    NativeMethods.RECT prior;
                    Check(NativeMethods.GetWindowRect(handle, out prior), "prior restore bounds");
                    bool failed = false;
                    try
                    {
                        WindowRestore.Apply(handle, new Rectangle(100, 120, 400, 300),
                            borderless | NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME,
                            delegate(string current) { if (current == stage) throw new IOException("injected restore " + stage); });
                    }
                    catch (IOException ex) { failed = ex.Message == "injected restore " + stage; }
                    Check(failed, "original restore failure retained after " + stage);
                    Verify(handle, prior, borderless, expected);
                    if (expected != IntPtr.Zero) NativeMethods.DeleteObject(expected);
                }

                using (var window = new Form())
                {
                    IntPtr handle = window.Handle;
                    Check(NativeMethods.SetWindowRgn(handle, Shape(), false) != 0, "successful restore prior clipping");
                    int style = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE)
                        | NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME;
                    Rectangle target = new Rectangle(100, 120, 400, 300);
                    WindowRestore.Apply(handle, target, style | NativeMethods.WS_MINIMIZE | NativeMethods.WS_MAXIMIZE);
                    NativeMethods.RECT restored;
                    Check(NativeMethods.GetWindowRect(handle, out restored), "successful restore readback");
                    Check(restored.Left == target.X && restored.Top == target.Y
                        && restored.Width == target.Width && restored.Height == target.Height, "successful restore exact bounds");
                    Verify(handle, restored, style, IntPtr.Zero);
                }

                using (var window = new Form())
                {
                    string path = Path.Combine(root, "new-topology.lua");
                    byte[] written = new byte[] { 1,2,3 };
                    using (var rollback = new SpanRollback(path, window.Handle))
                    {
                        File.WriteAllBytes(path, written); rollback.TopologyWritten(written);
                        Check(rollback.Rollback() == null && !File.Exists(path), "remove new file on failed span");
                    }
                    File.WriteAllBytes(path, new byte[] { 9 });
                    using (var rollback = new SpanRollback(path, window.Handle))
                    {
                        File.WriteAllBytes(path, written); rollback.TopologyWritten(written);
                        File.WriteAllBytes(path, new byte[] { 8 });
                        Check(rollback.Rollback().Contains("changed externally"), "external edit reported");
                        Check(File.ReadAllBytes(path)[0] == 8, "external edit preserved");
                    }
                    using (var rollback = new SpanRollback(path, window.Handle))
                    {
                        File.WriteAllBytes(path, written); rollback.TopologyWritten(written); rollback.Commit();
                        Check(rollback.Rollback() == null && SpanRollback.SameBytes(File.ReadAllBytes(path), written), "commit preserves successful topology");
                    }
                    using (var rollback = new SpanRollback(path, window.Handle))
                    {
                        File.WriteAllBytes(path, new byte[] { 7 }); rollback.TopologyWritten(new byte[] { 7 });
                        using (var locked = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.None))
                            Check(rollback.Rollback().Contains("topology"), "locked file failure is surfaced");
                    }
                    bool rejected = false;
                    try { using (var rollback = new SpanRollback(path, IntPtr.Zero)) { } }
                    catch (IOException) { rejected = true; }
                    Check(rejected, "invalid window aborts before mutation");
                    Check(Directory.GetFiles(root, "*.rollback-*").Length == 0, "temporary rollback files cleaned up");
                }
                foreach (FormWindowState state in new FormWindowState[] { FormWindowState.Minimized, FormWindowState.Maximized })
                foreach (string failureStage in new string[] { "style", "clipping", "bounds", "verification" })
                for (int clipped = 0; clipped < 2; clipped++)
                using (var window = new Form())
                {
                    window.ShowInTaskbar = false;
                    window.WindowState = state;
                    IntPtr handle = window.Handle;
                    Check(state == FormWindowState.Minimized ? NativeMethods.IsIconic(handle) : NativeMethods.IsZoomed(handle),
                        "native show-state fixture established: " + state);
                    NativeMethods.RECT prior;
                    Check(NativeMethods.GetWindowRect(handle, out prior), "show-state prior bounds");
                    var placement = new NativeMethods.WINDOWPLACEMENT();
                    placement.length = Marshal.SizeOf(typeof(NativeMethods.WINDOWPLACEMENT));
                    Check(NativeMethods.GetWindowPlacement(handle, ref placement), "show-state prior placement");
                    int style = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE);
                    IntPtr expected = clipped == 1 ? Shape() : IntPtr.Zero;
                    if (clipped == 1) Check(NativeMethods.SetWindowRgn(handle, Shape(), false) != 0,
                        "show-state prior complex clipping");
                    bool injected = false;
                    try
                    {
                        WindowRestore.Apply(handle, new Rectangle(100, 120, 400, 300), style,
                            delegate(string stage) { if (stage == failureStage) throw new IOException("show-state injected"); });
                    }
                    catch (IOException ex) { injected = ex.Message == "show-state injected"; }
                    Check(injected, "original failure retained for " + state);
                    Verify(handle, prior, style, expected);
                    Check(state == FormWindowState.Minimized ? NativeMethods.IsIconic(handle) : NativeMethods.IsZoomed(handle),
                        "native show-state restored: " + state);
                    var restored = new NativeMethods.WINDOWPLACEMENT();
                    restored.length = placement.length;
                    Check(NativeMethods.GetWindowPlacement(handle, ref restored), "show-state restored placement");
                    Check(restored.showCmd == placement.showCmd
                        && restored.ptMinPosition == placement.ptMinPosition
                        && restored.ptMaxPosition == placement.ptMaxPosition
                        && restored.rcNormalPosition.Left == placement.rcNormalPosition.Left
                        && restored.rcNormalPosition.Top == placement.rcNormalPosition.Top
                        && restored.rcNormalPosition.Right == placement.rcNormalPosition.Right
                        && restored.rcNormalPosition.Bottom == placement.rcNormalPosition.Bottom,
                        "normal/minimum/maximum placement retained after " + failureStage);
                    if (expected != IntPtr.Zero) NativeMethods.DeleteObject(expected);
                }
                Console.WriteLine("PASS: {0} span rollback assertions on synthetic native windows ({1} bit)", assertions, IntPtr.Size * 8);
            }
            finally { Directory.Delete(root, true); }
        }

        private static void CheckCustomRestore()
        {
            int cases = 0;
            foreach (Point origin in new Point[] { Point.Empty, new Point(-2560, -1440) })
            foreach (bool secondary in new bool[] { false, true })
            foreach (FormWindowState state in new FormWindowState[] {
                FormWindowState.Normal, FormWindowState.Minimized, FormWindowState.Maximized })
            foreach (string failureStage in new string[] { "style", "clipping", "bounds", "verification", null })
            using (var window = new Form())
            {
                var displays = new List<MonitorSelection.Display> {
                    new MonitorSelection.Display { Index=0, StableId="game", DeviceName="game",
                        Bounds=new Rectangle(origin, new Size(2560,1440)), Primary=true },
                    new MonitorSelection.Display { Index=1, StableId="work", DeviceName="work",
                        Bounds=new Rectangle(origin.X-1440,origin.Y-1114,1440,2560) }
                };
                var settings = new Dictionary<string,string> {
                    {"DisplayIdentityVersion","1"}, {"MainhandIdentity","game"},
                    {"MonitorIdentities",secondary ? "game|work" : "game"},
                    {"PartialSpanEnabled",(!secondary).ToString()}, {"PartialDisplayIdentity","game"},
                    {"PartialMonitorWidth","2560"}, {"PartialMonitorHeight","1440"},
                    {"PartialWidth","1920"}, {"PartialWorkspaceWidth","640"},
                    {"PartialEdge","LEFT"}, {"PartialGameSide","RIGHT"},
                    {"SecondaryAreaEnabled",secondary.ToString()}, {"SecondaryAreaIdentity","work"},
                    {"SecondaryMonitorWidth","1440"}, {"SecondaryMonitorHeight","2560"},
                    {"SecondaryAreaX","500"}, {"SecondaryAreaY","914"},
                    {"SecondaryAreaWidth","782"}, {"SecondaryAreaHeight","1290"}
                };
                var plan = MonitorSelection.CreatePlan(settings, displays);
                window.FormBorderStyle = FormBorderStyle.None;
                window.ShowInTaskbar = false;
                window.StartPosition = FormStartPosition.Manual;
                // The planner deliberately includes phantom negative-origin
                // displays. Keep the native fixture on this host's real desktop:
                // SetWindowPlacement may relocate wholly offscreen windows.
                // Negative topology and clipping remain covered independently.
                Rectangle fixtureBounds = plan.Bounds;
                bool onDesktop = false;
                foreach (Screen screen in Screen.AllScreens)
                    if (screen.Bounds.IntersectsWith(fixtureBounds)) onDesktop = true;
                if (!onDesktop) fixtureBounds.Location = Screen.PrimaryScreen.WorkingArea.Location;
                window.Bounds = fixtureBounds;
                window.WindowState = state;
                IntPtr handle = window.Handle;
                Check(NativeMethods.IsIconic(handle) == (state == FormWindowState.Minimized)
                    && NativeMethods.IsZoomed(handle) == (state == FormWindowState.Maximized),
                    "custom restore fixture show state: " + state);
                IntPtr expected = SpanClipRegion.Create(plan, plan.Bounds);
                IntPtr installed = SpanClipRegion.Create(plan, plan.Bounds);
                try
                {
                    if (NativeMethods.SetWindowRgn(handle, installed, false) == 0)
                        throw new IOException("Custom restore fixture clipping failed.");
                    installed = IntPtr.Zero; // Window owns the successful region.
                    NativeMethods.RECT prior;
                    Check(NativeMethods.GetWindowRect(handle, out prior), "custom restore prior bounds");
                    int style = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE);
                    var placement = new NativeMethods.WINDOWPLACEMENT();
                    placement.length = Marshal.SizeOf(typeof(NativeMethods.WINDOWPLACEMENT));
                    Check(NativeMethods.GetWindowPlacement(handle, ref placement), "custom restore prior placement");
                    Verify(handle, prior, style, expected);
                    var target = new Rectangle(100, 120, 400, 300);
                    int restoredStyle = (style | NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME)
                        & ~(NativeMethods.WS_MINIMIZE | NativeMethods.WS_MAXIMIZE);
                    bool injected = false;
                    try
                    {
                        WindowRestore.Apply(handle, target, restoredStyle, delegate(string stage) {
                            if (stage == failureStage) throw new IOException("custom restore injected " + stage);
                        });
                    }
                    catch (IOException ex)
                    {
                        if (failureStage == null || ex.Message != "custom restore injected " + failureStage) throw;
                        injected = true;
                    }
                    Check(injected == (failureStage != null), "custom restore expected outcome");
                    if (injected)
                    {
                        Verify(handle, prior, style, expected);
                        Check(NativeMethods.IsIconic(handle) == (state == FormWindowState.Minimized)
                            && NativeMethods.IsZoomed(handle) == (state == FormWindowState.Maximized),
                            "custom restore failure retains show state");
                        var actual = new NativeMethods.WINDOWPLACEMENT(); actual.length = placement.length;
                        Check(NativeMethods.GetWindowPlacement(handle, ref actual), "custom restore rollback placement");
                        Check(actual.showCmd == placement.showCmd
                            && actual.ptMinPosition == placement.ptMinPosition
                            && actual.ptMaxPosition == placement.ptMaxPosition
                            && actual.rcNormalPosition.Left == placement.rcNormalPosition.Left
                            && actual.rcNormalPosition.Top == placement.rcNormalPosition.Top
                            && actual.rcNormalPosition.Right == placement.rcNormalPosition.Right
                            && actual.rcNormalPosition.Bottom == placement.rcNormalPosition.Bottom,
                            "custom restore failure retains normal/minimum/maximum placement");
                    }
                    else
                    {
                        NativeMethods.RECT restored;
                        Check(NativeMethods.GetWindowRect(handle, out restored), "custom successful restore readback");
                        Check(restored.Left == target.X && restored.Top == target.Y
                            && restored.Width == target.Width && restored.Height == target.Height,
                            "custom successful restore exact target");
                        Verify(handle, restored, restoredStyle, IntPtr.Zero);
                        Check(!NativeMethods.IsIconic(handle) && !NativeMethods.IsZoomed(handle),
                            "custom successful restore returns normal state");
                    }
                    cases++;
                }
                finally
                {
                    if (installed != IntPtr.Zero) NativeMethods.DeleteObject(installed);
                    NativeMethods.DeleteObject(expected);
                }
            }
            Console.WriteLine("PASS: {0} production custom-clipping Restore cases, normal/minimized/maximized, two origins, four failure stages and success", cases);
        }

        private static void CheckWrathWindowPublication(string root)
        {
            foreach (string gameClass in new[] { "GxWindowClass", "GxWindowClassD3d", "GxWindowClassD3d9Ex", "GxWindowClassOpenGL" })
                Check(NativeMethods.IsWrathGameWindowClass(gameClass), "recognize Wrath renderer window " + gameClass);
            Check(!NativeMethods.IsWrathGameWindowClass("GxWindowClassOverlay"), "reject lookalike window classes");
            string core = Path.Combine(root, "Interface", "AddOns", "Offhand", "Core");
            Directory.CreateDirectory(core);
            string sample = Path.Combine(core, "CoAWindow.lua");
            string confirm = Path.Combine(core, "CoAWindowConfirm.lua");
            string request = Path.Combine(core, "CoAWindowRequest.lua");
            File.WriteAllText(sample, "OffhandCoAWindow = nil");
            File.WriteAllText(confirm, "OffhandCoAWindowConfirm = nil");
            File.WriteAllText(request, "-- reload marker");
            File.WriteAllText(Path.Combine(core, "CompanionTopology.lua"), "schema = 1, generatedAt = \"2026-12-10T00:00:00Z\"");
            var publisher = new CoAWindowPublisher();
            using (var process = Process.GetCurrentProcess())
            using (var frame = new Form { FormBorderStyle = FormBorderStyle.None, ClientSize = new Size(660, 500),
                ShowInTaskbar = false, StartPosition = FormStartPosition.Manual, Location = new Point(-30000, -30000) })
            {
                NativeMethods.ShowWindow(frame.Handle, 4); // SW_SHOWNOACTIVATE
                Check(NativeMethods.GameWindowHandle(process, true) == IntPtr.Zero,
                    "a visible input overlay is not a legacy WoW game window");
                var selected = new WoWClientWindow(process.Id, process.StartTime.ToUniversalTime().Ticks, frame.Handle,
                    "World of Warcraft", "Wow", true);
                Check(selected.ToString().Contains("Wrath 3.3.5a"), "distinguish legacy Wow.exe in the client picker");
                NativeMethods.RECT rect;
                Check(NativeMethods.GetWindowRect(frame.Handle, out rect), "capture the synthetic window");
                var plan = new MonitorSelection.Plan { Bounds = new Rectangle(rect.Left, rect.Top, rect.Width, rect.Height),
                    Indices = new[] { 0, 1 }, PartialSecondary = true };
                try
                {
                    publisher.Observe(process, selected, root, plan, null, true);
                    Check(File.ReadAllText(sample).Contains("displayMode = \"observed\"")
                        && File.ReadAllText(confirm).Contains("displayMode = \"observed\""),
                        "publish the stock Wrath geometry without a graphics restart request");
                    // A scanner can open the marker before WoW. No dashboard tick
                    // takes place between those reads in this regression.
                    string initial = File.ReadAllText(sample);
                    var timer = Stopwatch.StartNew();
                    while (initial == File.ReadAllText(sample) && timer.ElapsedMilliseconds < 3000)
                    {
                        System.Threading.Thread.Sleep(20);
                        File.ReadAllText(request);
                    }
                    Check(initial != File.ReadAllText(sample), "the Windows request file triggered a measured sample");
                    System.Threading.Thread.Sleep(200);
                    string firstRead = File.ReadAllText(sample);
                    File.ReadAllText(request);
                    string secondRead = File.ReadAllText(confirm).Replace("OffhandCoAWindowConfirm =", "OffhandCoAWindow =");
                    Check(firstRead != secondRead && secondRead.Contains("displayMode = \"observed\""),
                        "a new reload receives a fresh sample after a previous reader consumed the marker");
                    publisher.Observe(process, selected, root, plan, plan.Bounds, true);
                    Check(File.ReadAllText(confirm).Contains("displayMode = \"window-restored\""),
                        "publish the stock Wrath restore without authorizing graphics changes");
                    var reused = new WoWClientWindow(process.Id, selected.StartedUtcTicks + 1, frame.Handle, "", "Wow", true);
                    publisher.Observe(process, reused, root, plan);
                    Check(File.ReadAllText(confirm).Trim() == "OffhandCoAWindowConfirm = nil",
                        "a recycled Wrath process cannot confirm another client's geometry");
                }
                finally { publisher.Clear(); }
            }
        }

        private static void CheckWindowedModeGuard()
        {
            var monitor = new Rectangle(0, 0, 3840, 1080);
            var span = new Rectangle(-1440, 0, 5280, 1440);
            int borderless = NativeMethods.WS_POPUP;
            int windowed = NativeMethods.WS_POPUP | NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME;

            Check(WindowedModeGuard.ShouldBlockFullscreenWindowed(
                false, false, false, monitor, monitor.Size, borderless, span, monitor),
                "Retail/Forever Windowed (Fullscreen) on single monitor must be blocked before multi-display span");
            Check(!WindowedModeGuard.ShouldBlockFullscreenWindowed(
                false, false, false, monitor, monitor.Size, windowed, span, monitor),
                "Ordinary Windowed mode with frame borders must remain allowed");
            Check(!WindowedModeGuard.ShouldBlockFullscreenWindowed(
                true, false, false, monitor, monitor.Size, borderless, span, monitor),
                "Wrath 3.3.5a and CoA must be allowed in Windowed (Fullscreen)");
            Check(!WindowedModeGuard.ShouldBlockFullscreenWindowed(
                false, false, true, monitor, monitor.Size, borderless, span, monitor),
                "Single-display 32:9 split must remain allowed");
            Check(!WindowedModeGuard.ShouldBlockFullscreenWindowed(
                false, true, false, monitor, monitor.Size, borderless, span, monitor),
                "Re-spanning an already tracked Companion process must remain allowed");
            Check(!WindowedModeGuard.ShouldBlockFullscreenWindowed(
                false, false, false, span, span.Size, borderless, new Rectangle(-1440, 0, 5280, 1450), monitor),
                "Already multi-monitor spanned window bounds must remain allowed");
        }
    }
}
