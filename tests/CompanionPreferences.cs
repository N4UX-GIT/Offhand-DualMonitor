using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Threading;
using System.Threading.Tasks;
namespace Offhand.Companion {
    internal static class PreferencesTest {
        private static int checkNumber;
        private static void Check(bool value, [System.Runtime.CompilerServices.CallerLineNumber] int line = 0)
        { checkNumber++; if (!value) throw new Exception("Preference regression at check " + checkNumber + ", line " + line); }

        private static void CheckCompanionInstanceGuard()
        {
            string release = @"Local\OffhandCompanionTest-" + Guid.NewGuid().ToString("N");
            string preview = release + "-Preview";
            foreach (string priorName in new[] { release, preview })
            {
                // Legacy builds keep the initially owned mutex open for the process lifetime.
                using (var prior = new Mutex(true, priorName))
                {
                    try
                    {
                        bool ran = Task.Factory.StartNew(() => CompanionForm.TryRunAsOnlyInstance(
                            release, preview, () => { throw new Exception("A second Companion started."); }),
                            TaskCreationOptions.LongRunning).GetAwaiter().GetResult();
                        Check(!ran);
                    }
                    finally { prior.ReleaseMutex(); }

                    Check(CompanionForm.TryRunAsOnlyInstance(release, preview, () =>
                    {
                        foreach (string name in new[] { release, preview })
                        {
                            bool created;
                            using (var legacy = new Mutex(true, name, out created))
                            {
                                if (created) legacy.ReleaseMutex();
                                Check(!created);
                            }
                        }
                    }));
                }
            }
        }

        private static void CheckDisplayAlignment()
        {
            var game = new Rectangle(0, 0, 2560, 1440);
            var displays = new List<MonitorSelection.Display> {
                new MonitorSelection.Display { Index = 0, Bounds = game },
                new MonitorSelection.Display { Index = 1 }
            };
            var plan = new MonitorSelection.Plan { Indices = new[] { 0, 1 } };
            Func<Rectangle, string> describe = workspace => {
                displays[1].Bounds = workspace;
                return MonitorSelection.AlignmentGuidance(plan, displays);
            };

            // The reporter's bottom-aligned physical arrangement in Windows (positive Y points down).
            string bottom = describe(new Rectangle(2560, -480, 1080, 1920));
            Check(bottom.Contains("bottom edges align") && bottom.Contains("height is already at its minimum"));
            Check(!bottom.Contains("Windows Display Settings"));
            string nearBottom = describe(new Rectangle(-1440, -1114, 1440, 2560));
            Check(nearBottom.Contains("bottom edges are 6 px apart") && nearBottom.Contains("already at its minimum"));
            string centered = describe(new Rectangle(-1440, -560, 1440, 2560));
            Check(centered.Contains("top edges are 560 px") && centered.Contains("bottom edges are 560 px")
                && centered.Contains("already at its minimum") && !centered.Contains("Windows Display Settings"));

            string staggered = describe(new Rectangle(-1440, 120, 1440, 2560));
            Check(staggered.Contains("adds 120 px") && staggered.Contains("top or bottom edges in Windows Display Settings"));
            plan.Indices = new[] { 1, 0 };
            Check(MonitorSelection.AlignmentGuidance(plan, displays) == staggered);
            Check(describe(new Rectangle(2560, 8, 1440, 1440)).Contains("adds 8 px")
                && !MonitorSelection.AlignmentGuidance(plan, displays).Contains("Windows Display Settings"));
            Check(describe(new Rectangle(2560, 9, 1440, 1440)).Contains("Windows Display Settings"));

            Check(describe(new Rectangle(0, -1080, 1920, 1080)).Contains("left edges align"));
            Check(describe(new Rectangle(640, 1440, 1920, 1080)).Contains("right edges align"));
            Check(describe(new Rectangle(320, -1080, 1920, 1080)).Contains("width is already at its minimum"));
            string stacked = describe(new Rectangle(-200, -1080, 1920, 1080));
            Check(stacked.Contains("adds 200 px") && stacked.Contains("left or right edges in Windows Display Settings"));
            Check(describe(new Rectangle(-1440, 1440, 1440, 2560)).Contains("share no edge")); // corner only
            Check(describe(new Rectangle(2561, 0, 1440, 1440)).Contains("share no edge")); // one-pixel gap
            Check(describe(new Rectangle(2560, 0, 1440, 1440)) == null); // equal heights, flush edges
            Check(describe(game) == null); // mirrored displays

            plan.PartialSecondary = true;
            plan.MainhandBounds = game;
            plan.WorkspaceBounds = new Rectangle(2680, 170, 800, 700);
            Check(describe(new Rectangle(2560, -480, 1080, 1920)) == bottom); // ignore the workspace crop
            plan.Indices = new[] { 0 };
            Check(MonitorSelection.AlignmentGuidance(plan, displays) == null);
            plan.Indices = new[] { 0, 1, 2 };
            Check(MonitorSelection.AlignmentGuidance(plan, displays) == null);
            plan.Indices = new[] { 0, 2 };
            Check(MonitorSelection.AlignmentGuidance(plan, displays) == null);
            Check(MonitorSelection.AlignmentGuidance(null, displays) == null);
        }

