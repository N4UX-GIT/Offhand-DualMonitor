using System;
using System.Diagnostics;
using System.Reflection;
using System.Threading;
using System.Windows.Forms;

namespace Offhand.Companion
{
    internal static class ClientSelectionTest
    {
        private static int checks;

        private static void Check(bool value, string label)
        {
            if (!value) throw new Exception(label);
            checks++;
        }

        private static WoWClientWindow Client(int pid, long started, int handle, string title)
        {
            return new WoWClientWindow(pid, started, new IntPtr(handle), title, "Wow");
        }

        private sealed class TestWindow : Form
        {
            protected override bool ShowWithoutActivation { get { return true; } }
        }

        internal static void ShowTestWindow()
        {
            using (var form = new TestWindow { Text = "Offhand test client" })
                Application.Run(form);
        }

        private static WoWClientWindow StartWindow(System.Collections.Generic.List<Process> children, string processName, string executable = null)
        {
            var child = Process.Start(new ProcessStartInfo(executable ?? Assembly.GetExecutingAssembly().Location, "--test-client-window")
                { UseShellExecute = false, CreateNoWindow = true });
            children.Add(child);
            var timer = Stopwatch.StartNew();
            while (child.MainWindowHandle == IntPtr.Zero && !child.HasExited && timer.ElapsedMilliseconds < 10000)
            {
                Thread.Sleep(50);
                child.Refresh();
            }
            Check(!child.HasExited && child.MainWindowHandle != IntPtr.Zero, "Test client opened a real window");
            return new WoWClientWindow(child.Id, child.StartTime.ToUniversalTime().Ticks, child.MainWindowHandle,
                child.MainWindowTitle, processName ?? child.ProcessName);
        }

        // This read-only test reopens only processes launched by the fixture. It never starts the Companion dashboard.
        internal static void NativeResolution()
        {
            var children = new System.Collections.Generic.List<Process>();
            try
            {
                var clients = new WoWClientWindow[2];
                for (int i = 0; i < clients.Length; i++)
                    clients[i] = StartWindow(children, null);
                var selection = new WoWClientSelection();
                selection.Select(clients[1]);
                var chosen = selection.Resolve(clients, true);
                var replacement = new WoWClientWindow(chosen.Pid, chosen.StartedUtcTicks,
                    clients[0].Handle, chosen.Title, chosen.ProcessName);
                Check(chosen.SameProcess(replacement) && !chosen.SameWindow(replacement),
                    "A changed handle identifies a replacement window in the same client process");
                var reusedPid = new WoWClientWindow(chosen.Pid, chosen.StartedUtcTicks + 1,
                    chosen.Handle, chosen.Title, chosen.ProcessName);
                Check(!chosen.SameProcess(reusedPid), "A reused PID is a different client process");
                using (var live = CompanionForm.OpenLiveClient(chosen))
                    Check(live != null && live.Id == children[1].Id && live.MainWindowHandle == clients[1].Handle,
                        "Companion reopens exactly the selected process and window");
                using (var wrong = CompanionForm.OpenLiveClient(new WoWClientWindow(chosen.Pid, chosen.StartedUtcTicks,
                    clients[0].Handle, chosen.Title, chosen.ProcessName)))
                    Check(wrong == null, "Companion refuses a window belonging to another running PID");
                using (var wrong = CompanionForm.OpenLiveClient(new WoWClientWindow(chosen.Pid, chosen.StartedUtcTicks + 1,
                    chosen.Handle, chosen.Title, chosen.ProcessName)))
                    Check(wrong == null, "Companion refuses a PID with another creation time");
                var restored = new WoWClientWindow(chosen.Pid, chosen.StartedUtcTicks, chosen.Handle, chosen.Title, "Ascension");
                selection.Select(restored);
                selection.WatchCoARelaunch();
                var ambiguous = new WoWClientSelection();
                ambiguous.Select(restored);
                ambiguous.WatchCoARelaunch();
                var deselected = new WoWClientSelection();
                deselected.Select(restored);
                deselected.WatchCoARelaunch();
                deselected.Select(null);
                children[1].CloseMainWindow();
                Check(children[1].WaitForExit(5000), "Selected test client exited");
                using (var stale = CompanionForm.OpenLiveClient(chosen))
                    Check(stale == null && !children[0].HasExited, "Companion never returns the sibling after the selected client exits");
                selection.Resolve(new WoWClientWindow[0], false);
                var sibling = new WoWClientWindow(clients[0].Pid, clients[0].StartedUtcTicks, clients[0].Handle, "", "Ascension");
                Check(selection.FollowCoARelaunch(new[] { sibling }, 1) == null, "An overlapping instance is not a relaunch");
                string executable = Assembly.GetExecutingAssembly().Location;
                var otherInstall = System.IO.Directory.CreateDirectory(System.IO.Path.Combine(System.IO.Path.GetDirectoryName(executable), "other"));
                string otherExe = System.IO.Path.Combine(otherInstall.FullName, System.IO.Path.GetFileName(executable));
                System.IO.File.Copy(executable, otherExe);
                var different = StartWindow(children, "Ascension", otherExe);
                Check(selection.FollowCoARelaunch(new[] { different }, 1) == null, "The same executable name in another install is not followed");
                children[2].CloseMainWindow();
                Check(children[2].WaitForExit(5000), "Other install exited");
                var launch = StartWindow(children, "Ascension");
                ambiguous.Resolve(new[] { launch }, true);
                Check(ambiguous.FollowCoARelaunch(new[] { launch }, 2) == null
                    && ambiguous.FollowCoARelaunch(new[] { launch }, 1) == null, "Ambiguous launches require a choice even after a sibling closes");
                Check(deselected.FollowCoARelaunch(new[] { launch }, 1) == null, "Explicit deselection cancels following");
                Check(selection.Resolve(new[] { launch }, true) == null && launch.SameWindow(selection.FollowCoARelaunch(new[] { launch }, 1)),
                    "A fresh launch of the restored executable becomes the selected window");
                Console.WriteLine("PASS: native client identity and same-install CoA relaunch checks");
            }
            finally
            {
                foreach (var child in children)
                {
                    using (child)
                    {
                        if (!child.HasExited && (!child.CloseMainWindow() || !child.WaitForExit(3000))) child.Kill();
                        child.WaitForExit();
                    }
                }
            }
        }

