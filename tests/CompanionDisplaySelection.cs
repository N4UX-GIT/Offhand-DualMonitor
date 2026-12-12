using System;
using System.Collections.Generic;
using System.Drawing;

namespace Offhand.Companion
{
    internal static class DisplaySelectionTest
    {
        private static int checks;
        private static void Check(bool value, string label)
        {
            checks++;
            if (!value) throw new Exception(label);
        }
        private static void Reject(Action action, string expected)
        {
            try { action(); }
            catch (InvalidOperationException error)
            {
                Check(error.Message.IndexOf(expected, StringComparison.OrdinalIgnoreCase) >= 0,
                    "Wrong error: " + error.Message);
                return;
            }
            throw new Exception("Expected refusal: " + expected);
        }
        private static List<MonitorSelection.Display> Pair()
        {
            return new List<MonitorSelection.Display> {
                new MonitorSelection.Display { Index=0, DeviceName="DISPLAY1", StableId="INTERFACE-A",
                    Bounds=new Rectangle(0,0,2560,1440), Primary=true },
                new MonitorSelection.Display { Index=1, DeviceName="DISPLAY2", StableId="INTERFACE-B",
                    Bounds=new Rectangle(-1440,0,1440,2560) }
            };
        }
        private static MonitorSelection.Plan Plan(List<MonitorSelection.Display> displays,
            string identities, string mainhand, bool split)
        {
            return MonitorSelection.CreatePlan(identities, "DISPLAY1|DISPLAY2", null,
                mainhand, "DISPLAY1", split, false, displays);
        }
        [STAThread]
        internal static void Main(string[] args)
        {
            if (args.Length >= 1 && args[0] == "--test-client-window")
            {
                ClientSelectionTest.ShowTestWindow();
                return;
            }
            ClientSelectionTest.Main();
            ClientSelectionTest.NativeResolution();
            ActivePathCases();
            FeedbackCases();
            var pair = Pair();
            var plan = Plan(pair, "INTERFACE-A|INTERFACE-B", "INTERFACE-B", false);
            Check(plan.Indices.Length == 2 && plan.MainhandIndex == 1, "Distinct pair/Mainhand");
            Check(plan.MainhandBounds == pair[1].Bounds, "Mainhand geometry preserved");
            pair.Reverse();
            Check(Plan(pair, "INTERFACE-A|INTERFACE-B", "INTERFACE-B", false).MainhandIndex == 0,
                "Enumeration reorder must preserve physical Mainhand");
            pair[0].DeviceName = "DISPLAY1";
            pair[1].DeviceName = "DISPLAY2";
            Check(Plan(pair, "INTERFACE-A|INTERFACE-B", "INTERFACE-B", false).MainhandIndex == 0,
                "Windows device renumbering must preserve physical Mainhand");

            pair = Pair();
            pair[1].StableId = "interface-a";
            Reject(() => Plan(pair, "INTERFACE-A|INTERFACE-A", "INTERFACE-A", false), "same monitor identity");
            Reject(() => Plan(pair, "INTERFACE-A|INTERFACE-A", "INTERFACE-A", true), "same monitor identity");
            Check(MonitorSelection.HasDisconnectedSavedDisplay("INTERFACE-A", null, pair),
                "Ambiguity must stop unattended spanning");
            Check(MonitorSelection.RecoveryDisplay("INTERFACE-A", "DISPLAY2", pair) == pair[0],
                "Ambiguous physical role recovers safely to primary");
            Reject(() => MonitorSelection.CreatePlan(null, "DISPLAY1|DISPLAY2", null,
                "INTERFACE-A", "DISPLAY1", false, false, pair), "Mainhand monitor identity is ambiguous");

            pair = Pair();
            Reject(() => Plan(pair, "INTERFACE-A|interface-a", "INTERFACE-A", false), "duplicate identities");
            Reject(() => Plan(pair, "INTERFACE-A|MISSING", "INTERFACE-A", false), "disconnected");
            Reject(() => Plan(pair, "INTERFACE-A|INTERFACE-B", "MISSING", false), "Mainhand display is unavailable");
            Reject(() => Plan(pair, "INTERFACE-A", "INTERFACE-B", true), "Mainhand display is unavailable");
            Reject(() => Plan(pair, "INTERFACE-A", "INTERFACE-A", false), "exactly two displays");
            Check(Plan(pair, "INTERFACE-A", "INTERFACE-A", true).SplitSingle, "Explicit single display split");
            pair.Add(new MonitorSelection.Display { Index=2, DeviceName="DISPLAY3", StableId="INTERFACE-C",
                Bounds=new Rectangle(2560,0,1920,1080) });
            Reject(() => Plan(pair, "INTERFACE-A|INTERFACE-B|INTERFACE-C", "INTERFACE-A", false), "exactly two displays");
            // An unchecked duplicate must not make a checked physical identity
            // appear unambiguous and permit roles to change after hotplug.
            pair[2].StableId = "INTERFACE-A";
            Reject(() => Plan(pair, "INTERFACE-A|INTERFACE-B", "INTERFACE-A", false), "same monitor identity");

            pair = Pair();
            pair[1].StableId = null;
            Reject(() => Plan(pair, "INTERFACE-A|INTERFACE-B", "INTERFACE-A", false), "disconnected");
            Check(MonitorSelection.HasDisconnectedSavedDisplay("INTERFACE-A|INTERFACE-B", null, pair),
                "Missing interface must stop unattended spanning");

            var settings = new Dictionary<string,string> {
                {"DisplayIdentityVersion","1"}, {"MonitorIdentities","OLD-ID|OLD-ID"},
                {"MainhandIdentity","OLD-ID"}, {"MonitorDevices","DISPLAY1|DISPLAY2"},
                {"MainhandDevice","DISPLAY2"}
            };
            Check(!MonitorSelection.HasStableIdentitySettings(settings), "Beta 20 requires review");
            settings["MonitorIdentities"] = "INTERFACE-A|INTERFACE-B";
            settings["MainhandIdentity"] = "INTERFACE-B";
            Check(!MonitorSelection.HasStableIdentitySettings(settings), "New strings cannot promote version 1");
            Check(settings["MonitorDevices"] == "DISPLAY1|DISPLAY2" && settings["MainhandDevice"] == "DISPLAY2",
                "Review detection must retain device preferences");
            settings["DisplayIdentityVersion"] = "2";
            Check(MonitorSelection.HasStableIdentitySettings(settings), "Reviewed current settings accepted");
            settings["MonitorIdentities"] = "INTERFACE-A|interface-a";
            Check(!MonitorSelection.HasStableIdentitySettings(settings), "Duplicate current settings rejected");
            settings["MonitorIdentities"] = "INTERFACE-A";
            Check(!MonitorSelection.HasStableIdentitySettings(settings), "Mainhand must belong to selection");
            settings["MonitorIdentities"] = "";
            Check(!MonitorSelection.HasStableIdentitySettings(settings), "Empty settings rejected");
            settings["MonitorIdentities"] = "INTERFACE-A|INTERFACE-B";
            settings["DisplayIdentityVersion"] = "99";
            Check(!MonitorSelection.HasStableIdentitySettings(settings), "Unknown schema cannot auto-span");
            settings.Remove("DisplayIdentityVersion");
            Check(!MonitorSelection.HasStableIdentitySettings(settings), "Partial save cannot auto-span");
            WorkspaceCases();
            DisplayOrderingCases();
            Console.WriteLine("PASS: " + checks + " display identity, selection feedback, migration, workspace/profile, ambiguity and reconnect checks");
        }