        private static void CheckWindowCoverage()
        {
            var displays = new List<MonitorSelection.Display> {
                new MonitorSelection.Display { Bounds = new Rectangle(-1440, -1114, 1440, 2560) },
                new MonitorSelection.Display { Bounds = new Rectangle(0, 0, 2560, 1440) }
            };
            var client = new Rectangle(-1440, -90, 2880, 1900);
            string clipped = WindowCoverageBridge.Geometry(client, displays);
            Check(clipped == "width=2880,height=1900,displays={{x=0,y=364,width=1440,height=2560},{x=1440,y=370,width=2560,height=1440},}");
            client.Offset(12, -370);
            string moved = WindowCoverageBridge.Geometry(client, displays);
            Check(moved.Contains("{x=1428,y=0,width=2560,height=1440}"));
            Check(WindowCoverageBridge.Geometry(Rectangle.Empty, displays) == null);
            Check(WindowCoverageBridge.ReadGeometry(IntPtr.Zero, displays) == null);

            string root = Path.Combine(Path.GetTempPath(), "Offhand-coverage-" + Guid.NewGuid().ToString("N"));
            string core = Path.Combine(root, "Interface", "AddOns", "Offhand", "Core");
            Directory.CreateDirectory(core);
            string path = Path.Combine(core, "CompanionWindowCoverage.lua");
            var bridge = new WindowCoverageBridge();
            try
            {
                bridge.Update(root, clipped, 100);
                Check(!File.Exists(path));
                File.WriteAllText(path, "-- unrelated file");
                bridge.Update(root, clipped, 100);
                Check(File.ReadAllText(path) == "-- unrelated file");
                File.WriteAllText(path, WindowCoverageBridge.Marker + "\nOffhandCompanionWindowCoverage = nil\n");
                bridge.Update(root, clipped, 100);
                string snapshot = File.ReadAllText(path);
                Check(snapshot.Contains("observedAt=100," + clipped));
                using (var locked = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read))
                    Check(!bridge.BeginSpanTest());
                Check(File.ReadAllText(path) == snapshot);
                bridge.Update(root, clipped, 102);
                Check(File.ReadAllText(path) == snapshot);
                bridge.Update(root, moved, 103);
                Check(File.ReadAllText(path).Contains("observedAt=103," + moved));
                bridge.Update(root, moved, 118);
                Check(File.ReadAllText(path).Contains("observedAt=118,"));
                bridge.Update(root, null, 119);
                Check(File.ReadAllText(path).Contains("Coverage = nil"));
                bridge.Update(root, moved, 120);
                bridge.Update(null, null, 0);
                Check(File.ReadAllText(path).Contains("Coverage = nil"));
                bridge.Update(root, clipped, 130);
                var replacement = new WindowCoverageBridge();
                replacement.Update(root, clipped, 130); // same pixels and second, different writer
                string replacementRecord = File.ReadAllText(path);
                Check(bridge.BeginSpanTest());
                bridge.Update(root, moved, 131);
                Check(File.ReadAllText(path) == replacementRecord);
                bridge.EndSpanTest();
                bridge.Stop();
                Check(File.ReadAllText(path) == replacementRecord);
                bridge.Update(root, moved, 140);
                Check(File.ReadAllText(path) == replacementRecord);
                replacement.Stop();
                Check(File.ReadAllText(path).Contains("Coverage = nil"));
                replacement.Update(root, clipped, 150);
                Check(File.ReadAllText(path).Contains("Coverage = nil"));
                Check(Directory.GetFiles(core).Length == 1);
            }
            finally { Directory.Delete(root, true); }
        }

        private static void CheckCoACanvas()
        {
            var visible = new Rectangle(-1440, -1114, 4000, 2560);
            var padded = CoACanvas.Fit(visible, new Size(2560, 1440));
            Check(padded == new Rectangle(-1440, -1114, 4551, 2560));
            Check(CoACanvas.HasPaddedBounds(visible, padded));
            Check(!CoACanvas.HasPaddedBounds(visible, new Rectangle(-1441, -1114, 4551, 2560)));
            Check(!CoACanvas.HasPaddedBounds(visible, new Rectangle(-1440, -1114, 4551, 2600)));
            Check(CoACanvas.Fit(new Rectangle(20, 10, 3840, 1080), new Size(1920, 1080))
                == new Rectangle(20, 10, 3840, 2160));
            Check(CoACanvas.Fit(visible, visible.Size) == visible);
            var plan = new MonitorSelection.Plan { Indices = new[] { 0, 1 } };
            Check(CoACanvas.Applies(true, plan) && !CoACanvas.Applies(false, plan));
            plan.PartialSecondary = true;
            Check(!CoACanvas.Applies(true, plan));
            plan.PartialSecondary = false;
            plan.Bounds = visible;
            plan.MainhandBounds = new Rectangle(0, 0, 2560, 1440);
            plan.Workspaces = new[] { new MonitorSelection.WorkspaceRegion { Bounds = new Rectangle(-1440, -1114, 1440, 2560) } };
            Check(CoACanvas.Applies(true, plan) && !CoACanvas.Applies(false, plan));
            Check(CoACanvas.FitPlan(plan, plan.MainhandBounds.Size) == padded);
            Check(MonitorSelection.VisibleRectangles(plan)[1] == new Rectangle(-1440, -1114, 1440, 2560));
            bool rejected = false;
            try { CoACanvas.FitPlan(plan, new Size(4, 1)); }
            catch (InvalidOperationException) { rejected = true; }
            Check(rejected);
            string root = Path.Combine(Path.GetTempPath(), Guid.NewGuid().ToString("N"));
            string config = Path.Combine(root, "WTF", "Config.wtf");
            Directory.CreateDirectory(Path.GetDirectoryName(config));
            try
            {
                var fallback = new Size(1280, 800);
                Check(CoACanvas.Resolution(root, fallback) == fallback);
                File.WriteAllText(config, "SET gxResolution \"0x0\"\n");
                Check(CoACanvas.Resolution(root, fallback) == fallback);
                File.WriteAllText(config, "SET gxWindowedResolution \"100x100\"\nSET gxResolution \"2560x1440\"\n");
                Check(CoACanvas.Resolution(root, fallback) == new Size(2560, 1440));
            }
            finally { Directory.Delete(root, true); }
        }

