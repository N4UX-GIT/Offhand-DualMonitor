using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace Offhand.Companion
{
    internal static class StoreUpdatesTest
    {
        private static int count;
        private static void Check(bool condition, string reason)
        { count++; if (!condition) throw new Exception(reason); }

        private static void VerifyUpdatePulse()
        {
            var flags = BindingFlags.Instance | BindingFlags.NonPublic;
            var type = typeof(CompanionForm);
            using (var form = new CompanionForm())
            {
                var button = (Button)type.GetField("btnCheckUpdates", flags).GetValue(form);
                var timer = type.GetField("updatePulse", flags);
                var apply = type.GetMethod("ApplyStoreUpdateState", flags);
                var run = type.GetMethod("SetUpdatePulseRunning", flags);
                var paint = type.GetMethod("PaintUpdatePulse", flags);
                var bg = button.BackColor;
                var fg = button.ForeColor;
                var border = button.FlatAppearance.BorderColor;
                type.GetField("isStorePackage", flags).SetValue(form, true);
                apply.Invoke(form, new object[] { StoreUpdateState.Available });
                Check(timer.GetValue(form) == null && button.ForeColor != fg && button.FlatAppearance.BorderColor != border,
                    "Hidden dashboard gives a static update cue without a ticking timer");
                var caption = button.Text;
                var bounds = button.Bounds;
                var gold = button.ForeColor;
                // Exercise playback without showing the dashboard or changing Windows preferences.
                run.Invoke(form, new object[] { true });
                var pulse = (System.Windows.Forms.Timer)timer.GetValue(form);
                Check(pulse.Enabled && button.BackColor == bg, "Pulse starts at rest");
                paint.Invoke(form, new object[] { 1.5 });
                Check(button.BackColor != bg && button.FlatAppearance.BorderColor == gold, "Gold peak at half cycle");
                Check(button.Text == caption && button.AccessibleName == caption && button.ForeColor == gold &&
                    button.Bounds == bounds && button.Enabled, "Pulse keeps action, text and geometry steady");
                paint.Invoke(form, new object[] { 3.0 });
                Check(button.BackColor == bg && button.FlatAppearance.BorderColor == border, "Smooth return to rest");
                run.Invoke(form, new object[] { false });
                Check(!pulse.Enabled && button.FlatAppearance.BorderColor == gold, "Motion off retains the static cue");
                foreach (var state in new[] { StoreUpdateState.NoUpdate, StoreUpdateState.Unavailable, StoreUpdateState.NotChecked })
                {
                    apply.Invoke(form, new object[] { StoreUpdateState.Available });
                    run.Invoke(form, new object[] { true });
                    Check(pulse.Enabled && timer.GetValue(form) == pulse, "Resume reuses the timer");
                    apply.Invoke(form, new object[] { state });
                    Check(!pulse.Enabled && button.BackColor == bg && button.ForeColor == fg &&
                        button.FlatAppearance.BorderColor == border, "Clear stale update styling for " + state);
                }
                type.GetField("isStorePackage", flags).SetValue(form, false);
                var setAvailable = type.GetMethod("SetUpdateAvailable", flags);
                ((System.Windows.Forms.Timer)type.GetField("monitorTimer", flags).GetValue(form)).Stop();
                type.GetField("isMonitoring", flags).SetValue(form, false);
                type.GetField("startupIntroductionScheduled", flags).SetValue(form, true);
                form.ShowInTaskbar = false;
                form.Opacity = 0;
                setAvailable.Invoke(form, new object[] { true });
                form.Show();
                object[] preference = { 0x1042u, 0u, false, 0u };
                bool motion = !SystemInformation.HighContrast &&
                    (bool)type.GetMethod("SystemParametersInfoW", BindingFlags.Static | BindingFlags.NonPublic)
                        .Invoke(null, preference) && (bool)preference[2];
                Check(pulse.Enabled == motion, "Shown portable dashboard follows Windows motion preference");
                if (motion)
                {
                    var elapsed = Stopwatch.StartNew();
                    while (button.BackColor == bg && elapsed.ElapsedMilliseconds < 1500)
                    {
                        Application.DoEvents();
                        Thread.Sleep(10);
                    }
                    Check(button.BackColor != bg, "Real Windows timer animates the button");
                    bool sawPeak = false, returned = false;
                    while (elapsed.ElapsedMilliseconds < 4100 && !returned)
                    {
                        Application.DoEvents();
                        // Accept a near-peak tick even when CI skips the exact 1500 ms frame.
                        if (Math.Abs(button.FlatAppearance.BorderColor.R - gold.R) <= 5) sawPeak = true;
                        if (sawPeak && elapsed.ElapsedMilliseconds > 2400 &&
                            Math.Abs(button.BackColor.R - bg.R) <= 2) returned = true;
                        Thread.Sleep(10);
                    }
                    Check(returned && pulse.Enabled, "Real timer reaches gold and returns to rest");
                }
                form.Hide();
                Check(!pulse.Enabled, "Hiding to tray stops playback");
                form.Show();
                Check(pulse.Enabled == motion, "Restoring from tray respects motion preference");
                form.Dispose();
                Check(!pulse.Enabled, "Closing the dashboard stops playback");
            }
        }

        private static async Task VerifyAsync(string directory)
        {
            var now = new DateTime(2026, 11, 9, 5, 0, 0, DateTimeKind.Utc);
            string path = Path.Combine(directory, "StoreUpdateCheck.ini");
            var cache = new StoreUpdateCache(path, "2.1.5.1");
            Check(cache.Cached(now) == StoreUpdateState.NotChecked, "Missing cache must not mean up-to-date");
            Check(cache.TryClaim(now), "First check should be allowed");
            Check(StoreUpdateCache.Interval == TimeSpan.FromHours(6), "Quiet checks use six hours");
            Check(cache.LastAttemptUtc(now) == now, "Claim records the attempt time before a result");
            Check(!cache.TryClaim(now.AddHours(6).AddTicks(-1)), "Restarts must retain the full six-hour throttle");
            cache.Complete(now, StoreUpdateState.Available);
            Check(new StoreUpdateCache(path, "2.1.5.1").Cached(now.AddHours(1)) == StoreUpdateState.Available,
                "Available indicator should survive a restart");
            var upgraded = new StoreUpdateCache(path, "2.1.7.1");
            Check(upgraded.Cached(now) == StoreUpdateState.NotChecked && !upgraded.TryClaim(now.AddHours(1)),
                "Upgrade clears old badge without resetting the throttle");
            Check(cache.Cached(now.AddHours(6).AddTicks(-1)) == StoreUpdateState.Available, "Result stays valid until six hours");
            Check(cache.Cached(now.AddHours(6)) == StoreUpdateState.NotChecked, "Status expires exactly at six hours");
            Check(cache.LastAttemptUtc(now.AddHours(6)) == now, "Expired results retain the true last attempt time");
            Check(cache.TryClaim(now.AddHours(6)), "A resident tray app may recheck at six hours");
            cache.Complete(now, StoreUpdateState.Available);
            Check(cache.Cached(now.AddHours(6)) == StoreUpdateState.NotChecked, "Old completion must not replace a later claim");
            cache.Complete(now.AddHours(6), StoreUpdateState.Unavailable);
            Check(cache.Cached(now.AddHours(6)) == StoreUpdateState.Unavailable, "Failure must not report up-to-date");
            Check(!cache.TryClaim(now.AddHours(12).AddTicks(-1)), "Failure must also retain six-hour throttle");
            Check(cache.Cached(now.AddYears(-1)) == StoreUpdateState.NotChecked, "Implausible future timestamp is invalid");
            using (var locked = new FileStream(path + ".lock", FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None))
            {
                bool denied = false;
                try { cache.TryClaim(now.AddDays(2)); } catch (IOException) { denied = true; }
                Check(denied, "Concurrent claim must fail closed");
            }
            File.WriteAllText(path, "Build=2.1.5.1\nAttemptUtc=bad\nState=Available\n");
            Check(!cache.LastAttemptUtc(now).HasValue, "Corrupt timestamp must not be shown as a real check");
            Check(cache.Cached(now) == StoreUpdateState.NotChecked && cache.TryClaim(now), "Corrupt cache can recover");
            cache.Complete(now, StoreUpdateState.NoUpdate);
            Check(cache.Cached(now) == StoreUpdateState.NoUpdate, "Empty successful query has its own state");
            File.WriteAllText(path, new string('x', 5000));
            Check(cache.Cached(now) == StoreUpdateState.NotChecked, "Oversized cache is ignored");
            File.WriteAllText(path, "Build=2.1.5.1\nAttemptUtc=" + now.AddHours(-7).ToString("o") + "\nState=NoUpdate\n");
            Check(upgraded.TryClaim(now), "Old daily-cache users become eligible after six hours without a reset");
            string localTime = now.ToLocalTime().ToString("g", System.Globalization.CultureInfo.CurrentCulture);
            Check(CompanionDistribution.StoreUpdateDetails(StoreUpdateState.NoUpdate, now).Contains("Last checked: " + localTime),
                "Completed checks expose their local timestamp");
            Check(CompanionDistribution.StoreUpdateDetails(StoreUpdateState.Unavailable, now).Contains("Last attempted: " + localTime),
                "Failure time is an attempt, not a successful check");
            Check(CompanionDistribution.StoreUpdateDetails(StoreUpdateState.NotChecked, now).Contains("Last attempted:"),
                "Interrupted or expired results do not claim a completed check");
            Check(CompanionDistribution.StoreUpdateDetails(StoreUpdateState.NotChecked, null).Contains("No Store check recorded yet"),
                "First run has no invented check time");
            Check(CompanionDistribution.StoreUpdateTip(StoreUpdateState.Available, now).Contains(localTime)
                && CompanionDistribution.UpdateHelpText(true).Contains("six hours")
                && CompanionDistribution.PrivacyNetworkText(true).Contains("six hours"), "Tooltip, Help and privacy agree with cadence");

            int calls = 0;
            var result = await StoreUpdateCheck.RunAsync(token => {
                calls++; return Task.FromResult(StoreUpdateState.Available);
            }, 1000, CancellationToken.None);
            Check(result == StoreUpdateState.Available && calls == 1, "Available query");
            result = await StoreUpdateCheck.RunAsync(token => Task.FromResult(StoreUpdateState.NoUpdate), 1000, CancellationToken.None);
            Check(result == StoreUpdateState.NoUpdate, "No-update query");
            result = await StoreUpdateCheck.RunAsync(token => { throw new IOException("offline"); }, 1000, CancellationToken.None);
            Check(result == StoreUpdateState.Unavailable, "Offline must be non-fatal");
            var fault = new TaskCompletionSource<StoreUpdateState>(); fault.SetException(new InvalidOperationException("Store service unavailable"));
            result = await StoreUpdateCheck.RunAsync(token => fault.Task, 1000, CancellationToken.None);
            Check(result == StoreUpdateState.Unavailable, "Async Store failure must be observed");
            var late = new TaskCompletionSource<StoreUpdateState>(); bool cancelled = false;
            var clock = Stopwatch.StartNew();
            result = await StoreUpdateCheck.RunAsync(token => { token.Register(() => cancelled = true); return late.Task; }, 50, CancellationToken.None);
            Check(result == StoreUpdateState.Unavailable && cancelled && clock.ElapsedMilliseconds < 3000,
                "Timeout must finish even if the provider ignores cancellation");
            late.SetException(new IOException("late provider fault"));
            using (var lifetime = new CancellationTokenSource())
            {
                lifetime.Cancel();
                result = await StoreUpdateCheck.RunAsync(token => { calls++; return late.Task; }, 1000, lifetime.Token);
                Check(result == StoreUpdateState.Unavailable && calls == 1, "Disposed owner must not start a query");
            }
            Check(!StoreUpdateCheck.Eligible(false), "Portable must not call Store");
#if UI_PREVIEW
            Check(!StoreUpdateCheck.Eligible(true), "UI preview must not call Store");
#else
            Check(StoreUpdateCheck.Eligible(true), "Production Store package should be eligible");
#endif
            foreach (StoreUpdateState state in Enum.GetValues(typeof(StoreUpdateState)))
            {
                Check(CompanionDistribution.UpdateButtonText(false, state) == "Check for Updates", "Portable wording is unchanged");
                Check(CompanionDistribution.UpdateButtonText(true, state) == (state == StoreUpdateState.Available ? "Update available…" : "Store Updates"), "Store action state");
            }
            Check(CompanionDistribution.StoreUpdateTip(StoreUpdateState.Unavailable).Contains("unavailable"), "Failure explanation in tooltip");
        }

        [STAThread]
        public static void Main()
        {
            string directory = Path.Combine(Path.GetTempPath(), "Offhand-StoreUpdates-" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(directory);
            try
            {
                VerifyAsync(directory).GetAwaiter().GetResult();
                var staticFlags = BindingFlags.Static | BindingFlags.NonPublic;
                typeof(CompanionForm).GetField("configPath", staticFlags).SetValue(null, Path.Combine(directory, "FixtureConfig.ini"));
                typeof(CompanionForm).GetField("publicConfigPath", staticFlags).SetValue(null, Path.Combine(directory, "FixtureConfig.ini"));
                VerifyUpdatePulse();
                foreach (float factor in new[] { 1f, 1.25f, 1.5f, 1.75f, 2f })
                {
                    var flags = BindingFlags.Instance | BindingFlags.NonPublic;
                    var formType = typeof(CompanionForm);
                    // Do not show the form or start its OnShown scheduler. Only
                    // inject Store routing for the passive presentation checks.
                    using (var form = new CompanionForm())
                    {
                        formType.GetField("isStorePackage", flags).SetValue(form, true);
                        form.CreateControl(); form.Scale(new SizeF(factor, factor)); form.PerformLayout();
                        var button = (Button)formType.GetField("btnCheckUpdates", flags).GetValue(form);
                        var info = (Label)formType.GetField("lblStoreUpdateInfo", flags).GetValue(form);
                        var uiCache = new StoreUpdateCache(Path.Combine(directory, "ui-cache.ini"), "2.1.7.1");
                        var attempted = DateTime.UtcNow.AddMinutes(-10);
                        Check(uiCache.TryClaim(attempted) || uiCache.LastAttemptUtc(DateTime.UtcNow).HasValue, "UI fixture has a recorded attempt");
                        formType.GetField("storeUpdateCache", flags).SetValue(form, uiCache);
                        form.SelectDashboardPage(true);
                        var tray = (ToolStripMenuItem)formType.GetField("itemCheckUpdates", flags).GetValue(form);
                        var bounds = form.Bounds; var buttonBounds = button.Bounds;
                        var apply = formType.GetMethod("ApplyStoreUpdateState", flags);
                        foreach (StoreUpdateState state in Enum.GetValues(typeof(StoreUpdateState)))
                        {
                            apply.Invoke(form, new object[] { state });
                            Check(button.Enabled && button.AccessibleName == button.Text, "Status remains an accessible action");
                            Check(TextRenderer.MeasureText(button.Text, button.Font).Width + 12 <= button.Width,
                                "Update caption must fit at " + factor);
                            Check(form.Bounds == bounds && button.Bounds == buttonBounds, "Notification must not resize dashboard");
                            Check(tray.Text.Contains("available") == (state == StoreUpdateState.Available), "Tray agrees with passive button");
                            Check(info.Text.Contains("Last ") && info.AccessibleDescription.Contains("local time"), "Visible and accessible check time");
                            Check(info.Left >= 0 && info.Right <= info.Parent.ClientSize.Width && info.Bottom <= info.Parent.ClientSize.Height,
                                "Update status fits Advanced at " + factor);
                            Check(TextRenderer.MeasureText(info.Text, info.Font, new Size(info.Width, int.MaxValue),
                                TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix).Height <= info.Height, "Status wraps without clipping");
                        }
                        formType.GetField("isStorePackage", flags).SetValue(form, false);
                    }
                }
                var instanceFlags = BindingFlags.Instance | BindingFlags.NonPublic;
                var typeOfForm = typeof(CompanionForm);
                var shown = typeOfForm.GetMethod("OnShown", instanceFlags);
                using (var form = new CompanionForm())
                {
                    int queries = 0;
                    typeOfForm.GetField("storeUpdateQuery", instanceFlags).SetValue(form,
                        new Func<IntPtr, CancellationToken, Task<StoreUpdateState>>((window, token) => {
                            queries++; return Task.FromResult(StoreUpdateState.Available);
                        }));
                    shown.Invoke(form, new object[] { EventArgs.Empty });
                    Check(typeOfForm.GetField("storeUpdateTimer", instanceFlags).GetValue(form) == null, "Portable OnShown must not schedule");
                    typeOfForm.GetField("isStorePackage", instanceFlags).SetValue(form, true);
                    shown.Invoke(form, new object[] { EventArgs.Empty });
                    var timer = (System.Windows.Forms.Timer)typeOfForm.GetField("storeUpdateTimer", instanceFlags).GetValue(form);
#if UI_PREVIEW
                    Check(timer == null && queries == 0, "Preview OnShown must not schedule");
#else
                    Check(timer != null && timer.Interval == 30000 && queries == 0, "Store startup only schedules a delayed check");
                    typeof(System.Windows.Forms.Timer).GetMethod("OnTick", instanceFlags).Invoke(timer, new object[] { EventArgs.Empty });
                    Check(queries == 1 && timer.Interval > 5 * 60 * 60 * 1000 && timer.Interval <= 6 * 60 * 60 * 1000,
                        "Completed check reschedules at six-hour cadence");
                    var button = (Button)typeOfForm.GetField("btnCheckUpdates", instanceFlags).GetValue(form);
                    Check(button.Text == "Update available…", "Real timer completion updates passive UI");
                    typeof(System.Windows.Forms.Timer).GetMethod("OnTick", instanceFlags).Invoke(timer, new object[] { EventArgs.Empty });
                    Check(queries == 1, "Repeated timer callbacks cannot bypass cache throttle");
#endif
                    typeOfForm.GetField("isStorePackage", instanceFlags).SetValue(form, false);
                }
#if !UI_PREVIEW
                typeOfForm.GetField("configPath", staticFlags).SetValue(null, Path.Combine(directory, "Shutdown", "FixtureConfig.ini"));
                var delayed = new TaskCompletionSource<StoreUpdateState>(); bool stopped = false;
                using (var form = new CompanionForm())
                {
                    typeOfForm.GetField("isStorePackage", instanceFlags).SetValue(form, true);
                    typeOfForm.GetField("storeUpdateQuery", instanceFlags).SetValue(form,
                        new Func<IntPtr, CancellationToken, Task<StoreUpdateState>>((window, token) => {
                            token.Register(() => stopped = true); return delayed.Task;
                        }));
                    shown.Invoke(form, new object[] { EventArgs.Empty });
                    var timer = (System.Windows.Forms.Timer)typeOfForm.GetField("storeUpdateTimer", instanceFlags).GetValue(form);
                    var button = (Button)typeOfForm.GetField("btnCheckUpdates", instanceFlags).GetValue(form);
                    typeof(System.Windows.Forms.Timer).GetMethod("OnTick", instanceFlags).Invoke(timer, new object[] { EventArgs.Empty });
                    form.Dispose(); delayed.SetResult(StoreUpdateState.Available);
                    Application.DoEvents();
                    Check(stopped && button.Text == "Store Updates", "Disposed dashboard cancels work and ignores late availability");
                }
#endif
                // Real local Windows metadata binding, not a mocked Store query.
                try
                {
                    var type = Type.GetType("Windows.Services.Store.StoreContext, Windows, ContentType=WindowsRuntime", true);
                    var method = type.GetMethod("GetAppAndOptionalStorePackageUpdatesAsync");
                    var adapter = StoreUpdateRuntime.TaskAdapter(method.ReturnType.GetGenericArguments()[0]);
                    Check(adapter != null && typeof(Task).IsAssignableFrom(adapter.ReturnType), "OS async projection must bind");
                    using (var owner = new Form())
                    {
                        var handle = owner.Handle;
                        object context = type.GetMethod("GetDefault").Invoke(null, null);
                        var ownerInterface = typeof(StoreUpdateRuntime).GetNestedType("IInitializeWithWindow", BindingFlags.NonPublic);
                        ownerInterface.GetMethod("Initialize").Invoke(context, new object[] { handle });
                        Check(true, "StoreContext accepts the actual desktop owner window");
                    }
                }
                catch (Exception error)
                {
                    // Server CI can lack Store activation. Do not disguise an
                    // incorrect interface, signature or unexpected HRESULT.
                    while (error is TargetInvocationException && error.InnerException != null) error = error.InnerException;
                    if (!(error is FileNotFoundException) && !(error is TypeLoadException)
                        && !(error is PlatformNotSupportedException)
                        && error.HResult != unchecked((int)0x80040154) && error.HResult != unchecked((int)0x80070032)) throw;
                    Console.WriteLine("SKIP: native Store binding unavailable on this OS (0x" + error.HResult.ToString("X8") + ").");
                }
                Console.WriteLine("PASS: " + count + " Store update cache, timing, cancellation, routing and OS binding checks (no availability request made).");
            }
            finally { Directory.Delete(directory, true); }
        }
    }
}