        private static void DisplayOrderingCases()
        {
            // Secondary \\.\DISPLAY2 physically on the left, Primary \\.\DISPLAY1 on the right:
            // Screen.AllScreens often returns \\.\DISPLAY2 first; SortDisplays must align
            // Companion's Display 1 / Display 2 numbering with Windows' GDI device order.
            var raw = new List<MonitorSelection.Display>
            {
                new MonitorSelection.Display { Index = 0, DeviceName = @"\\.\DISPLAY2", StableId = "INTERFACE-B",
                    FriendlyName = "Side Monitor", Bounds = new Rectangle(-1920, 0, 1920, 1080), Primary = false },
                new MonitorSelection.Display { Index = 1, DeviceName = @"\\.\DISPLAY1", StableId = "INTERFACE-A",
                    FriendlyName = "Main Monitor", Bounds = new Rectangle(0, 0, 1920, 1080), Primary = true },
            };
            var sorted = MonitorSelection.SortDisplays(raw);
            Check(sorted.Count == 2 && sorted[0].DeviceName == @"\\.\DISPLAY1" && sorted[0].Index == 0 && sorted[0].Primary,
                @"\\.\DISPLAY1 primary on right must sort as Display 1 (Index 0)");
            Check(sorted[1].DeviceName == @"\\.\DISPLAY2" && sorted[1].Index == 1 && !sorted[1].Primary,
                @"\\.\DISPLAY2 secondary on left must sort as Display 2 (Index 1)");
            Check(CompanionUi.DisplayName(sorted[0], 0) == "Display 1: 1920 x 1080 — Main Monitor (primary)",
                "DisplayName includes trimmed friendly name and primary indicator");
            Check(CompanionUi.DisplayName(sorted[1], 1) == "Display 2: 1920 x 1080 — Side Monitor",
                "DisplayName includes trimmed friendly name for secondary display");
            Check(CompanionForm.FormatMonitorCheckLabel(sorted[0], 0) == "Display 1: 1920x1080 (Primary)",
                "Checklist label stays concise and never truncates resolution");
            Check(CompanionForm.FormatMonitorCheckLabel(sorted[1], 1) == "Display 2: 1920x1080",
                "Checklist label stays concise for secondary display");
            Check(CompanionForm.FormatMainhandLabel(sorted[0], 0) == "Display 1 — 1920x1080 (Primary)",
                "Mainhand collapsed label includes Primary without truncating resolution");
            Check(CompanionForm.FormatMainhandLabel(sorted[1], 1) == "Display 2 — 1920x1080",
                "Mainhand collapsed label stays concise for secondary display");
            Check(CompanionForm.FormatMainhandDropDownLabel(sorted[0], 0) == "Display 1 (Primary) — Main Monitor (1920x1080)",
                "Mainhand expanded dropdown label includes Primary and friendly name");
            Check(CompanionForm.FormatMainhandDropDownLabel(sorted[1], 1) == "Display 2 — Side Monitor (1920x1080)",
                "Mainhand expanded dropdown label includes friendly name for secondary display");
            Check(CompanionForm.FormatDisplayTooltip(sorted[0], 0) == @"Display 1 (Primary) — Main Monitor (1920 × 1080, \\.\DISPLAY1)",
                "Display tooltip exposes full monitor model, resolution, primary flag, and Windows device");

            // Numeric sort handles gaps and multi-digit ordinals (DISPLAY2 before DISPLAY10),
            // and places unknown/non-GDI names after numbered displays with primary tie-breaker.
            var gapped = MonitorSelection.SortDisplays(new List<MonitorSelection.Display>
            {
                new MonitorSelection.Display { DeviceName = "custom-secondary", Primary = false },
                new MonitorSelection.Display { DeviceName = @"\\.\DISPLAY10", Primary = false },
                new MonitorSelection.Display { DeviceName = @"\\.\DISPLAY4", Primary = false },
                new MonitorSelection.Display { DeviceName = "custom-primary", Primary = true },
                new MonitorSelection.Display { DeviceName = @"\\.\DISPLAY2", Primary = false },
            });
            Check(gapped[0].DeviceName == @"\\.\DISPLAY2" && gapped[0].Index == 0
                && gapped[1].DeviceName == @"\\.\DISPLAY4" && gapped[1].Index == 1
                && gapped[2].DeviceName == @"\\.\DISPLAY10" && gapped[2].Index == 2
                && gapped[3].DeviceName == "custom-primary" && gapped[3].Index == 3
                && gapped[4].DeviceName == "custom-secondary" && gapped[4].Index == 4,
                "SortDisplays orders GDI ordinals numerically and keeps deterministic tie-breakers");

            // FriendlyName propagates through DisplayIdentity.Resolve from active paths.
            var paths = new List<DisplayIdentity.ActivePath>
            {
                new DisplayIdentity.ActivePath { Device = @"\\.\DISPLAY1", Identity = "INTERFACE-A", FriendlyName = "  DELL U2723QE  " },
            };
            var resolved = DisplayIdentity.Resolve(@"\\.\DISPLAY1", paths, new List<DisplayIdentity.Child>(), null);
            Check(resolved.Identity == "INTERFACE-A" && resolved.FriendlyName == "DELL U2723QE",
                "DisplayIdentity.Resolve preserves trimmed monitor friendly name");
        }