        private static void CheckWrathExecutableIdentity()
        {
            string root = Directory.CreateDirectory(Path.Combine(Path.GetTempPath(), Guid.NewGuid().ToString("N"))).FullName;
            try
            {
                string wrath = Path.Combine(root, "Wrath");
                string retail = Path.Combine(root, "Retail");
                Directory.CreateDirectory(wrath);
                Directory.CreateDirectory(retail);
                string game = Path.Combine(wrath, "WoW.exe");
                string modern = Path.Combine(retail, "Wow.exe");
                ClientExecutableFixture.Write(wrath, "WoW.exe", new Version(3, 3, 5, 12340));
                ClientExecutableFixture.Write(retail, "Wow.exe", new Version(12, 0, 1, 100));
                Check(WoWClientWindow.MatchWrathWindow("wOw", game) == true);
                Check(!CompanionForm.IsRecoveryClient(Path.Combine(root, "_retail_"), true));
                Check(WoWClientWindow.MatchWrathWindow("ASCENSION", null) == true);
                Check(WoWClientWindow.MatchWrathWindow("Wow", modern) == false);
                Check(WoWClientWindow.MatchWrathWindow("Wow", Path.Combine(root, "Wow.exe")) == null);
                Check(WoWClientWindow.MatchWrathWindow("Wow", null) == null);
                string launcher = Path.Combine(wrath, "Launcher.exe");
                File.Copy(game, launcher);
                Check(WoWClientWindow.MatchWrathWindow("Wow", launcher) == false);
                Check(WoWClientWindow.MatchWrathWindow("WowClassic", game) == false);
                File.Delete(game);
                ClientExecutableFixture.Write(wrath, "WoW.exe", new Version(3, 3, 5, 12213));
                Check(WoWClientWindow.MatchWrathWindow("Wow", game) == false);
            }
            finally { Directory.Delete(root, true); }
        }

