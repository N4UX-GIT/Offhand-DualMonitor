using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Windows.Forms;

namespace Offhand.Companion
{
    internal static class AimProbe
    {
        private static void Check(bool passed, string message)
        {
            if (!passed) throw new Exception(message);
        }

        private static void Place(IntPtr handle, MonitorSelection.Plan plan)
        {
            Rectangle bounds = plan.Bounds;
            IntPtr region = SpanClipRegion.Create(plan, bounds);
            if (NativeMethods.SetWindowRgn(handle, region, false) == 0)
            {
                NativeMethods.DeleteObject(region);
                throw new Exception("Could not set fixture window region.");
            }
            Check(NativeMethods.SetWindowPos(handle, IntPtr.Zero, bounds.X, bounds.Y, bounds.Width, bounds.Height,
                NativeMethods.SWP_NOACTIVATE | NativeMethods.SWP_NOZORDER), "Could not position fixture.");
        }

        [STAThread]
        public static void Main(string[] args)
        {
            NativeMethods.SetThreadDpiAwarenessContext((IntPtr)(-4));
            string root = args[0];
            string core = Path.Combine(root, @"Interface\AddOns\Offhand\Core");
            Directory.CreateDirectory(core);
            string bridge = Path.Combine(core, "CompanionTopology.lua");
            Rectangle rejected;
            Check(!ForeverControllerAim.TryBounds(new MonitorSelection.Plan { SplitSingle = true }, out rejected), "Single display.");
            Check(!ForeverControllerAim.TryBounds(new MonitorSelection.Plan { PartialSecondary = true }, out rejected), "Custom workspace.");
            Check(!ForeverControllerAim.TryBounds(new MonitorSelection.Plan {
                Indices = new[] { 0, 1 }, MainhandBounds = new Rectangle(0, 0, 2560, 1440),
                WorkspaceBounds = new Rectangle(14000, 0, 1440, 1440) }, out rejected), "Excessive padding.");
            Rectangle game = new Rectangle(0, 0, 2560, 1440);
            var local = new MonitorSelection.Plan { Indices = new[] { 0, 1 }, MainhandBounds = game,
                WorkspaceBounds = new Rectangle(-1440, -1114, 1440, 2560) };
            var prefs = new Dictionary<string, string>();
            Check(!ForeverControllerAim.Applies(prefs, true, "_forever_", local), "Opt-in must default off.");
            prefs[ForeverControllerAim.Setting] = "True";
            var regions = new[] { new MonitorSelection.WorkspaceRegion { Bounds = local.WorkspaceBounds } };
            foreach (var unsupported in new[] {
                new MonitorSelection.Plan { PartialSingle = true },
                new MonitorSelection.Plan { Workspaces = regions }, new MonitorSelection.Plan { Workspaces = regions, FlexibleLayout = true },
                new MonitorSelection.Plan { SplitSingle = true }, new MonitorSelection.Plan { Indices = new[] { 0, 1, 2 } }
            })
            {
                if (unsupported.Indices == null) unsupported.Indices = local.Indices;
                unsupported.MainhandBounds = local.MainhandBounds;
                unsupported.WorkspaceBounds = local.WorkspaceBounds;
                Check(!ForeverControllerAim.SupportsLayout(unsupported)
                    && !ForeverControllerAim.Applies(prefs, true, "_forever_", unsupported)
                    && !ForeverControllerAim.TryBounds(unsupported, out rejected), "Keep the layout's configured bounds.");
            }
            string settingsFile = Path.Combine(root, "preferences.ini");
            PreferenceFile.Write(settingsFile, prefs);
            prefs = PreferenceFile.Read(settingsFile);
            Check(ForeverControllerAim.Applies(prefs, true, "_forever_", local), "Remember aim across restart.");
            Check(!ForeverControllerAim.Applies(prefs, false, "_forever_", local)
                && !ForeverControllerAim.Applies(prefs, true, "_retail_", local), "Other clients and remote sessions.");
            Check(ForeverControllerAim.TryBounds(local, out rejected) && rejected == new Rectangle(-1440, -1114, 5440, 4225),
                "Original local display positions.");
            string preview = ForeverControllerAim.EnableConfirmation(local);
            Check(preview.Contains("4000 × 2560") && preview.Contains("5440 × 4225")
                && preview.Contains((124.453125).ToString("0.#") + "%"), "Preview the actual pixel cost.");
            string alignedComparison = ForeverControllerAim.Preview(local);
            Check(alignedComparison.Contains("4000 × 2560") && alignedComparison.Contains("5440 × 4225"),
                "Workspace preview must show both spans before applying alignment.");
            local.WorkspaceBounds = new Rectangle(-1440, -448, 1440, 2560);
            Rectangle localTrial;
            Check(ForeverControllerAim.TryBounds(local, out localTrial) && localTrial == new Rectangle(-1440, -448, 5440, 2560),
                "Local physical-controller test geometry.");
            Rectangle reporter = new Rectangle(2560, -158, 1080, 1920);
            Rectangle portrait = new Rectangle(-1440, -1114, 1440, 2560);
            Rectangle secondaryArea = new Rectangle(-1440, -261, 1440, 1701);
            foreach (Rectangle work in new[] { portrait, secondaryArea, reporter, new Rectangle(-1080, -158, 1080, 1920),
                new Rectangle(0, -1440, 2560, 1440), new Rectangle(0, 1440, 2560, 1440),
                new Rectangle(2560, 0, 2560, 1440) })
            {
                var displays = new List<MonitorSelection.Display> {
                    new MonitorSelection.Display { Index = 0, StableId = "game", DeviceName = "game", Primary = true, Bounds = game },
                    new MonitorSelection.Display { Index = 1, StableId = "work", DeviceName = "work", Bounds = work == secondaryArea ? portrait : work }
                };
                var plan = MonitorSelection.CreatePlan("game|work", null, null, "game", null, false, false, displays);
                if (work == secondaryArea)
                {
                    var selected = new Dictionary<string, string> {
                        { "MonitorDevices", "game|work" }, { "MainhandDevice", "game" }, { "SecondaryAreaEnabled", "True" },
                        { "SecondaryAreaIdentity", "work" }, { "SecondaryAreaX", "0" }, { "SecondaryAreaY", "853" },
                        { "SecondaryAreaWidth", "1440" }, { "SecondaryAreaHeight", "1701" },
                        { "SecondaryMonitorWidth", "1440" }, { "SecondaryMonitorHeight", "2560" }
                    };
                    plan = MonitorSelection.CreatePlan(selected, displays);
                    Check(plan.PartialSecondary && plan.WorkspaceBounds == secondaryArea && plan.MainhandBounds == game
                        && ForeverControllerAim.Applies(prefs, true, "_forever_", plan), "Respect the saved Secondary Area.");
                }
                Rectangle ordinary = plan.Bounds;
                Rectangle padded;
                Check(ForeverControllerAim.TryBounds(plan, out padded) && padded.Contains(ordinary), "Lost part of display.");
                Check(Math.Abs(padded.Left + padded.Width * .5 - game.Width * .5) <= .5, "Horizontal aim.");
                Check(Math.Abs(padded.Top + padded.Height * .4 - game.Height * .4) <= .5, "Vertical aim.");
                if (work == secondaryArea)
                {
                    Check(padded == new Rectangle(-1440, -261, 5440, 2093), "Saved custom bounds.");
                    string areaPreview = ForeverControllerAim.EnableConfirmation(plan);
                    Check(areaPreview.Contains("4000 × 1701") && areaPreview.Contains("5440 × 2093")
                        && areaPreview.Contains("saved Secondary Area"), "Preview uses the cropped workspace.");
                }
                if (reporter == work) Check(padded == new Rectangle(-1080, -215, 4720, 1977), "Reporter bounds.");

                using (var form = new Form { FormBorderStyle = FormBorderStyle.None, ShowInTaskbar = false })
                {
                    foreach (bool clamp in new[] { false, true })
                    {
                        form.MaximumSize = clamp ? ordinary.Size : new Size(16384, 16384);
                        IntPtr handle = form.Handle;
                        plan.Bounds = ordinary;
                        Place(handle, plan);
                        Check(ForeverControllerAim.Matches(handle, plan, ordinary), "Invalid initial span.");
                        using (var baseline = new SpanRollback(bridge, handle))
                            baseline.PublishTopology(root, plan, displays);
                        string baselineText = File.ReadAllText(bridge);
                        const string ordinaryMarker = "  controllerAimActive = false,\r\n";
                        Check(baselineText.Contains(ordinaryMarker), "Advertise ordinary span.");
                        File.WriteAllText(bridge, baselineText.Replace(ordinaryMarker, ""));
                        Check(CompanionTopologyBridge.Inspect(root, plan, displays) == CompanionTopologyBridge.BridgeMatch.NeedsRefresh,
                            "Recognize an identical layout written by a previous Companion.");
                        File.WriteAllText(bridge, baselineText);
                        using (var change = new SpanRollback(bridge, handle))
                        {
                            plan.Bounds = padded;
                            change.WindowChanged = true;
                            Place(handle, plan);
                            Check(ForeverControllerAim.Matches(handle, plan, padded) != clamp, "Client readback or clipping.");
                            if (!clamp)
                            {
                                change.PublishTopology(root, plan, displays);
                                if (work.Top == -1114) File.Copy(bridge, Path.Combine(root, "local-original.lua"), true);
                                if (work == secondaryArea) File.Copy(bridge, Path.Combine(root, "secondary-area.lua"), true);
                                if (work == reporter) File.Copy(bridge, Path.Combine(root, "reported.lua"), true);
                            }
                            Check(change.Rollback() == null, "Rollback failed.");
                            plan.Bounds = ordinary;
                            Check(ForeverControllerAim.Matches(handle, plan, ordinary), "Original span or region changed.");
                            Check(File.ReadAllText(bridge) == baselineText, "Original bridge changed.");
                        }
                    }
                }
            }
            Console.WriteLine("Passed seven layouts, exact regions, capped client rejection and rollback to two displays.");
        }
    }
}