        private static void FeedbackCases()
        {
            var pair = Pair();
            var selected = new List<int> { 0, 1 };
            Check(DisplaySelectionFeedback.Inspect(pair, selected, 0).Code == "IDENTITY_BINDINGS_PRESENT", "Complete feedback is not span authorization");
            Check(DisplaySelectionFeedback.Inspect(pair, new List<int>(), 0).Code == "NO_CHECKED_DISPLAYS", "Unchecked selection is not a Windows failure");
            Check(DisplaySelectionFeedback.Inspect(pair, selected, -1).Code == "MAINHAND_NOT_SELECTED", "Empty Mainhand is a selection error");
            Check(DisplaySelectionFeedback.Inspect(pair, new List<int> { 1 }, 0).Code == "MAINHAND_NOT_CHECKED", "Unchecked Mainhand is explicit");
            Check(DisplaySelectionFeedback.Inspect(pair, new List<int> { 0, 9 }, 0).Code == "SELECTION_UNAVAILABLE", "Stale control index is explained");
            Check(DisplaySelectionFeedback.Inspect(null, selected, 0).Code == "SELECTION_UNAVAILABLE", "Unavailable controls do not blame a driver");
            pair[1].StableId = " "; pair[1].IdentityDetail = "Active monitor target name query failed: 5";
            var missing = DisplaySelectionFeedback.Inspect(pair, selected, 0);
            Check(missing.Code == "MISSING_MONITOR_IDENTITY" && missing.Message.Contains("Display 2 (1440x2560)")
                && missing.Message.Contains(pair[1].IdentityDetail)
                && missing.Message.Contains("Copy Display Diagnostics"), "Missing identity shows the affected screen, lookup result and evidence action");
            Check(pair[1].StableId == " " && selected.Count == 2, "Feedback cannot repair identities or edit selection");
            pair[0].StableId = null;
            Check(DisplaySelectionFeedback.Inspect(pair, selected, 0).Message.Contains("Display 1 (2560x1440)"), "Missing Mainhand identity is not an empty dropdown");
            pair = Pair(); pair[1].StableId = "interface-a";
            Check(DisplaySelectionFeedback.Inspect(pair, selected, 0).Code == "AMBIGUOUS_MONITOR_IDENTITY", "Ambiguous identities remain distinct from missing IDs");
            pair = Pair(); pair.Add(new MonitorSelection.Display { Index = 2, DeviceName = "DISPLAY3", StableId = "interface-a" });
            Check(DisplaySelectionFeedback.Inspect(pair, selected, 0).Code == "AMBIGUOUS_MONITOR_IDENTITY", "Unchecked collision remains ambiguous");
            var failedPath = new List<DisplayIdentity.ActivePath> { new DisplayIdentity.ActivePath {
                Device = "DISPLAY1", Detail = "Active monitor target name query failed: 5" } };
            var failed = DisplayIdentity.Resolve("DISPLAY1", failedPath, new List<DisplayIdentity.Child> {
                new DisplayIdentity.Child { Identity = "STALE" } }, null);
            Check(failed.Identity == null && failed.Detail == failedPath[0].Detail, "Raw target failure retained without falling back to a stale child");

            // Exercise actual UI capture/confirmation without constructing a
            // running Companion, showing a modal, or touching public settings.
            if (RemoteDesktop.Read() != RemoteDesktop.State.Local)
                throw new Exception("Selection feedback fixture requires a local Windows session");
            GuardFeedbackCase("INTERFACE-A", "INTERFACE-B", true, true, "IDENTITY_BINDINGS_PRESENT", null);
            GuardFeedbackCase("INTERFACE-A", null, true, true, "MISSING_MONITOR_IDENTITY", "Display 2");
            GuardFeedbackCase(null, "INTERFACE-B", true, true, "MISSING_MONITOR_IDENTITY", "Display 1");
            GuardFeedbackCase("INTERFACE-A", "INTERFACE-B", false, true, "MAINHAND_NOT_SELECTED", "No Mainhand display");
            GuardFeedbackCase("INTERFACE-A", "INTERFACE-B", true, false, "NO_CHECKED_DISPLAYS", "No displays are checked");
        }

        private static void CheckWorkspaceDiagnostics(Func<List<MonitorSelection.Display>, MonitorSelection.Plan, string> report)
        {
            var displays = Pair();
            displays[0].Bounds = new Rectangle(0, 0, 3840, 2160);
            displays[1].Bounds = new Rectangle(-1440, -403, 1440, 2560);
            var settings = new Dictionary<string, string> {
                {"DisplayIdentityVersion", "2"}, {"MonitorIdentities", "INTERFACE-A|INTERFACE-B"},
                {"MainhandIdentity", "INTERFACE-A"}, {"SecondaryAreaEnabled", "True"},
                {"SecondaryAreaIdentity", "INTERFACE-B"}, {"SecondaryMonitorWidth", "1440"},
                {"SecondaryMonitorHeight", "2560"}, {"SecondaryAreaX", "0"}, {"SecondaryAreaY", "403"},
                {"SecondaryAreaWidth", "1440"}, {"SecondaryAreaHeight", "2157"}
            };
            foreach (int gap in new[] { 0, 12, 72 })
            {
                int height = 2157 - gap;
                settings["SecondaryAreaHeight"] = height.ToString();
                var plan = MonitorSelection.CreatePlan(settings, displays);
                string detail = report(displays, plan);
                Check(plan.Bounds == new Rectangle(-1440, 0, 5280, 2160) && detail.Contains("3 px apart")
                    && detail.Contains("Planned workspace 1 (Display 2, physical px): left=0, top=403, width=1440, height="
                        + height + "; desktop X=-1440, Y=0; bottom margin=" + gap + " px"),
                    "Report the selected portrait area separately from the 3 px monitor offset and window size");
            }

            settings["SecondaryAreaX"] = "40";
            settings["SecondaryAreaY"] = "100";
            settings["SecondaryAreaWidth"] = "1400";
            settings["SecondaryAreaHeight"] = "2000";
            string inset = report(displays, MonitorSelection.CreatePlan(settings, displays));
            Check(inset.Contains("left=40, top=100, width=1400, height=2000; desktop X=-1400, Y=-303; bottom margin=460 px"),
                "Editor offsets stay relative to the display when both desktop coordinates are negative");

            var stacked = WorkspaceLayoutPresets.SingleDisplay(displays[0], "stacked", new string('a', 32), "Stacked");
            var saved = WorkspaceLayoutSettings.Save(new Dictionary<string, string>(), stacked, displays);
            string areas = report(displays, MonitorSelection.CreatePlan(saved, displays));
            Check(areas.Contains("Planned workspace 1 (Display 1, physical px): left=0, top=0, width=960, height=1080; desktop X=0, Y=0; bottom margin=1080 px")
                && areas.Contains("Planned workspace 2 (Display 1, physical px): left=0, top=1080, width=960, height=1080; desktop X=0, Y=1080; bottom margin=0 px"),
                "Stacked workspaces each use their own bottom edge on the same display");
            Check(!report(displays, Plan(displays, "INTERFACE-A|INTERFACE-B", "INTERFACE-A", false)).Contains("Planned workspace"),
                "Returning to a standard plan clears custom geometry");
        }