        public static void Main() {
            CheckWindowCoverage();
            CheckDisplayAlignment();
            CheckCoACanvas();
            CheckWrathExecutableIdentity();
            CheckCompanionInstanceGuard();
            Check(CompanionForm.FullVersion == "2.1.9-beta.11");
            var assembly = System.Reflection.Assembly.GetExecutingAssembly();
            Check(assembly.GetName().Version == new Version(2,1,9,0));
            Check(((System.Reflection.AssemblyFileVersionAttribute)Attribute.GetCustomAttribute(
                assembly, typeof(System.Reflection.AssemblyFileVersionAttribute))).Version == "2.1.9.11");
            Check(((System.Reflection.AssemblyInformationalVersionAttribute)Attribute.GetCustomAttribute(
                assembly, typeof(System.Reflection.AssemblyInformationalVersionAttribute))).InformationalVersion == "2.1.9-beta.11");
            Check(CompanionDistribution.UpdateButtonText(true) == "Store Updates");
            Check(CompanionDistribution.UpdateButtonText(false) == "Check for Updates");
            Check(CompanionDistribution.UpdateMenuText(true).Contains("Microsoft Store"));
            Check(CompanionDistribution.UpdateMenuText(false) == "Check for Updates");
            Check(CompanionDistribution.UpdateHelpText(true).Contains("does not contact GitHub"));
            Check(CompanionDistribution.UpdateHelpText(false).Contains("GitHub Releases API"));
            Check(CompanionDistribution.StoreProductUri.Contains(CompanionDistribution.StoreProductId));
            CompanionReleaseVersion beta13, beta14, beta15, beta18, beta19, stable, newer;
            Check(CompanionReleaseVersion.TryParse("v2.1.2-beta.13", out beta13));
            Check(CompanionReleaseVersion.TryParse("2.1.2-beta.14", out beta14));
            Check(CompanionReleaseVersion.TryParse("2.1.2-beta.15", out beta15));
            Check(CompanionReleaseVersion.TryParse("2.1.2-beta.18", out beta18));
            Check(CompanionReleaseVersion.TryParse("2.1.2-beta.19", out beta19));
            Check(CompanionReleaseVersion.TryParse("2.1.2", out stable));
            Check(CompanionReleaseVersion.TryParse("2.1.3-beta.6", out newer));
            Check(beta14.CompareTo(beta13) > 0 && beta15.CompareTo(beta14) > 0
                && beta18.CompareTo(beta15) > 0 && beta19.CompareTo(beta18) > 0
                && stable.CompareTo(beta19) > 0 && newer.CompareTo(stable) > 0);
            Check(!CompanionReleaseVersion.TryParse("2.1.2-preview.1", out newer));
            string betaFeed = "["
                + "{\"tag_name\":\"v2.1.2-beta.21\",\"html_url\":\"https://example.invalid/addon-21\",\"body\":\"<!-- offhand-companion-version: 2.1.2-beta.19 -->\",\"draft\":false,\"prerelease\":true},"
                + "{\"tag_name\":\"v2.1.2-beta.20\",\"html_url\":\"https://example.invalid/companion-20\",\"body\":\"<!-- offhand-companion-version: 2.1.2-beta.20 -->\",\"draft\":false,\"prerelease\":true},"
                + "{\"tag_name\":\"v2.1.2-beta.22\",\"html_url\":\"https://example.invalid/draft-22\",\"body\":\"<!-- offhand-companion-version: 2.1.2-beta.22 -->\",\"draft\":true,\"prerelease\":true}"
                + "]";
            CompanionUpdateRelease betaUpdate = CompanionUpdatePolicy.SelectLatest(betaFeed, beta19);
            Check(betaUpdate.Version.Display == "v2.1.2 Beta 20" && betaUpdate.Url.EndsWith("companion-20"));
            string stableFeed = "["
                + "{\"tag_name\":\"v3.1.0-beta.1\",\"html_url\":\"https://example.invalid/beta\",\"body\":\"<!-- offhand-companion-version: 3.1.0-beta.1 -->\",\"draft\":false,\"prerelease\":true},"
                + "{\"tag_name\":\"v3.0.0\",\"html_url\":\"https://example.invalid/stable\",\"body\":\"<!-- offhand-companion-version: 3.0.0 -->\",\"draft\":false,\"prerelease\":false}"
                + "]";
            CompanionUpdateRelease stableUpdate = CompanionUpdatePolicy.SelectLatest(stableFeed, stable);
            Check(stableUpdate.Version.Display == "v3.0.0" && stableUpdate.Url.EndsWith("stable"));
            string legacyFeed = "[{\"tag_name\":\"v2.1.2-beta.18\",\"html_url\":\"https://example.invalid/legacy-18\",\"body\":\"Older release without marker\",\"draft\":false,\"prerelease\":false}]";
            CompanionUpdateRelease legacyUpdate = CompanionUpdatePolicy.SelectLatest(legacyFeed, beta19);
            Check(legacyUpdate.Version.Display == "v2.1.2 Beta 18" && legacyUpdate.Url.EndsWith("legacy-18"));
            Check(!CompanionDefaults.AutoSpanOnLaunch);
            Check(AutoSpanAttemptPolicy.ShouldAttempt(true, true, true, true,
                false, false, false));
            Check(!AutoSpanAttemptPolicy.ShouldAttempt(true, true, true, true,
                false, false, true));
            Check(!AutoSpanAttemptPolicy.ShouldAttempt(true, true, false, true,
                false, false, false));
            Check(!AutoSpanAttemptPolicy.ShouldAttempt(true, true, true, false,
                false, false, false));
            Check(WindowInteropDiagnostics.StyleFailure("Could not remove WoW window borders", 5)
                .Contains("same privilege level"));
            Check(WindowInteropDiagnostics.StyleFailure("Could not remove WoW window borders", 87)
                .Contains("Windows error 87"));
            var expectedSpan = new Rectangle(-1660, -371, 4220, 2240);
            var actualSpan = new Rectangle(-1660, -371, 4204, 2240);
            var spanObservation = new ClassicGraphicsRecovery.Observation {
                Bounds = actualSpan, Client = actualSpan.Size, Region = new Rectangle(Point.Empty, expectedSpan.Size),
                Style = 0x140B0000
            };
            string readback = WindowInteropDiagnostics.SpanReadback(expectedSpan, actualSpan, 0, spanObservation);
            Check(readback.Contains("outer=" + actualSpan) && readback.Contains("expected=" + expectedSpan)
                && readback.Contains("client=" + spanObservation.Client)
                && readback.Contains("region=" + spanObservation.Region) && readback.Contains("style=140B0000"));
            string unreadable = WindowInteropDiagnostics.SpanReadback(expectedSpan, null, 1400, null);
            Check(unreadable.Contains("outer=unavailable (Windows error 1400)")
                && unreadable.Contains("expected=" + expectedSpan));
            var failedPlan = new MonitorSelection.Plan {
                FlexibleLayout = true, Bounds = expectedSpan, MainhandBounds = new Rectangle(0, 0, 2560, 1440),
                Workspaces = new [] {
                    new MonitorSelection.WorkspaceRegion { Bounds = new Rectangle(-1660, -371, 1600, 1640) },
                    new MonitorSelection.WorkspaceRegion { Bounds = new Rectangle(-1660, 1269, 1600, 600) }
                }
            };
            var capturedUtc = new DateTime(2026, 11, 12, 17, 3, 18, DateTimeKind.Utc);
            string failedSpan = WindowInteropDiagnostics.FailedSpan(capturedUtc, failedPlan, readback, null);
            Check(failedSpan.Contains(capturedUtc.ToString("u")) && failedSpan.Contains("Attempted layout: custom workspace")
                && failedSpan.Contains("Requested Mainhand: " + failedPlan.MainhandBounds)
                && failedSpan.Contains("Requested workspace 1: " + failedPlan.Workspaces[0].Bounds)
                && failedSpan.Contains("Requested workspace 2: " + failedPlan.Workspaces[1].Bounds)
                && failedSpan.Contains(readback) && failedSpan.Contains("Span rollback: completed."));
            Check(WindowInteropDiagnostics.FailedSpan(capturedUtc, failedPlan, unreadable, "Span rollback incomplete: window bounds.")
                .Contains("Span rollback incomplete: window bounds."));
            var renderTarget = new Rectangle(-440, -1080, 3440, 2520);
            Check(!RenderResizeHandshake.Allowed(false));
            Check(!RenderResizeHandshake.Allowed(true));
            var renderIntermediate = RenderResizeHandshake.IntermediateBounds(renderTarget);
            Check(renderIntermediate == new Rectangle(-440, -1080, 3440, 2519));
            Check(RenderResizeHandshake.IntermediateBounds(new Rectangle(2, 3, 10, 1))
                == new Rectangle(2, 3, 9, 1));
            Check(RenderResizeHandshake.IntermediateBounds(new Rectangle(2, 3, 1, 1))
                == new Rectangle(2, 3, 1, 1));
            Check(ProcessPathResolver.Get(null) == null);
            Check(!string.IsNullOrEmpty(ProcessPathResolver.Get(Process.GetCurrentProcess())));
            var stableSettings = new Dictionary<string, string> {
                { "DisplayIdentityVersion", "1" },
                { "MonitorIdentities", "MONITOR\\MAIN\\A|MONITOR\\WORK\\B" },
                { "MainhandIdentity", "MONITOR\\MAIN\\A" }
            };
            Check(MonitorSelection.HasSavedIdentitySettings(stableSettings));
            Check(!MonitorSelection.HasStableIdentitySettings(stableSettings));
            stableSettings["DisplayIdentityVersion"]="2";
            Check(MonitorSelection.HasStableIdentitySettings(stableSettings));
            stableSettings["MonitorIdentities"] = "";
            Check(!MonitorSelection.HasStableIdentitySettings(stableSettings));
            var displays = new List<MonitorSelection.Display> {
                new MonitorSelection.Display { Index = 0, DeviceName = @"\\.\DISPLAY1", StableId = @"MONITOR\MAIN\A", Bounds = new Rectangle(0, 0, 3440, 1440), WorkArea = new Rectangle(0, 0, 3440, 1400), Primary = true },
                new MonitorSelection.Display { Index = 1, DeviceName = @"\\.\DISPLAY2", StableId = @"MONITOR\WORK\B", Bounds = new Rectangle(-1920, 360, 1920, 1080), WorkArea = new Rectangle(-1920, 360, 1920, 1040), Primary = false }
            };
            var plan = MonitorSelection.CreatePlan(@"MONITOR\MAIN\A|MONITOR\WORK\B", @"\\.\DISPLAY1|\\.\DISPLAY2", null, @"MONITOR\MAIN\A", @"\\.\DISPLAY1", false, false, displays);
            Check(plan.Indices.Length == 2 && plan.MainhandBounds.Width == 3440 && plan.WorkspaceBounds.Height == 1080);
            Check(MonitorSelection.AlignmentGuidance(plan, displays).Contains("bottom edges align"));
            var alignedDisplays = new List<MonitorSelection.Display> {
                new MonitorSelection.Display { Index = 0, DeviceName = @"\\.\DISPLAY1", StableId = @"MONITOR\MAIN\A", Bounds = new Rectangle(0, 0, 3440, 1440), Primary = true },
                new MonitorSelection.Display { Index = 1, DeviceName = @"\\.\DISPLAY2", StableId = @"MONITOR\WORK\B", Bounds = new Rectangle(-1920, 0, 1920, 1080), Primary = false }
            };
            var alignedPlan = MonitorSelection.CreatePlan(@"MONITOR\MAIN\A|MONITOR\WORK\B", null, null,
                @"MONITOR\MAIN\A", null, false, false, alignedDisplays);
            Check(MonitorSelection.AlignmentGuidance(alignedPlan, alignedDisplays).Contains("top edges align"));
            bool missingRejected = false;
            try { MonitorSelection.CreatePlan(@"MONITOR\MAIN\A|MONITOR\MISSING\C", null, null, @"MONITOR\MAIN\A", null, false, false, displays); }
            catch (InvalidOperationException) { missingRejected = true; }
            Check(missingRejected);
            Check(MonitorSelection.HasDisconnectedSavedDisplay(@"MONITOR\MAIN\A|MONITOR\MISSING\C", null, displays));
            Check(!MonitorSelection.HasDisconnectedSavedDisplay(@"MONITOR\MAIN\A|MONITOR\WORK\B", null, displays));
            Check(MonitorSelection.RecoveryDisplay(@"MONITOR\MAIN\A", @"\\.\DISPLAY2", displays) == displays[0]);
            Check(MonitorSelection.RecoveryDisplay(@"MONITOR\MISSING\C", null, displays) == displays[0]);
            Check(MonitorSelection.SameDisplays(displays, new List<MonitorSelection.Display> {
                new MonitorSelection.Display { Index = 0, DeviceName = @"\\.\DISPLAY1", StableId = @"MONITOR\MAIN\A", Bounds = new Rectangle(0, 0, 3440, 1440), WorkArea = new Rectangle(0, 0, 3440, 1400), Primary = true },
                new MonitorSelection.Display { Index = 1, DeviceName = @"\\.\DISPLAY2", StableId = @"MONITOR\WORK\B", Bounds = new Rectangle(-1920, 360, 1920, 1080), WorkArea = new Rectangle(-1920, 360, 1920, 1040), Primary = false }
            }));
            Check(!MonitorSelection.SameDisplays(displays, new List<MonitorSelection.Display> { displays[0] }));
            bool singleRejected = false;
            try { MonitorSelection.CreatePlan(@"MONITOR\MAIN\A", null, null, @"MONITOR\MAIN\A", null, false, false, displays); }
            catch (InvalidOperationException) { singleRejected = true; }
            Check(singleRejected);
            var splitPlan = MonitorSelection.CreatePlan(@"MONITOR\MAIN\A", null, null, @"MONITOR\MAIN\A", null, true, false, displays);
            Check(splitPlan.SplitSingle && splitPlan.WorkspaceBounds.Width == 1720 && splitPlan.MainhandBounds.Left == 1720);
            var reordered = new List<MonitorSelection.Display> { displays[1], displays[0] };
            var reorderedPlan = MonitorSelection.CreatePlan(@"MONITOR\MAIN\A|MONITOR\WORK\B", null, null, @"MONITOR\MAIN\A", null, false, false, reordered);
            Check(reorderedPlan.MainhandIndex == 1 && reorderedPlan.MainhandBounds.Width == 3440);
            var renumbered = new List<MonitorSelection.Display> {
                new MonitorSelection.Display { Index = 0, DeviceName = @"\\.\DISPLAY1", StableId = @"MONITOR\WORK\B", Bounds = displays[1].Bounds, WorkArea = displays[1].WorkArea, Primary = false },
                new MonitorSelection.Display { Index = 1, DeviceName = @"\\.\DISPLAY2", StableId = @"MONITOR\MAIN\A", Bounds = displays[0].Bounds, WorkArea = displays[0].WorkArea, Primary = true }
            };
            var renumberedPlan = MonitorSelection.CreatePlan(@"MONITOR\MAIN\A|MONITOR\WORK\B", @"\\.\DISPLAY1|\\.\DISPLAY2", null, @"MONITOR\MAIN\A", @"\\.\DISPLAY1", false, false, renumbered);
            Check(renumberedPlan.MainhandIndex == 1 && renumberedPlan.MainhandBounds.Width == 3440);
            var stacked = new List<MonitorSelection.Display> {
                new MonitorSelection.Display { Index = 0, DeviceName = @"\\.\DISPLAY4", Bounds = new Rectangle(-200, -1080, 1920, 1080), Primary = false },
                new MonitorSelection.Display { Index = 1, DeviceName = @"\\.\DISPLAY5", Bounds = new Rectangle(0, 0, 2560, 1440), Primary = true }
            };
            var stackedPlan = MonitorSelection.CreatePlan(null, @"\\.\DISPLAY4|\\.\DISPLAY5", null, null, @"\\.\DISPLAY5", false, false, stacked);
            Check(stackedPlan.Bounds.X == -200 && stackedPlan.Bounds.Y == -1080 && stackedPlan.Bounds.Width == 2760 && stackedPlan.Bounds.Height == 2520);
            Check(stackedPlan.MainhandBounds.Height == 1440 && stackedPlan.WorkspaceBounds.Bottom == 0);
            bool tooManyRejected = false;
            var three = new List<MonitorSelection.Display>(displays);
            three.Add(new MonitorSelection.Display { Index = 2, DeviceName = @"\\.\DISPLAY3", Bounds = new Rectangle(3440, 0, 1920, 1080) });
            try { MonitorSelection.CreatePlan(null, null, null, null, null, false, false, three); }
            catch (InvalidOperationException) { tooManyRejected = true; }
            Check(tooManyRejected);
            Check(CompanionTiming.AutoSpanDelay("Ascension", null) == 0);
            Check(CompanionTiming.AutoSpanDelay("Ascension", "15") == 15);
            Check(CompanionTiming.AutoSpanDelay("ASCENSION", "30") == 30);
            Check(CompanionTiming.AutoSpanDelay("Ascension", "0") == 0);
            Check(CompanionTiming.AutoSpanDelay(null, null) == 15);
            Check(CompanionTiming.AutoSpanDelay("Wow", null) == 15);
            Check(CompanionTiming.AutoSpanDelay("WowB", "30") == 30);
            Check(CompanionTiming.AutoSpanDelay("WowForever", "0") == 0);
            Check(CompanionTiming.AutoSpanDelay("Wow", "30") == 30);
            string root = Path.Combine(Path.GetTempPath(), "Offhand-preferences-" + Guid.NewGuid());
            Directory.CreateDirectory(root);
            string file = Path.Combine(root, "settings.ini");
            try {
                Check(PreferenceFile.Read(file).Count == 0);
                File.WriteAllText(file, "ignored\n=invalid\n DelaySpan = -200\nHotkey=F12\nDelaySpan=500\n");
                var settings = PreferenceFile.Read(file);
                Check(settings.Count == 2 && settings["Hotkey"] == "F12");
                Check(PreferenceFile.Delay(settings["DelaySpan"]) == 60);
                Check(PreferenceFile.Delay("-200") == 0);
                Check(PreferenceFile.Delay("garbage") == 15);
                Check(PreferenceFile.Delay("99999999999999999999999999999999999999") == 15);
                Check(PreferenceFile.Delay("30") == 30);
                settings["UnknownFutureKey"] = "kept=with=equals";
                settings["DisplayName"] = "ø漢字";
                PreferenceFile.Write(file, settings);
                Check(PreferenceFile.Read(file)["UnknownFutureKey"] == "kept=with=equals"
                    && PreferenceFile.Read(file)["DisplayName"] == "ø漢字");
                byte[] lastGood = File.ReadAllBytes(file);
                settings["DelaySpan"] = "17";
                bool interrupted = false;
                try { PreferenceFile.Write(file, settings, staged => { File.WriteAllText(staged, "partial"); throw new IOException("interrupted write"); }); }
                catch (IOException) { interrupted = true; }
                Check(interrupted && SpanRollback.SameBytes(lastGood, File.ReadAllBytes(file)));
                bool lockedWrite = false;
                using (var locked = new FileStream(file, FileMode.Open, FileAccess.Read, FileShare.None))
                {
                    try { PreferenceFile.Write(file, settings); }
                    catch (IOException) { lockedWrite = true; }
                }
                Check(lockedWrite && SpanRollback.SameBytes(lastGood, File.ReadAllBytes(file)));
                settings["Invalid"] = "line1\nline2";
                bool invalidWrite = false;
                try { PreferenceFile.Write(file, settings); }
                catch (InvalidDataException) { invalidWrite = true; }
                Check(invalidWrite && SpanRollback.SameBytes(lastGood, File.ReadAllBytes(file)));
                settings.Remove("Invalid");
                PreferenceFile.Write(file, settings);
                Check(PreferenceFile.Read(file)["DelaySpan"] == "17");
                string created = Path.Combine(root, "nested", "new.ini");
                PreferenceFile.Write(created, settings);
                Check(PreferenceFile.Read(created)["UnknownFutureKey"] == "kept=with=equals");
                Check(Directory.GetFiles(root, "*.pending-*", SearchOption.AllDirectories).Length == 0);
                var leftMonitor = new System.Drawing.Rectangle(-1440, -1120, 1440, 2520);
                var fit = RestoreGeometry.Fit(new System.Drawing.Rectangle(-1800, -1500, 1920, 3000), leftMonitor);
                Check(leftMonitor.Contains(fit) && fit.Width == 1440 && fit.Height == 2520);
                var work = new System.Drawing.Rectangle(0, 0, 1920, 1040);
                var remembered = new System.Drawing.Rectangle(120, 90, 1200, 800);
                Check(RestoreGeometry.Fit(remembered, work) == remembered);
                Check(work.Contains(RestoreGeometry.Fit(new System.Drawing.Rectangle(5000, 4000, 1920, 1080), work)));

                string wow = Path.Combine(root, "_classic_beta_");
                string core = Path.Combine(wow, "Interface", "AddOns", "Offhand", "Core");
                string account = Path.Combine(wow, "WTF", "Account", "123", "SavedVariables", "Offhand.lua");
                string character = Path.Combine(wow, "WTF", "Account", "123", "Realm", "Character", "SavedVariables", "Offhand.lua");
                Directory.CreateDirectory(core);
                File.WriteAllText(Path.Combine(Path.GetDirectoryName(core), "Offhand_Forever.toc"),
                    "## Interface: 16000\n## Version: 2.1.5\n## X-Offhand-Release: beta.19\n## X-Offhand-Companion-Protocol: 1\n## X-Offhand-Companion-Min-Version: 2.1.2-beta.19\n");
                AddonInstallCheck install = AddonInstallation.Inspect(wow);
                Check(install.Installed && install.AddonDir == Path.GetDirectoryName(core));
                Check(install.ExpectedAddonDir == Path.Combine(wow, "Interface", "AddOns", "Offhand"));
                Check(install.Version == "2.1.5" && install.ReleaseTag == "beta.19" && install.CompanionProtocol == 1
                    && install.MinimumCompanionVersion == "2.1.2-beta.19" && install.Reason.Contains(install.AddonDir));

                string conquest = Path.Combine(root, "WoW Private Servers");
                string conquestAddon = Path.Combine(conquest, "Interface", "AddOns", "Offhand");
                Directory.CreateDirectory(Path.Combine(conquestAddon, "Core"));
                File.WriteAllText(Path.Combine(conquestAddon, "Offhand.toc"),
                    "## Interface: 30300\n## X-Offhand-Companion-Protocol: 1\n");
                Check(AddonInstallation.Inspect(conquest).AddonDir == conquestAddon);
                string conquestMessage;
                Check(CompanionTopologyBridge.TryWrite(conquest, plan, displays, out conquestMessage));
                Check(CompanionTopologyBridge.IsCurrent(conquest, plan, displays));
                Check(!ClassicGraphicsRecovery.IsProductionClient(conquest));

                string futureWow = Path.Combine(root, "future-client");
                string futureAddon = Path.Combine(futureWow, "Interface", "AddOns", "Offhand");
                Directory.CreateDirectory(futureAddon);
                File.WriteAllText(Path.Combine(futureAddon, "Offhand_Forever.toc"),
                    "## Interface: 16000\n## X-Offhand-Release: beta.20\n## X-Offhand-Companion-Protocol: 1\n## X-Offhand-Companion-Min-Version: 2.1.2-beta.19\n");
                Check(AddonInstallation.Inspect(futureWow).Installed);
                File.WriteAllText(Path.Combine(futureAddon, "Offhand_Forever.toc"),
                    "## Interface: 16000\n## X-Offhand-Companion-Protocol: 1\n## X-Offhand-Companion-Min-Version: 9.0.0\n");
                Check(!AddonInstallation.Inspect(futureWow).Installed);

                string legacyWow = Path.Combine(root, "legacy-compatible");
                string legacyAddon = Path.Combine(legacyWow, "Interface", "AddOns", "Offhand");
                Directory.CreateDirectory(legacyAddon);
                File.WriteAllText(Path.Combine(legacyAddon, "Offhand_Forever.toc"),
                    "## Interface: 16000\n## X-Offhand-Release: beta.13\n## X-Offhand-Companion-Version: 2.1.2\n");
                Check(AddonInstallation.Inspect(legacyWow).Installed);

                string oldWow = Path.Combine(root, "old-client");
                string oldAddon = Path.Combine(oldWow, "Interface", "AddOns", "Offhand");
                Directory.CreateDirectory(oldAddon);
                File.WriteAllText(Path.Combine(oldAddon, "Offhand_Forever.toc"), "## Interface: 16000\n## X-Offhand-Release: beta.9\n");
                AddonInstallCheck oldInstall = AddonInstallation.Inspect(oldWow);
                Check(!oldInstall.Installed && oldInstall.ReleaseTag == "beta.9"
                    && oldInstall.Reason.Contains("supported Companion protocol"));

                string incompatibleWow = Path.Combine(root, "incompatible-protocol");
                string incompatibleAddon = Path.Combine(incompatibleWow, "Interface", "AddOns", "Offhand");
                Directory.CreateDirectory(incompatibleAddon);
                File.WriteAllText(Path.Combine(incompatibleAddon, "Offhand_Forever.toc"),
                    "## Interface: 16000\n## X-Offhand-Release: beta.25\n## X-Offhand-Companion-Protocol: 2\n## X-Offhand-Companion-Min-Version: 2.2.0-beta.1\n");
                Check(!AddonInstallation.Inspect(incompatibleWow).Installed
                    && AddonInstallation.Inspect(incompatibleWow).Reason.Contains("supports protocol 1"));

                string nestedWow = Path.Combine(root, "nested");
                string nestedAddon = Path.Combine(nestedWow, "Interface", "AddOns", "Offhand", "Offhand");
                Directory.CreateDirectory(nestedAddon);
                File.WriteAllText(Path.Combine(nestedAddon, "Offhand_Forever.toc"), "## Interface: 16000\n");
                AddonInstallCheck nestedInstall = AddonInstallation.Inspect(nestedWow);
                Check(!nestedInstall.Installed && nestedInstall.Reason.Contains("Nested install found"));

                string versionedWow = Path.Combine(root, "versioned");
                string versionedAddon = Path.Combine(versionedWow, "Interface", "AddOns", "Offhand-v2.1.2-beta.13");
                Directory.CreateDirectory(versionedAddon);
                File.WriteAllText(Path.Combine(versionedAddon, "Offhand_Forever.toc"), "## Interface: 16000\n");
                AddonInstallCheck versionedInstall = AddonInstallation.Inspect(versionedWow);
                Check(!versionedInstall.Installed && versionedInstall.Reason.Contains("differently named folder")
                    && versionedInstall.Reason.Contains(versionedAddon));

                string otherClient = Path.Combine(root, "_retail_");
                Directory.CreateDirectory(otherClient);
                AddonInstallCheck siblingInstall = AddonInstallation.Inspect(otherClient);
                Check(!siblingInstall.Installed && siblingInstall.Reason.Contains("different WoW client")
                    && siblingInstall.Reason.Contains(Path.Combine(otherClient, "Interface", "AddOns", "Offhand")));
                Directory.CreateDirectory(Path.GetDirectoryName(account));
                Directory.CreateDirectory(Path.GetDirectoryName(character));
                File.WriteAllText(account, "\r\nOffhandDB = { [\"profiles\"] = { [\"Default\"] = {} } }\n");
                File.WriteAllText(character, "OffhandCharDB = { [\"activeProfile\"] = \"Default\" }\n");
                string bridgeMessage;
                ClientExecutableFixture.Write(wow, "WowB.exe", new Version(1, 60, 1, 7053));
                bool bridgeRefreshed = ForeverStateBridge.TryRefresh(wow, out bridgeMessage);
                if (!bridgeRefreshed) throw new Exception("Forever bridge fixture failed: " + bridgeMessage);
                Check(bridgeRefreshed);
                string bridge = File.ReadAllText(Path.Combine(core, "ForeverState.lua"));
                Check(bridge.Contains("OffhandForeverStateBridgeVersion = \"") &&
                    bridge.Contains("OffhandDB = {") && bridge.Contains("OffhandCharDB = {") &&
                    bridge.Contains("interfaceVersion >= 16000") &&
                    bridge.Contains("offhandForeverRecoveryVersion") &&
                    bridge.Contains("if not consumed then"));
                Check(ForeverStateBridge.TryRefresh(wow, out bridgeMessage) && bridgeMessage.Contains("current"));
                string priorBridge = bridge;
                File.WriteAllText(character, "OffhandCharDB = { [\"activeProfile\"] = \"Other\" }\n");
                Check(ForeverStateBridge.TryRefresh(wow, out bridgeMessage));
                bridge = File.ReadAllText(Path.Combine(core, "ForeverState.lua"));
                Check(bridge != priorBridge && bridge.Contains("\"Other\""));
                string topologyMessage;
                byte[] writtenTopology;
                Check(CompanionTopologyBridge.TryWrite(wow, plan, displays, out topologyMessage, out writtenTopology));
                Check(SpanRollback.SameBytes(writtenTopology, File.ReadAllBytes(Path.Combine(core, "CompanionTopology.lua"))));
                string topology = File.ReadAllText(Path.Combine(core, "CompanionTopology.lua"));
                Check(topology.Contains("mode = \"DUAL_DISPLAY\"") && topology.Contains("companionVersion = \"2.1.9-beta.11\"") && topology.Contains("width = 3440") &&
                    topology.Contains("height = 1080") && topology.Contains("y = 0"));
                Check(CompanionTopologyBridge.IsCurrent(wow, plan, displays));
                var oppositeSplit = MonitorSelection.CreatePlan(@"MONITOR\MAIN\A", null, null,
                    @"MONITOR\MAIN\A", null, true, true, displays);
                Check(splitPlan.Bounds == oppositeSplit.Bounds && splitPlan.MainhandBounds != oppositeSplit.MainhandBounds);
                Check(CompanionTopologyBridge.TryWrite(wow, splitPlan, displays, out topologyMessage));
                string splitKey = CompanionTopologyBridge.LayoutKey(splitPlan, displays);
                string oppositeKey = CompanionTopologyBridge.LayoutKey(oppositeSplit, displays);
                var oppositeBridge = CompanionTopologyBridge.Inspect(wow, oppositeSplit, displays);
                Check(oppositeBridge == CompanionTopologyBridge.BridgeMatch.DifferentLayout);
                Check(!CompanionTopologyBridge.CanConfirmLayout(splitKey, oppositeKey, oppositeBridge));
                Check(!CompanionTopologyBridge.CanConfirmLayout(null, oppositeKey, oppositeBridge));

                string topologyPath = Path.Combine(core, "CompanionTopology.lua");
                File.WriteAllText(topologyPath, System.Text.RegularExpressions.Regex.Replace(
                    File.ReadAllText(topologyPath), @"(?m)^  panelScaleMetadata = .*\r\n", ""));
                var oldBridge = CompanionTopologyBridge.Inspect(wow, splitPlan, displays);
                Check(oldBridge == CompanionTopologyBridge.BridgeMatch.NeedsRefresh);
                Check(CompanionTopologyBridge.CanConfirmLayout(null, splitKey, oldBridge));
                File.WriteAllText(Path.Combine(core, "CompanionTopology.lua"),
                    "-- packaged placeholder\r\nOffhandCompanionTopology = nil\r\n");
                Check(!CompanionTopologyBridge.IsCurrent(wow, plan, displays));
                Check(CompanionTopologyBridge.CanConfirmLayout(splitKey, splitKey,
                    CompanionTopologyBridge.Inspect(wow, splitPlan, displays)));
                Check(CompanionTopologyBridge.TryWrite(wow, plan, displays, out topologyMessage)
                    && CompanionTopologyBridge.IsCurrent(wow, plan, displays));
                Console.WriteLine("PASS: both Companion instance locks, safe display identities, addon layout diagnosis, missing-monitor guard, topology bridge, atomic settings with failure preservation, restore geometry and atomic Forever state generation");
            } finally { if (Directory.Exists(root)) Directory.Delete(root, true); }
        }
    }
}
