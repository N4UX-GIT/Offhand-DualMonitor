using System;
using System.Drawing;
namespace Offhand.Companion {
    internal static class ClassicGraphicsRecoveryTest {
        private static int count;
        private static void Check(bool value, string name) { count++; if (!value) throw new Exception(name); }
        private static readonly Rectangle Span = new Rectangle(-1440,-1114,4000,2560);
        private static readonly IntPtr Handle = new IntPtr(123);
        private static readonly DateTime Start = new DateTime(2026,10,24,18,42,50,DateTimeKind.Utc);
        private static ClassicGraphicsRecovery Policy(bool mainhand = false) {
            var p = new ClassicGraphicsRecovery(Handle,Span,new Size(2114,1353),"same-plan", mainhand);
            var healthy = Reset(); healthy.Bounds=Span; healthy.Client=Span.Size; healthy.Style=0x140B0000;
            Check(!p.Observe(healthy,"same-plan",Start.AddSeconds(-4),true) && !p.Confirmed,"initial span must wait");
            Check(!p.Observe(healthy,"same-plan",Start.AddSeconds(-2),true) && p.Confirmed,"stable span must confirm before arming");
            return p;
        }
        private static ClassicGraphicsRecovery.Observation Reset() {
            return new ClassicGraphicsRecovery.Observation {Handle=Handle,
                Bounds=new Rectangle(216,12,2128,1367),Client=new Size(2114,1353),
                Region=new Rectangle(0,0,4000,2560),Style=0x140F0000,Usable=true};
        }
        private static bool Poll(ClassicGraphicsRecovery p, ClassicGraphicsRecovery.Observation o, int seconds) {
            return p.Observe(o,"same-plan",Start.AddSeconds(seconds),true);
        }
        public static void Main() {
            var padded = new Rectangle(-1440, -1114, 5440, 4225);
            var visible = new Rectangle(0, 0, 4000, 2560);
            var original = Reset();
            original.Bounds = new Rectangle(padded.Location, original.Bounds.Size);
            var aimRecovery = new ClassicGraphicsRecovery(Handle, padded, original.Client, "aim", true, visible);
            Check(aimRecovery.MatchesStrandedReset(original), "controller aim reset retains the visible two-display clip");
            original.Region = new Rectangle(Point.Empty, padded.Size);
            Check(!aimRecovery.MatchesStrandedReset(original), "unclipped padding cannot attest to controller aim ownership");
            var mixed = new MonitorSelection.Plan {
                MainhandBounds = new Rectangle(0, 0, 2560, 1440),
                WorkspaceBounds = new Rectangle(2560, 0, 1920, 1080),
                Bounds = new Rectangle(0, 0, 4480, 1440)
            };
            Size previous = mixed.MainhandBounds.Size;
            Check(StandardRespanCheck.ShouldWatch(true, false, false, true, mixed, previous), "first manual Forever span is observed");
            Check(!StandardRespanCheck.ShouldWatch(false, false, false, true, mixed, previous)
                && !StandardRespanCheck.ShouldWatch(true, true, false, true, mixed, previous)
                && !StandardRespanCheck.ShouldWatch(true, false, true, true, mixed, previous)
                && !StandardRespanCheck.ShouldWatch(true, false, false, false, mixed, previous)
                && !StandardRespanCheck.ShouldWatch(true, false, false, true, mixed, mixed.Bounds.Size), "automatic, remote, trial, other clients and already-sized spans keep their own paths");
            mixed.SplitSingle = true;
            Check(!StandardRespanCheck.ShouldWatch(true, false, false, true, mixed, previous), "single-display split is excluded");
            mixed.SplitSingle = false; mixed.PartialSecondary = true;
            Check(!StandardRespanCheck.ShouldWatch(true, false, false, true, mixed, previous), "custom layout is excluded");
            Check(StandardRespanCheck.Waiting(true, false, 5000) && StandardRespanCheck.Waiting(false, false, 6001)
                && !StandardRespanCheck.Waiting(false, false, StandardRespanCheck.SettleMilliseconds), "first-span transient can return to a healthy span before the deadline");
            Check(!StandardRespanCheck.Waiting(true, true, 5000) && StandardRespanCheck.Waiting(false, true, 5000), "only the verified explicit Restore baseline can act on an early exact reset");
            var snapback = Reset();
            var restored = new Size(2114,1353);
            Func<bool> matches = () => StandardRespanCheck.MatchesReset(snapback, Handle, Span, restored);
            Check(!matches(), "a reset at a different location must not trigger a Standard re-span reminder");
            snapback.Bounds = new Rectangle(Span.Location, restored);
            snapback.Client = new Size(2100,1339);
            Check(matches(),
                "observed Forever reset retains the span origin and clip with restored outer dimensions");
            var guard = Policy(true);
            Check(!Poll(guard,snapback,75) && Poll(guard,snapback,78),
                "a settled reset at the invisible span origin after the startup timer requests Mainhand restore");
            guard = Policy(true);
            Check(!Poll(guard,Reset(),75) && !Poll(guard,Reset(),78) && guard.Spent,
                "a normal-sized window already moved to Mainhand is left alone");
            var work = new Rectangle(0,0,2560,1400);
            var safe = new Rectangle(215,0,2130,1392);
            Check(RestoreGeometry.Fit(safe,work)==safe && work.Contains(RestoreGeometry.Fit(snapback.Bounds,work)),
                "keep a valid pre-span position and fit an invalid one onto selected Mainhand");
            snapback.Handle = new IntPtr(456);
            Check(!matches(), "a replacement window cannot trigger the original reminder");
            snapback.Handle = Handle;
            snapback.Region = Rectangle.Empty;
            Check(!matches(), "a normal window without span clipping must not trigger the reminder");
            snapback.Region = new Rectangle(Point.Empty, Span.Size);
            snapback.Usable = false;
            Check(!matches(), "an unusable window must not trigger the reminder");
            snapback.Usable = true;
            snapback.Bounds = Span;
            snapback.Client = Span.Size;
            snapback.Style = 0x140B0000;
            Check(!matches(), "a healthy borderless span must not trigger the reminder");
            Check(CompanionForm.GraphicsRecoveryEnabled,"test build gate must be enabled");
            string config = (string)typeof(CompanionForm).GetField("configPath",
                System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static).GetValue(null);
            string publicConfig = (string)typeof(CompanionForm).GetField("publicConfigPath",
                System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static).GetValue(null);
            Check(CompanionForm.GraphicsRecoveryTestBuild
                ? config != publicConfig && config.EndsWith("TestConfig.ini") : config == publicConfig,
                "only recovery experiments use isolated test settings");
#if FOREVER_GRAPHICS_RECOVERY_TEST
            Check(CompanionForm.ForeverGraphicsRecoveryEnabled && !CompanionForm.RetailGraphicsRecoveryEnabled
                && CompanionForm.FullVersion.Contains("FOREVER GRAPHICS TEST 5"),"Forever candidate must be distinct");
#elif RETAIL_GRAPHICS_RECOVERY_TEST
            Check(CompanionForm.RetailGraphicsRecoveryEnabled && CompanionForm.FullVersion.Contains("RETAIL GRAPHICS TEST 4"),"Retail candidate must be distinct");
#elif CLASSIC_GRAPHICS_RECOVERY_TEST
            Check(!CompanionForm.RetailGraphicsRecoveryEnabled && CompanionForm.FullVersion.Contains("CLASSIC GRAPHICS TEST 3"),"Classic candidate must be distinct");
#else
            Check(!CompanionForm.GraphicsRecoveryTestBuild && !CompanionForm.FullVersion.Contains("TEST"),
                "ordinary runtime must not inherit test identity");
            Check(CompanionForm.IsRecoveryClient(@"C:\Games\_anniversary_"), "production Anniversary eligibility");
            Check(CompanionForm.IsRecoveryClient(@"C:\Games\_RETAIL_\"), "production Retail eligibility");
            foreach (string path in new string[] { @"C:\Games\_classic_era_", @"C:\Games\_forever_", @"C:\Games\_classic_", @"C:\Games\_ptr_", @"C:\Games\_beta_", @"C:\Games\Wrath", null })
                Check(!CompanionForm.IsRecoveryClient(path), "unaccepted clients do not arm production recovery");
#endif
            string eligible =
#if FOREVER_GRAPHICS_RECOVERY_TEST
                @"C:\Games\_forever_";
#elif CLASSIC_GRAPHICS_RECOVERY_TEST
                @"C:\Games\_anniversary_";
#else
                @"C:\Games\_retail_";
#endif
            Check(CompanionForm.CanArmRecovery(eligible, true, false, Handle, new Size(2114,1353), Span.Size),
                "a Companion-applied manual or auto span may arm after stable verification");
            Check(!CompanionForm.CanArmRecovery(eligible, false, false, Handle, new Size(2114,1353), Span.Size),
                "manual span during pause cannot arm recovery");
            Check(!CompanionForm.CanArmRecovery(eligible, true, true, Handle, new Size(2114,1353), Span.Size),
                "recovery operation cannot replace its rate-limit history");
            Check(!CompanionForm.CanArmRecovery(eligible, true, false, Handle, Span.Size, Span.Size),
                "adopted existing spans without original size cannot arm");
            Check(!CompanionForm.CanArmRecovery(eligible, true, false, IntPtr.Zero, new Size(2114,1353), Span.Size),
                "missing HWND cannot arm");
            Check(!CompanionForm.CanArmRecovery(eligible, true, false, Handle, Size.Empty, Span.Size),
                "unknown original size cannot arm");
            Check(!CompanionForm.CanArmRecovery(eligible, true, false, Handle, new Size(2114,1353), Size.Empty),
                "invalid target size cannot arm");
            Check(ClassicGraphicsRecovery.IsSupportedClient(@"D:\Games\_retail_",true),"Retail test scope");
            Check(!ClassicGraphicsRecovery.IsSupportedClient(@"C:\Games\_anniversary_",true),"Retail candidate excludes Classic");
            Check(!ClassicGraphicsRecovery.IsSupportedClient(@"D:\Games\_retail_",false),"Classic candidate excludes Retail");
            Check(ClassicGraphicsRecovery.IsSupportedClient(@"C:\Games\_FOREVER_\", ClassicGraphicsRecovery.ClientScope.Forever),"Forever path is case insensitive with trailing separator");
            foreach (var path in new string[] {@"C:\Games\_retail_",@"C:\Games\_anniversary_",@"C:\Games\_classic_era_",
                @"C:\Games\_classic_",@"C:\Games\_ptr_",@"C:\Games\_beta_",@"C:\Games\_forever_beta_",@"C:\Games\Wrath",null})
                Check(!ClassicGraphicsRecovery.IsSupportedClient(path, ClassicGraphicsRecovery.ClientScope.Forever),"Forever scope must not infer other clients");
            Check(!ClassicGraphicsRecovery.IsSupportedClient(@"C:\Games\_forever_",ClassicGraphicsRecovery.ClientScope.Retail),"Retail scope excludes Forever");
            Check(!ClassicGraphicsRecovery.IsSupportedClient(@"C:\Games\_forever_",ClassicGraphicsRecovery.ClientScope.Classic),"Classic scope excludes Forever");
            Check(!ClassicGraphicsRecovery.IsSupportedClient(@"C:\Games\_retail_",(ClassicGraphicsRecovery.ClientScope)99),"unknown scope cannot opt in");
            Check(!RenderResizeHandshake.Allowed(true) && !RenderResizeHandshake.Allowed(false),
                "Recovery and ordinary builds must exclude the experimental resize nudge");
            Check(ClassicGraphicsRecovery.IsClassicClient(@"C:\Games\_anniversary_"),"Anniversary scope");
            Check(ClassicGraphicsRecovery.IsClassicClient(@"C:\Games\_classic_era_\"),"Era scope");
            foreach (var path in new string[] {@"C:\Games\_retail_",@"C:\Games\_forever_",@"C:\Games\_classic_beta_",null})
                Check(!ClassicGraphicsRecovery.IsClassicClient(path),"exclude untested clients");
            var p=Policy(); var o=Reset();
            Check(!Poll(p,o,0) && !Poll(p,o,1),"wait for stable geometry");
            Check(Poll(p,o,2),"captured signature must recover");
            Check(p.InFlight && !Poll(p,o,10),"no second attempt while recovery is in flight");
            p=Policy(); o=Reset(); o.Bounds=Span; o.Client=Span.Size; o.Style=0x140B0000;
            Check(!Poll(p,o,0) && !Poll(p,o,8) && !p.Spent,"no writes to healthy span");
            p=Policy(); o=Reset(); o.Usable=false;
            Check(!Poll(p,o,0) && !Poll(p,o,10),"hung/minimized window must not recover");
            o.Usable=true; Check(!Poll(p,o,11) && Poll(p,o,13),"require settling again after unusable window");
            p=Policy(); o=Reset(); o.Handle=new IntPtr(456);
            Check(!Poll(p,o,0) && p.Spent,"recreated or different window disarms");
            p=Policy(); Check(!p.Observe(Reset(),"changed-plan",Start,true) && p.Spent,"display/role changes disarm");
            p=Policy(); Check(!p.Observe(Reset(),"same-plan",Start,false) && p.Spent,"paused monitoring disarms");
            p=Policy(); Check(!p.Observe(null,"same-plan",Start,true) && p.Spent,"unreadable window disarms");
            p=Policy(); o=Reset(); o.Region=Rectangle.Empty;
            Check(!Poll(p,o,0) && !Poll(p,o,2) && p.Spent,"ordinary restored window is not stale clipping");
            p=Policy(); o=Reset(); o.Style=0x140B0000;
            Check(!Poll(p,o,0) && !Poll(p,o,2),"borderless move must not recover");
            p=Policy(); o=Reset(); o.Client=new Size(1800,1200);
            Check(!Poll(p,o,0) && !Poll(p,o,2) && p.Spent,"manual resize must not recover");
            p=Policy(); o=Reset(); Check(!Poll(p,o,0),"first observation"); o.Bounds.Offset(1,0);
            Check(!Poll(p,o,2) && !Poll(p,o,3) && Poll(p,o,4),"changing geometry restarts settle delay");
            p=new ClassicGraphicsRecovery(Handle,Span,Span.Size,"same-plan");
            o=Reset(); Check(!Poll(p,o,0) && !Poll(p,o,2),"unknown pre-span client must not be guessed");
            p=new ClassicGraphicsRecovery(Handle,Span,new Size(2114,1353),"same-plan");
            Check(!Poll(p,Reset(),0) && !Poll(p,Reset(),2) && p.Spent && !p.Confirmed,
                "failed initial span cannot arm recovery from a transient successful readback");
            p=Policy(); o=Reset(); o.Bounds=new Rectangle(-1440,-1114,2114,1353); o.Client=new Size(2100,1339);
            Check(!Poll(p,o,0) && Poll(p,o,2),"captured outer-size fallback must tolerate nonclient border accounting");
            // A successful request must remain healthy throughout cooldown.
            p=Policy(); o=Reset(); Poll(p,o,0); Check(Poll(p,o,2),"first repeated-reset attempt");
            p.CompleteAttempt(true,Start.AddSeconds(3));
            var healthy=Reset(); healthy.Bounds=Span; healthy.Client=Span.Size; healthy.Style=0x140B0000;
            Check(!Poll(p,healthy,4) && p.Rearming && !p.Armed,"start post-recovery verification");
            Check(!Poll(p,healthy,8) && p.Rearming,"stable geometry cannot bypass cooldown");
            Check(!Poll(p,healthy,13) && p.Armed,"stable recovered span re-arms after cooldown");
            Check(!Poll(p,o,14) && Poll(p,o,16),"second reset recovers without manual span");
            p.CompleteAttempt(false,Start.AddSeconds(17));
            Check(p.Spent && !Poll(p,o,40),"native recovery failure must never auto-retry");

            p=Policy(); Poll(p,o,0); Poll(p,o,2); p.CompleteAttempt(true,Start.AddSeconds(3));
            Poll(p,healthy,4); Poll(p,o,10); Poll(p,healthy,12);
            Check(!Poll(p,healthy,15) && p.Rearming,"unstable span restarts healthy interval");
            Check(!Poll(p,healthy,16) && p.Armed,"continuous healthy interval required");

            p=Policy(); Poll(p,o,0); Poll(p,o,2); p.CompleteAttempt(true,Start.AddSeconds(3));
            Check(!Poll(p,o,24) && p.Spent && p.StopReason=="stability check failed",
                "an asynchronous reset after apparent success must stop instead of looping");
            p=Policy(); Poll(p,o,0); Poll(p,o,2); p.CompleteAttempt(true,Start.AddSeconds(3));
            Poll(p,healthy,4);
            Check(!Poll(p,healthy,24) && p.Spent,
                "a delayed callback cannot re-arm beyond the verification deadline");
            p=Policy(); Poll(p,o,0); Poll(p,o,2); p.CompleteAttempt(true,Start.AddSeconds(3));
            Check(!p.Observe(healthy,"same-plan",Start.AddSeconds(4),false) && p.Spent,
                "Pause during cooldown permanently cancels the arm");
            p=Policy(); Poll(p,o,0); Poll(p,o,2); p.CompleteAttempt(true,Start.AddSeconds(3));
            Check(!p.Observe(healthy,"different-plan",Start.AddSeconds(4),true) && p.Spent,
                "display changes during cooldown cancel recovery");
            p=Policy();
            for(int t=0;t<60;t+=20) {
                Check(!Poll(p,o,t) && Poll(p,o,t+2),"limited successful attempt");
                p.CompleteAttempt(true,Start.AddSeconds(t+3)); Poll(p,healthy,t+4); Poll(p,healthy,t+14);
                Check(p.Armed,"each accepted attempt must re-arm safely");
            }
            Check(!Poll(p,o,60) && !Poll(p,o,62) && p.Spent && p.StopReason=="attempt limit",
                "fourth automatic attempt within five minutes must latch off");
            Check(!Poll(p,o,600),"attempt-limit pause requires explicit manual action");
            p=Policy(); Poll(p,o,0); Poll(p,o,2); p.CompleteAttempt(true,Start.AddSeconds(3));
            Poll(p,healthy,4); Poll(p,healthy,14);
            Check(!Poll(p,o,302) && Poll(p,o,304),"attempt history expires after five minutes");
            Console.WriteLine("PASS: {0} client-scope recovery gate, exact captured signature, settling, cooldown/re-arm, rate-limit and ownership guards",count);
        }
    }
}