        private static void GuardFeedbackCase(string gameIdentity, string workspaceIdentity, bool mainhandSelected,
            bool checkedDisplays, string code, string expectedError)
        {
            const System.Reflection.BindingFlags fields = System.Reflection.BindingFlags.Instance
                | System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.NonPublic;
            var settingsField = typeof(CompanionForm).GetField("appSettings", System.Reflection.BindingFlags.Static | System.Reflection.BindingFlags.NonPublic);
            var pathField = typeof(CompanionForm).GetField("configPath", System.Reflection.BindingFlags.Static | System.Reflection.BindingFlags.NonPublic);
            object originalSettings = settingsField.GetValue(null), originalPath = pathField.GetValue(null);
            string sentinel = System.IO.Path.GetTempFileName();
            System.IO.File.WriteAllText(sentinel, "selection feedback sentinel");
            try
            {
                var settings = new Dictionary<string, string>();
                settingsField.SetValue(null, settings); pathField.SetValue(null, sentinel);
                var form = (CompanionForm)System.Runtime.Serialization.FormatterServices.GetUninitializedObject(typeof(CompanionForm));
                typeof(CompanionForm).GetField("remoteState", fields).SetValue(form, RemoteDesktop.State.Local);
                typeof(CompanionForm).GetField("classicRecovery", fields).SetValue(form, new Dictionary<int, ClassicGraphicsRecovery>());
                var pair = Pair(); pair[0].StableId = gameIdentity; pair[1].StableId = workspaceIdentity;
                pair[1].IdentityDetail = "Active monitor target name query failed: 5";
                typeof(CompanionForm).GetField("uiDisplays", fields).SetValue(form, pair);
                typeof(CompanionForm).GetField("clientSelection", fields).SetValue(form, new WoWClientSelection());
                using (var list = new System.Windows.Forms.CheckedListBox())
                using (var combo = new System.Windows.Forms.ComboBox())
                {
                    list.Items.Add("Display 1", checkedDisplays); list.Items.Add("Display 2", checkedDisplays);
                    var choiceType = typeof(CompanionForm).GetNestedType("DisplayChoice", System.Reflection.BindingFlags.NonPublic);
                    object choice = Activator.CreateInstance(choiceType, true);
                    choiceType.GetField("Index", fields).SetValue(choice, 0);
                    choiceType.GetField("DeviceName", fields).SetValue(choice, "DISPLAY1");
                    choiceType.GetField("StableId", fields).SetValue(choice, gameIdentity);
                    choiceType.GetField("Label", fields).SetValue(choice, "Display 1");
                    combo.Items.Add(choice); if (mainhandSelected) combo.SelectedIndex = 0;
                    typeof(CompanionForm).GetField("clbMonitors", fields).SetValue(form, list);
                    typeof(CompanionForm).GetField("cmbMainhand", fields).SetValue(form, combo);
                    typeof(CompanionForm).GetMethod("SaveDisplaySettingsFromControls", fields).Invoke(form, new object[] { false });
                    var before = new Dictionary<string, string>(settings);
                    var confirm = typeof(CompanionForm).GetMethod("ConfirmStableDisplayIdentity", fields);
                    if (expectedError != null)
                    {
                        try { confirm.Invoke(form, new object[] { false }); throw new Exception("Automatic span bypassed confirmation"); }
                        catch (System.Reflection.TargetInvocationException ex)
                        {
                            Check(ex.InnerException is InvalidOperationException && ex.InnerException.Message.Contains("before automatic spanning"), "Automatic confirmation guard remains authoritative");
                        }
                    }
                    try
                    {
                        object result = confirm.Invoke(form, new object[] { true });
                        Check(expectedError == null && !(bool)result, "Valid identities must retain existing confirmation behavior");
                    }
                    catch (System.Reflection.TargetInvocationException ex)
                    {
                        Check(expectedError != null && ex.InnerException is InvalidOperationException
                            && ex.InnerException.Message.Contains(expectedError) && ex.InnerException.Message.Contains("No span was applied."),
                            "Wrong selection refusal: " + ex.InnerException.Message);
                    }
                    Same(before, settings, "Feedback must preserve pending settings");
                    Check(System.IO.File.ReadAllText(sentinel) == "selection feedback sentinel", "Feedback must not write preferences");
                    var report = typeof(CompanionForm).GetMethod("DisplaySelectionDiagnosticText", fields);
                    string text = (string)report.Invoke(form, new object[] { pair, "fixture plan rejection" });
                    Check(text.Contains("Selection status: " + code) && text.Contains("Saved plan validation: fixture plan rejection"), "Copy diagnostics preserves selection classification and planner refusal");
                    Check(text.Contains("Checked display count: " + (checkedDisplays ? 2 : 0))
                        && text.Contains("bounds=") && text.Contains(pair[1].IdentityDetail), "Diagnostics expose selection, topology and lookup reason");
                    if (workspaceIdentity == null) Check(text.Contains("identity=<missing>"), "Missing identities are explicitly marked");
                    using (var modes = new System.Windows.Forms.Label())
                    using (var warning = new System.Windows.Forms.Label())
                    using (var scale = new System.Windows.Forms.Label())
                    using (var alignment = new System.Windows.Forms.Label())
                    {
                        typeof(CompanionForm).GetField("lblColorModes", fields).SetValue(form, modes);
                        typeof(CompanionForm).GetField("lblColorWarning", fields).SetValue(form, warning);
                        typeof(CompanionForm).GetField("lblScaleInfo", fields).SetValue(form, scale);
                        typeof(CompanionForm).GetField("lblDisplayAlignment", fields).SetValue(form, alignment);
                        var refresh = typeof(CompanionForm).GetMethod("RefreshColorStatus", fields);
                        if (expectedError == null)
                        {
                            var plan = Plan(pair, "INTERFACE-A|INTERFACE-B", "INTERFACE-A", false);
                            refresh.Invoke(form, new object[] { pair, plan, null });
                            string confirmed = (string)typeof(CompanionForm).GetField("colorDiagnostics", fields).GetValue(form);
                            Check(alignment.Text == "" && confirmed.Contains("top edges align"),
                                "Copied diagnostics describe an aligned pair without prompting a display change");
                            var offsetPair = Pair();
                            offsetPair[1].Bounds = new Rectangle(-1440, 50, 1440, 2560);
                            var offsetPlan = Plan(offsetPair, "INTERFACE-A|INTERFACE-B", "INTERFACE-A", false);
                            refresh.Invoke(form, new object[] { offsetPair, offsetPlan, null });
                            confirmed = (string)typeof(CompanionForm).GetField("colorDiagnostics", fields).GetValue(form);
                            Check(alignment.Text.Contains("adds 50 px") && confirmed.Contains(alignment.Text),
                                "Setup and copied diagnostics explain the extra height of an offset pair");
                            CheckWorkspaceDiagnostics((displays, selectedPlan) => {
                                refresh.Invoke(form, new object[] { displays, selectedPlan, null });
                                return (string)typeof(CompanionForm).GetField("colorDiagnostics", fields).GetValue(form);
                            });
                        }
                        refresh.Invoke(form, new object[] { pair, null, "fixture plan rejection" });
                        Check(alignment.Text == "", "Discard guidance when there is no confirmed display pair");
                        string copied = (string)typeof(CompanionForm).GetField("colorDiagnostics", fields).GetValue(form);
                        Check(copied.Contains("Selection status: " + code) && copied.Contains("fixture plan rejection")
                            && modes.Text.Contains("Copy Display Diagnostics"), "Unconfirmed layout still exposes actionable copy diagnostics");
                    }
                    if (!checkedDisplays)
                    {
                        settings["PartialSpanEnabled"] = "True";
                        text = (string)report.Invoke(form, new object[] { pair, "custom fixture rejection" });
                        Check(text.Contains("Standard selection controls: inactive") && !text.Contains("Selection status: NO_CHECKED_DISPLAYS"), "Custom plans must not be blamed on inactive standard controls");
                        settings.Remove("PartialSpanEnabled");
                        typeof(CompanionForm).GetField("remoteState", fields).SetValue(form, RemoteDesktop.State.Active);
                        text = (string)report.Invoke(form, new object[] { pair, "remote fixture rejection" });
                        Check(text.Contains("Session state: Active") && !text.Contains("Selection status: NO_CHECKED_DISPLAYS"), "Remote diagnostics must not blame inactive standard controls");
                    }
                    if (expectedError == null)
                    {
                        var targets = new[]{"INTERFACE-B","RECEIVER"};
                        pair[1].Targets = targets;
                        pair[1].StableId = DisplayIdentity.MirrorIdentity(targets);
                        typeof(CompanionForm).GetField("displaySelectionEdited", fields).SetValue(form, true);
                        var save = typeof(CompanionForm).GetMethod("SaveDisplaySettingsFromControls", fields);
                        save.Invoke(form, new object[]{true});
                        Same(before, settings, "Selecting a newly mirrored role leaves the confirmed preferences intact before review");
                        var prepare = typeof(CompanionForm).GetMethod("PreparePhysicalSpanSelection", fields);
                        try { prepare.Invoke(form, new object[]{false,pair}); throw new Exception("Unreviewed mirror auto-spanned"); }
                        catch (System.Reflection.TargetInvocationException ex)
                        { Check(ex.InnerException is InvalidOperationException, "Automatic placement waits for mirror confirmation"); }
                        text = (string)report.Invoke(form, new object[] {pair,null});
                        Check(text.Contains("Saved display selection confirmed: False") && text.Contains("Saved display state: ReviewMirror"),
                            "UI diagnostics expose changed membership and pending review");
                        save.Invoke(form, new object[]{false});
                        Check(!MonitorSelection.HasStableIdentitySettings(settings) && settings["MonitorIdentities"].Contains(pair[1].StableId),
                            "Manual span prepares a draft and requires the normal display confirmation");
                    }
                    Check(System.IO.File.ReadAllText(sentinel) == "selection feedback sentinel", "Copy diagnostics and unconfirmed selections must not write preferences");
                }
            }
            finally
            {
                settingsField.SetValue(null, originalSettings); pathField.SetValue(null, originalPath);
                System.IO.File.Delete(sentinel);
            }
        }