        internal static void Main()
        {
            var first = Client(100, 1, 50, "World of Warcraft");
            var second = Client(200, 2, 60, "World of Warcraft");
            var third = Client(300, 3, 70, "World of Warcraft");
            var none = new WoWClientWindow[0];
            var selection = new WoWClientSelection();
            Check(selection.Resolve(none, false) == null, "No window before any client starts");
            Check(first.SameWindow(selection.Resolve(new[] { first }, true)), "A single client can be used automatically");
            Check(selection.Resolve(new[] { first, second }, true) == null, "A second client requires an explicit choice");

            selection = new WoWClientSelection();
            selection.Resolve(new[] { first }, true);
            selection.Pin();
            Check(first.SameWindow(selection.Resolve(new[] { third, first, second }, true)),
                "A client spanned before its siblings launch stays pinned");
            Check(selection.Resolve(new[] { second, third }, true) == null, "A missing pinned client has no replacement");
            Check(selection.Resolve(new[] { third }, true) == null, "The last remaining sibling cannot inherit a pinned span");

            selection = new WoWClientSelection();
            selection.Resolve(new[] { first }, true);
            Check(selection.Resolve(new[] { second }, true) == null, "A different sole client cannot inherit an automatic selection");
            selection.Select(null);
            Check(selection.Resolve(new[] { first }, true) == null, "An explicit deselection stays empty");
            selection.Resolve(none, false);
            Check(selection.Resolve(new[] { first }, true) == null, "An explicit deselection survives a zero-client interval");

            selection = new WoWClientSelection();
            Check(selection.Resolve(new[] { first, second, third }, true) == null, "Three identical titles cannot pick a target");
            selection.Select(second);
            var renamed = Client(200, 2, 60, "WoW - Main");
            Check(renamed.SameWindow(selection.Resolve(new[] { third, renamed, first }, true)),
                "The chosen client survives reorder and title changes");
            Check(selection.Resolve(new[] { first }, true) == null, "Closing the chosen client never switches to the remaining client");

            foreach (var replacement in new[] {
                Client(201, 2, 60, "World of Warcraft"), // HWND in a different process
                Client(200, 4, 60, "World of Warcraft"), // recycled PID and HWND
                Client(200, 2, 61, "World of Warcraft")  // new window in the same process
            })
            {
                selection.Select(second);
                Check(selection.Resolve(new[] { replacement }, true) == null, "Reused identities require a new selection");
                selection.Select(replacement);
                Check(replacement.SameWindow(selection.Resolve(new[] { first, replacement }, true)),
                    "An explicitly reselected replacement can be used");
            }

            selection = new WoWClientSelection();
            selection.Resolve(new[] { first }, true);
            selection.Pin();
            Check(selection.Resolve(none, true) == null, "Closing the pinned window while its process exits waits before auto-selecting");
            Check(selection.Resolve(none, false) == null, "No window remains once every WoW process exits");
            Check(second.SameWindow(selection.Resolve(new[] { second }, true)),
                "A fresh sole launch auto-selects after all WoW processes previously exited");
            selection.Resolve(none, false);
            Check(selection.Resolve(new[] { second, third }, true) == null,
                "Two simultaneous launches after a zero-process reset still require an explicit choice");

            // A fast restart can look like an existing second client outliving the first.
            // The launch delay alone cannot resolve that ambiguity.
            selection = new WoWClientSelection();
            selection.Resolve(new[] { first }, true);
            selection.Pin();
            selection.Resolve(none, true);
            for (int poll = 0; poll < 10; poll++)
                Check(selection.Resolve(new[] { second }, true) == null,
                    "Without an observed stop, repeated polls cannot transfer the pinned selection");
            selection.Select(second);
            Check(second.SameWindow(selection.Resolve(new[] { second }, true)),
                "Choosing the replacement manually clears the wait");
            selection.Pin();
            selection.Resolve(none, true);
            selection.Resolve(none, false);
            Check(third.SameWindow(selection.Resolve(new[] { third }, true)),
                "An observed stop resets a manually chosen and pinned client for the next launch");

            selection = new WoWClientSelection();
            selection.Select(first);
            Check(selection.Resolve(none, false) == null, "An explicitly selected client clears once all WoW processes exit");
            Check(second.SameWindow(selection.Resolve(new[] { second }, true)),
                "A fresh sole launch auto-selects after an explicitly selected client exited completely");
            selection.Select(second);
            selection.Resolve(none, false);
            Check(selection.Resolve(new[] { second, third }, true) == null,
                "Two launches after an explicitly selected client exited still require an explicit choice");

            var shown = WoWClientSelection.NextShownClient(null, first, true);
            Check(first.SameWindow(shown), "NextShownClient remembers the active selected client");
            var shownWhileExiting = WoWClientSelection.NextShownClient(shown, null, true);
            Check(first.SameWindow(shownWhileExiting),
                "NextShownClient retains the closed client while another or exiting WoW process remains");
            Check(WoWClientSelection.PickerPrompt(none, null, shownWhileExiting) == "PID 100 closed · choose a client",
                "PickerPrompt reports a closed client while another WoW process remains");
            var shownWhenStopped = WoWClientSelection.NextShownClient(shownWhileExiting, null, false);
            Check(shownWhenStopped == null, "NextShownClient clears lastShownClient once no WoW process remains");
            Check(WoWClientSelection.PickerPrompt(none, null, shownWhenStopped) == "Waiting for a WoW window…",
                "PickerPrompt returns to Waiting for a WoW window once no WoW process remains");
            var replacedFirst = Client(100, 1, 51, "World of Warcraft");
            Check(WoWClientSelection.PickerPrompt(new[] { replacedFirst }, null, shown)
                == "Window replaced · select PID 100 to span again",
                "PickerPrompt identifies a replaced window handle on the same running process");
            Check(WoWClientSelection.PickerPrompt(new[] { first, second }, null, null)
                == "Choose a WoW client (2 available)",
                "PickerPrompt lists available client count when multiple clients exist with no prior selection");
            Check(WoWClientSelection.PickerPrompt(new[] { first }, first, shown) == "No client selected",
                "PickerPrompt uses No client selected as the index 0 option while a client is selected");

            Console.WriteLine("PASS: " + checks + " WoW client selection checks");
        }
    }
}