        private static void ActivePathCases()
        {
            Check(System.Runtime.InteropServices.Marshal.SizeOf(typeof(DisplayIdentity.TargetName)) == 420,
                "Target name native structure size");
            Check(System.Runtime.InteropServices.Marshal.OffsetOf(typeof(DisplayIdentity.TargetName), "Path").ToInt32() == 164,
                "Target monitor interface path offset");
            var paths = new List<DisplayIdentity.ActivePath> {
                new DisplayIdentity.ActivePath { Device="DISPLAY1", Identity="INTERFACE-A" },
                new DisplayIdentity.ActivePath { Device="DISPLAY2", Identity="INTERFACE-B" }
            };
            var stale = new DisplayIdentity.Child { Identity="DISABLED-TV", LegacyIdentity="OLD-TV" };
            var a = DisplayIdentity.Resolve("display1", paths, new List<DisplayIdentity.Child> { stale,
                new DisplayIdentity.Child { Identity="INTERFACE-A", LegacyIdentity="OLD-A" } }, null);
            var b = DisplayIdentity.Resolve("DISPLAY2", paths, new List<DisplayIdentity.Child> { stale,
                new DisplayIdentity.Child { Identity="INTERFACE-B", LegacyIdentity="OLD-B" } }, null);
            Check(a.Identity=="INTERFACE-A" && b.Identity=="INTERFACE-B", "Repeated stale first monitor entry cannot collapse active pair");
            Check(a.LegacyIdentity=="OLD-A" && b.LegacyIdentity=="OLD-B", "Legacy aliases must belong to the active child");
            var pair=Pair();
            pair[0].Bounds=new Rectangle(0,0,1920,1080);pair[1].Bounds=new Rectangle(1920,0,1920,1080);
            pair[0].StableId=a.Identity;pair[0].LegacyStableId=a.LegacyIdentity;
            pair[1].StableId=b.Identity;pair[1].LegacyStableId=b.LegacyIdentity;
            var plan=Plan(pair,"INTERFACE-A|INTERFACE-B","INTERFACE-A",false);
            Check(plan.Indices.Length==2 && plan.Bounds.Width==3840, "Reporter-shaped identical-resolution pair spans both displays");
            Check(Plan(pair,"OLD-A|OLD-B","OLD-A",false).Indices.Length==2,"Unique old aliases still migrate");
            b=DisplayIdentity.Resolve("DISPLAY2",paths,new List<DisplayIdentity.Child>{stale},null);
            Check(b.Identity=="INTERFACE-B" && b.LegacyIdentity==null,"Missing active child must not retain disabled TV alias");
            b=DisplayIdentity.Resolve("DISPLAY2",paths,new List<DisplayIdentity.Child>{
                new DisplayIdentity.Child { Identity="INTERFACE-B", LegacyIdentity="OLD-B" },
                new DisplayIdentity.Child { Identity="interface-b", LegacyIdentity="OTHER" }},null);
            Check(b.Identity=="INTERFACE-B" && b.LegacyIdentity==null,"Repeated matching children cannot select an arbitrary alias");
            paths.Add(new DisplayIdentity.ActivePath {Device="DISPLAY1",Identity="CLONE"});
            var mirror = DisplayIdentity.Resolve("DISPLAY1",paths,new List<DisplayIdentity.Child>{stale},null);
            Check(DisplayIdentity.IsMirror(mirror.Identity) && mirror.Targets.Length == 2 && mirror.LegacyIdentity == null,
                "Cloned active source binds both targets as one desktop area without a child alias");
            MirrorCases();
            paths.RemoveAt(2);paths[1].Identity="INTERFACE-A";
            pair[1].StableId=DisplayIdentity.Resolve("DISPLAY2",paths,new List<DisplayIdentity.Child>(),null).Identity;
            Check(pair[1].StableId == null, "Same target on distinct logical outputs remains ambiguous");
            paths[1].Identity=null;
            Check(DisplayIdentity.Resolve("DISPLAY2",paths,new List<DisplayIdentity.Child>{stale},null).Identity==null,
                "Unnamed active target cannot fall back to child zero");
            Check(DisplayIdentity.Resolve("MISSING",paths,new List<DisplayIdentity.Child>{stale},null).Identity==null,
                "Missing active source cannot fall back to child zero");
            Check(DisplayIdentity.Resolve("DISPLAY1",new List<DisplayIdentity.ActivePath>(),new List<DisplayIdentity.Child>{stale},null).Identity==null,
                "Empty successful active snapshot cannot fall back");
            Check(DisplayIdentity.Resolve("DISPLAY1",null,new List<DisplayIdentity.Child>{stale},"access denied").Identity==null,
                "Transient or access failures cannot fall back");
            Check(DisplayIdentity.Resolve("DISPLAY1",null,new List<DisplayIdentity.Child>{stale},null).Identity=="DISABLED-TV",
                "Unsupported API retains unique-interface compatibility fallback");
            Check(DisplayIdentity.Resolve("DISPLAY1",null,new List<DisplayIdentity.Child>{stale,stale},null).Identity==null,
                "Unsupported API must refuse ambiguous child entries");

            // Read-only native smoke test, no window movement or preference writes.
            var devices=new List<string>();
            foreach(var screen in System.Windows.Forms.Screen.AllScreens)devices.Add(screen.DeviceName);
            var native=DisplayIdentity.Read(devices);
            foreach(string device in devices) {
                Check(native.ContainsKey(device)&&!string.IsNullOrEmpty(native[device].Detail),"Native enumeration must explain every source");
                Console.WriteLine("Native identity: "+device+"; "+native[device].Identity+"; "+native[device].Detail);
            }
        }

        private static void MirrorCases()
        {
            var paths = new List<DisplayIdentity.ActivePath> {
                new DisplayIdentity.ActivePath { Device="DISPLAY1", Identity="INTERFACE-A", FriendlyName="Game" },
                new DisplayIdentity.ActivePath { Device="DISPLAY2", Identity="INTERFACE-B", FriendlyName="Workspace" },
                new DisplayIdentity.ActivePath { Device="DISPLAY2", Identity="AVR", FriendlyName="Receiver" }
            };
            var children = new List<DisplayIdentity.Child>();
            var group = DisplayIdentity.Resolve("DISPLAY2", paths, children, null);
            paths.Reverse();
            paths[0].Identity = "avr";
            var reversed = DisplayIdentity.Resolve("display2", paths, children, null);
            Check(group.Identity == reversed.Identity && group.Identity.Length <= 512 && !group.Identity.Contains("|"),
                "Complete mirror identity survives path order and casing and fits saved layouts");
            Check(group.FriendlyName.Contains("Receiver") && group.FriendlyName.Contains("Workspace"), "Review lists both mirrored models");
            var displays = Pair();
            var workspace = displays[1];
            workspace.StableId = group.Identity; workspace.Targets = group.Targets;
            workspace.Bounds = new Rectangle(0,-1440,3440,1440);
            displays[0].Bounds = new Rectangle(0,0,3440,1440);
            var original = new Dictionary<string,string> {
                {"DisplayIdentityVersion","2"}, {"MonitorIdentities","INTERFACE-A|INTERFACE-B"},
                {"MonitorDevices","DISPLAY1|DISPLAY2"}, {"MainhandIdentity","INTERFACE-A"}
            };
            Check(MonitorSelection.InspectSavedDisplays(original,displays) == MonitorSelection.SavedDisplayState.ReviewMirror,
                "Adding the receiver to a saved singleton requires review, including when its route is unchanged");
            Reject(() => MonitorSelection.CreatePlan(original,displays), "disconnected");
            var confirmed = new Dictionary<string,string>(original);
            confirmed["MonitorIdentities"] = "INTERFACE-A|" + group.Identity;
            confirmed["MirrorMembers.stale"] = "OLD";
            Check(MonitorSelection.InspectSavedDisplays(confirmed,displays) == MonitorSelection.SavedDisplayState.ReviewMirror,
                "Group without stored confirmation cannot authorize automatic placement");
            MonitorSelection.RememberMirrorTargets(confirmed,displays);
            Check(!confirmed.ContainsKey("MirrorMembers.stale"), "Stale member records are pruned on confirmation");
            string file = System.IO.Path.GetTempFileName();
            try
            {
                CompanionForm.PublishConfirmedDisplays(file,confirmed,displays,() => displays);
                var reopened = PreferenceFile.Read(file);
                Check(MonitorSelection.InspectSavedDisplays(reopened,displays) == MonitorSelection.SavedDisplayState.Available
                    && MonitorSelection.CreatePlan(reopened,displays).Bounds == new Rectangle(0,-1440,3440,2880),
                    "Actual saved settings reopen the two logical displays at their bounds");
                workspace.Bounds = displays[0].Bounds;
                Reject(() => MonitorSelection.CreatePlan(reopened,displays), "overlap");
                workspace.Bounds = new Rectangle(0,-1440,3440,1440);
                var before = System.IO.File.ReadAllBytes(file);
                Reject(() => CompanionForm.PublishConfirmedDisplays(file,original,displays,Pair), "changed");
                Check(SpanRollback.SameBytes(before,System.IO.File.ReadAllBytes(file)), "Hotplug during publication preserves the previous saved bytes");
                var unmirrored = Pair();
                unmirrored[1].DeviceName = "DISPLAY99";
                Check(MonitorSelection.InspectSavedDisplays(reopened,unmirrored) == MonitorSelection.SavedDisplayState.ReviewMirror,
                    "Receiver removal with renumbered workspace does not trigger disconnected restore");
                unmirrored[1].StableId = "AVR";
                Check(MonitorSelection.InspectSavedDisplays(reopened,unmirrored) == MonitorSelection.SavedDisplayState.ReviewMirror,
                    "Receiver alone cannot inherit the workspace role");
                unmirrored[1].StableId = null;
                Check(MonitorSelection.InspectSavedDisplays(reopened,unmirrored) == MonitorSelection.SavedDisplayState.Inconclusive,
                    "Missing Windows identity is inconclusive");
                unmirrored.RemoveAt(1);
                Check(MonitorSelection.InspectSavedDisplays(reopened,unmirrored) == MonitorSelection.SavedDisplayState.Disconnected,
                    "A complete census with neither physical member can report a disconnected workspace");
                reopened["MirrorMembers." + group.Identity] = "AVR|avr";
                Check(MonitorSelection.InspectSavedDisplays(reopened,displays) == MonitorSelection.SavedDisplayState.Inconclusive,
                    "Duplicated persisted members invalidate confirmation even when the digest is visible");
                reopened["MirrorMembers." + group.Identity] = "AVR|OTHER";
                Check(MonitorSelection.InspectSavedDisplays(reopened,displays) == MonitorSelection.SavedDisplayState.Inconclusive,
                    "Stale or altered member metadata cannot authorize a group");
            }
            finally { System.IO.File.Delete(file); }
            var monitor = new MonitorSelection.DisconnectObservation();
            var client = new WoWClientWindow(12,100,new IntPtr(10),"test","Wow");
            Check(!monitor.Settled(client,displays) && !monitor.Settled(client,null) && !monitor.Settled(client,displays)
                && monitor.Settled(client,displays), "Transient incomplete poll interrupts disconnect debounce");
            Check(!monitor.Settled(new WoWClientWindow(12,101,new IntPtr(10),"test","Wow"),displays),
                "A new process cannot inherit a disconnect observation");
            paths[0].Identity = "INTERFACE-B";
            Check(DisplayIdentity.Resolve("DISPLAY2",paths,children,null).Identity == null, "Duplicate target within a group is ambiguous");
            paths[0].Identity = null;
            Check(DisplayIdentity.Resolve("DISPLAY2",paths,children,null).Identity == null, "An incomplete group cannot collapse to a singleton");
        }

        private static Dictionary<string,string> Legacy()
        {
            return new Dictionary<string,string>{{"DisplayIdentityVersion","1"},{"MonitorIdentities","OLD-A|OLD-B"},
                {"MonitorDevices","DISPLAY1|DISPLAY2"},{"MainhandIdentity","OLD-A"},{"MainhandDevice","DISPLAY1"},
                {"AutoSpan","True"},{"unrelated-preference","keep"}};
        }
        private static void Same(Dictionary<string,string> before,Dictionary<string,string> after,string label)
        {
            Check(before.Count==after.Count,label+" count");
            foreach(var value in before)Check(after.ContainsKey(value.Key)&&after[value.Key]==value.Value,label+" "+value.Key);
        }
        private static void WorkspaceCases()
        {
            var displays=Pair();displays[0].LegacyStableId="OLD-A";displays[1].LegacyStableId="OLD-B";
            var ordinary=Legacy();var before=new Dictionary<string,string>(ordinary);
            var oldPlan=MonitorSelection.CreatePlan(ordinary,displays);
            var upgraded=MonitorSelection.UpgradeIdentitySettings(ordinary,displays);
            Same(before,ordinary,"Migration must not mutate input");
            Check(MonitorSelection.HasStableIdentitySettings(upgraded),"Review promotes current schema");
            Check(upgraded["MonitorIdentities"]=="INTERFACE-A|INTERFACE-B"&&upgraded["MainhandIdentity"]=="INTERFACE-A","Canonical selected identities");
            Check(MonitorSelection.CreatePlan(upgraded,displays).MainhandBounds==oldPlan.MainhandBounds,"Legacy roles preserve geometry");
            Check(upgraded["unrelated-preference"]=="keep","Unrelated preferences retained");
            displays.Reverse();displays[0].DeviceName="DISPLAY1";displays[1].DeviceName="DISPLAY2";
            Check(MonitorSelection.CreatePlan(upgraded,displays).MainhandIndex==1,"Canonical role survives dock renumbering");
            var missing=new List<MonitorSelection.Display>{displays[0]};
            Reject(()=>MonitorSelection.CreatePlan(upgraded,missing),"disconnected");
            Check(MonitorSelection.CreatePlan(upgraded,displays).MainhandIndex==1,"Reconnect recovers existing role");
            displays=Pair();displays[0].LegacyStableId="OLD-A";displays[1].LegacyStableId="OLD-B";
            displays[1].DeviceName="display1";
            Reject(()=>MonitorSelection.CreatePlan(upgraded,displays),"display devices are ambiguous");
            displays[1].DeviceName="DISPLAY2";
            displays[1].LegacyStableId="interface-a";
            Reject(()=>Plan(displays,"INTERFACE-A|INTERFACE-B","INTERFACE-A",false),"same monitor identity");
            displays[1].LegacyStableId="OLD-A";
            Check(Plan(displays,"INTERFACE-A|INTERFACE-B","INTERFACE-B",false).Indices.Length==2,"Distinct interface IDs support matching monitors despite duplicate old IDs");
            Reject(()=>MonitorSelection.UpgradeIdentitySettings(ordinary,displays),"same monitor identity");
            Same(before,ordinary,"Ambiguous migration retained input");
            displays[1].LegacyStableId="OLD-B";displays[1].StableId=null;
            Reject(()=>MonitorSelection.UpgradeIdentitySettings(ordinary,displays),"per-monitor interface");
            displays[1].StableId="INTERFACE-B";
            var future=new Dictionary<string,string>(ordinary);future["DisplayIdentityVersion"]="99";
            Reject(()=>MonitorSelection.UpgradeIdentitySettings(future,displays),"Unsupported");
            Check(future["DisplayIdentityVersion"]=="99","Future schema preserved");
            var malformed=Legacy();malformed["DisplayIdentityVersion"]="2";malformed["MonitorIdentities"]="INTERFACE-A||INTERFACE-B";malformed["MainhandIdentity"]="INTERFACE-A";
            Check(!MonitorSelection.HasStableIdentitySettings(malformed),"Partial identity tokens cannot arm automatic spanning");

            var partial=Legacy();partial["MonitorIdentities"]="OLD-A";partial["PartialSpanEnabled"]="True";
            partial["PartialDisplayIdentity"]="OLD-A";partial["PartialMonitorWidth"]="2560";partial["PartialMonitorHeight"]="1440";
            partial["PartialWidth"]="1920";partial["PartialWorkspaceWidth"]="640";partial["PartialEdge"]="RIGHT";partial["PartialGameSide"]="LEFT";
            var partialPlan=MonitorSelection.CreatePlan(partial,displays);var migratedPartial=MonitorSelection.UpgradeIdentitySettings(partial,displays);
            Check(migratedPartial["PartialDisplayIdentity"]=="INTERFACE-A","Partial single canonical binding");
            Check(MonitorSelection.CreatePlan(migratedPartial,displays).WorkspaceBounds==partialPlan.WorkspaceBounds,"Partial single geometry retained");
            using(var editor=new PartialSpanDialog(displays,partial)) {
                editor.CreateControl();Check(editor.DisplaySelector.SelectedIndex==0&&editor.OccupiedWidth.Value==1920&&editor.WorkspaceWidth.Value==640,"Partial editor retains legacy role and geometry");
            }
            var secondary=Legacy();secondary["SecondaryAreaEnabled"]="True";secondary["SecondaryAreaIdentity"]="OLD-B";
            secondary["SecondaryMonitorWidth"]="1440";secondary["SecondaryMonitorHeight"]="2560";
            secondary["SecondaryAreaX"]="20";secondary["SecondaryAreaY"]="40";secondary["SecondaryAreaWidth"]="640";secondary["SecondaryAreaHeight"]="900";
            var secondaryPlan=MonitorSelection.CreatePlan(secondary,displays);var migratedSecondary=MonitorSelection.UpgradeIdentitySettings(secondary,displays);
            Check(migratedSecondary["SecondaryAreaIdentity"]=="INTERFACE-B","Secondary area canonical binding");
            Check(MonitorSelection.CreatePlan(migratedSecondary,displays).WorkspaceBounds==secondaryPlan.WorkspaceBounds,"Secondary area geometry retained");

            var custom=Legacy();custom["WorkspaceRegionsEnabled"]="True";custom["WorkspaceRegionVersion"]="2";
            custom["WorkspaceRegionCount"]="1";custom["WorkspacePrimary"]="a";custom["WorkspaceRegion1Id"]="a";
            custom["WorkspaceRegion1Identity"]="OLD-B";custom["WorkspaceRegion1MonitorWidth"]="1440";custom["WorkspaceRegion1MonitorHeight"]="2560";
            custom["WorkspaceRegion1X"]="20";custom["WorkspaceRegion1Y"]="40";custom["WorkspaceRegion1Width"]="640";custom["WorkspaceRegion1Height"]="900";
            custom=WorkspacePlanProfiles.Save(custom,"Original desk",null,displays);
            var originalCustom=new Dictionary<string,string>(custom);var customPlan=MonitorSelection.CreatePlan(custom,displays);
            var migrated=MonitorSelection.UpgradeIdentitySettings(custom,displays);
            Check(migrated[WorkspacePlanProfiles.Key]==custom[WorkspacePlanProfiles.Key],"Named profile snapshot bytes preserved");
            Check(migrated["WorkspaceRegion1Identity"]=="INTERFACE-B"&&migrated["WorkspaceRegion1X"]=="20","Custom binding changes without moving region");
            Check(MonitorSelection.CreatePlan(migrated,displays).WorkspaceBounds==customPlan.WorkspaceBounds,"Custom migration geometry unchanged");
            using(var editor=new WorkspaceRegionsDialog(displays,custom)) {
                editor.CreateControl();Check(editor.Game.SelectedIndex==0&&editor.Monitors[0].SelectedIndex==1,"Workspace editor resolves legacy roles");
                Check(editor.Areas[0,0].Value==20&&editor.Areas[0,1].Value==40&&editor.Areas[0,2].Value==640&&editor.Areas[0,3].Value==900,"Workspace editor retains old region instead of defaulting");
            }
            Same(originalCustom,custom,"Custom migration input");
            var loaded=WorkspacePlanProfiles.Load(migrated,custom["WorkspaceProfileID"],displays);
            Check(MonitorSelection.CreatePlan(loaded,displays).WorkspaceBounds==customPlan.WorkspaceBounds,"Old named profile remains readable");
            var resized=Pair();resized[0].LegacyStableId="OLD-A";resized[1].LegacyStableId="OLD-B";
            resized[1].Bounds=new Rectangle(-1920,0,1920,1080);
            Reject(()=>MonitorSelection.UpgradeIdentitySettings(custom,resized),"resolution changed");
            Same(originalCustom,custom,"Resolution refusal input");

            var document=WorkspaceLayoutPresets.SingleDisplay(displays[0],"centered","0123456789abcdef0123456789abcdef","Flexible desk");
            var flexible=WorkspaceLayoutSettings.Save(custom,document,displays);
            flexible[WorkspaceLayoutSettings.DocumentKey]=flexible[WorkspaceLayoutSettings.DocumentKey].Replace("INTERFACE-A","OLD-A");
            flexible["DisplayIdentityVersion"]="1";flexible["MonitorIdentities"]="OLD-A";flexible["MainhandIdentity"]="OLD-A";
            var originalFlexible=new Dictionary<string,string>(flexible);var flexiblePlan=MonitorSelection.CreatePlan(flexible,displays);
            var migratedFlexible=MonitorSelection.UpgradeIdentitySettings(flexible,displays);
            Check(migratedFlexible[WorkspaceLayoutSettings.FallbackKey]==flexible[WorkspaceLayoutSettings.FallbackKey],"Flexible downgrade snapshot preserved");
            Check(WorkspaceLayoutSettings.Read(migratedFlexible).Displays[0].StableId=="INTERFACE-A","Flexible document binding canonicalized");
            Check(MonitorSelection.CreatePlan(migratedFlexible,displays).WorkspaceBounds==flexiblePlan.WorkspaceBounds,"Flexible migration geometry unchanged");
            using(var editor=new FlexibleWorkspaceEditor(displays,flexible)) {
                editor.CreateControl();Check(editor.DisplaySelector.SelectedIndex==0&&editor.Areas[0,2].Value==flexiblePlan.MainhandBounds.Width,"Flexible editor retains legacy binding and game width");
            }
            Same(originalFlexible,flexible,"Flexible migration input");
            var restored=WorkspaceLayoutSettings.Disable(migratedFlexible);
            Check(MonitorSelection.CreatePlan(restored,displays).WorkspaceBounds==customPlan.WorkspaceBounds,"Disable retains readable legacy fallback");
            var invalidDocument=new Dictionary<string,string>(flexible);
            invalidDocument[WorkspaceLayoutSettings.DocumentKey]="{\"version\":99}";
            Reject(()=>MonitorSelection.UpgradeIdentitySettings(invalidDocument,displays),"layout");
            Check(invalidDocument[WorkspaceLayoutSettings.DocumentKey]=="{\"version\":99}","Future document bytes retained");

            int[] selected;
            var standard = CustomRegionPreferences.StandardLayout(invalidDocument, displays, out selected);
            var standardPlan = MonitorSelection.CreatePlan(standard, displays);
            Check(!standardPlan.IsCustom && standardPlan.MainhandIndex == 0 && standardPlan.WorkspaceBounds == displays[1].Bounds,
                "Reset restores full displays even when the flexible document cannot be read");
            Check(standard[WorkspacePlanProfiles.Key] == custom[WorkspacePlanProfiles.Key] &&
                standard[WorkspaceLayoutSettings.DocumentKey] == invalidDocument[WorkspaceLayoutSettings.DocumentKey] &&
                !standard.ContainsKey("WorkspaceProfileID") && standard["unrelated-preference"] == "keep",
                "Reset must preserve profiles and unrelated settings while clearing the active profile");
            Check(standard["AutoSpan"] == "False" && WorkspaceLayoutSettings.Enabled(invalidDocument),
                "Reset must keep automatic spanning off and leave its input unchanged");

            displays.Add(new MonitorSelection.Display { DeviceName = "DISPLAY3", StableId = "INTERFACE-C",
                Bounds = new Rectangle(2560, 0, 1920, 1080) });
            var multiple = new Dictionary<string,string>(migrated);
            multiple["WorkspaceRegionCount"] = "2";
            multiple["WorkspacePrimary"] = "b";
            multiple["MonitorIdentities"] += "|INTERFACE-C";
            foreach (string suffix in new[] { "X", "Y", "Width", "Height" })
                multiple["WorkspaceRegion2" + suffix] = multiple["WorkspaceRegion1" + suffix];
            multiple["WorkspaceRegion2Id"] = "b";
            multiple["WorkspaceRegion2Identity"] = "INTERFACE-C";
            multiple["WorkspaceRegion2MonitorWidth"] = "1920";
            multiple["WorkspaceRegion2MonitorHeight"] = "1080";
            standard = CustomRegionPreferences.StandardLayout(multiple, displays, out selected);
            Check(selected.Length == 2 && selected[0] == 0 && selected[1] == 2 &&
                MonitorSelection.CreatePlan(standard, displays).WorkspaceIndex == 2,
                "Reset from three monitors preserves Mainhand and the default workspace");
            displays.RemoveAt(2);
            standard = CustomRegionPreferences.StandardLayout(multiple, displays, out selected);
            Check(selected.Length == 2 && selected[1] == 1, "Reset should use the remaining selected workspace when the default is unplugged");
            displays.RemoveAt(1);
            standard = CustomRegionPreferences.StandardLayout(multiple, displays, out selected);
            Check(selected.Length == 1 && standard["MonitorIdentities"] == "INTERFACE-A" &&
                standard["SingleDisplaySplit"] == "False" && !MonitorSelection.MultiEnabled(standard),
                "Reset with one display must leave the ordinary window and keep split off");
        }
    }
}
