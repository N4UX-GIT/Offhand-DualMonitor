#if !UI_PREVIEW
#error Use the isolated preview configuration for this test.
#endif
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Windows.Forms;

namespace Offhand.Companion
{
    internal static class LocalizationTest
    {
        private static readonly HashSet<string> errors = new HashSet<string>();

        private static void Check(bool ok, string detail)
        {
            if (!ok) errors.Add(detail);
        }

        private static IEnumerable<Control> Children(Control parent)
        {
            foreach (Control child in parent.Controls)
            {
                yield return child;
                foreach (Control nested in Children(child)) yield return nested;
            }
        }

        private static void LayoutAll(Control parent)
        {
            foreach (Control child in parent.Controls) LayoutAll(child);
            parent.PerformLayout();
        }

        private static void Measure(Form form, string code)
        {
            LayoutAll(form);
            foreach (Button button in Children(form).OfType<Button>())
            {
                Size size = TextRenderer.MeasureText(button.Text, button.Font, Size.Empty, TextFormatFlags.SingleLine);
                Check(size.Width <= button.ClientSize.Width - 4, code + " " + button.Text + " needs " +
                    size.Width + " in " + button.ClientSize.Width);
            }
            if (form is SpanTestPrompt)
            {
                Check(form.AcceptButton == form.CancelButton, "Unsafe dialog default");
                foreach (Label label in Children(form).OfType<Label>())
                    Check(label.GetPreferredSize(new Size(label.Width, 0)).Height <= label.Height,
                        code + " clipped dialog text " + label.Text);
            }
        }

        [STAThread]
        private static int Main()
        {
            Application.EnableVisualStyles();
            foreach (var pair in new Dictionary<string, string> {
                {"de-AT","deDE"}, {"es-ES","esES"}, {"es-MX","esMX"}, {"es-419","esMX"},
                {"pt-PT","ptBR"}, {"zh-HK","zhTW"}, {"zh-Hant","zhTW"}, {"zh-Hans","zhCN"},
                {"pl-PL","enUS"}, {"","enUS"} })
                Check(Loc.Resolve("unknown", pair.Key) == pair.Value, pair.Key);
            string path = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "DashboardPreviewConfig.ini");
            var client = new WoWClientWindow(123, 42, IntPtr.Zero, "World of Warcraft", "Wow");
            foreach (string code in Loc.Codes)
            {
                Check(Loc.Resolve(code, "pl-PL") == code, code + " override");
                Loc.Load(code, "pl-PL");
                string languageLabel = Loc.T("Language");
                PreferenceFile.Write(path, new Dictionary<string, string> {
                    { Loc.Setting, code }, { "DashboardCollapsed.DisplayDiagnostics", "False" },
                    { "DashboardCollapsed.SystemStatus", "False" } });
                Loc.Load("enUS", "en-US");
                CompanionForm.LoadLanguageForDuplicateLaunch();
                Check(Loc.T("Language") == languageLabel, code + " duplicate launch language");
                foreach (float scale in new float[] {1, 1.5f, 2})
                {
                    var factor = new SizeF(scale, scale);
                    Loc.Load("enUS", "en-US");
                    using (var form = new CompanionForm())
                    {
                        form.CreateControl();
                        form.Scale(factor);
                        LayoutAll(form);
                        form.SelectDashboardPage(true);
                        Measure(form, code);
                        form.SelectDashboardPage(false);
                        Measure(form, code);
                        var globe = Children(form).OfType<Button>().Single(b => b.Name == "Language");
                        Check(globe.Text == "" && globe.AccessibleName == languageLabel && globe.TabStop &&
                            globe.AccessibleDescription == Loc.T("Companion follows Windows or lets you choose one of 11 languages. Exit and reopen Companion to apply a change."),
                            code + " globe selector");
                        Check((Loc.T("Confirm span") == "Confirm span") == (code == "enUS"), code + " catalog");
                        Check(Loc.T("Missing key") == "Missing key", code + " fallback");
                        if (scale == 1) CheckTutorial(form, code);
                    }
                    using (var profiles = new WorkspaceProfilesDialog(new Dictionary<string, string>(),
                        () => new List<MonitorSelection.Display>()))
                    {
                        profiles.CreateControl();
                        profiles.Scale(factor);
                        LayoutAll(profiles);
                        Check(Children(profiles).OfType<ComboBox>().Single(box => box.AccessibleName == Loc.T("Saved workspace profiles")).DisplayMember == "Name", code + " binding");
                        foreach (string action in new[] { "Save as new", "Update selected", "Load selected", "Rename", "Delete" })
                            Check(!Children(profiles).OfType<Button>().Single(b => b.Text == Loc.T(action)).Enabled,
                                code + " empty profile action " + action);
                    }
                    using (var ready = new SpanReadyDialog(client, false))
                    using (var trial = new SpanReadyDialog(client, true))
                    using (var memory = new SpanMemoryDialog(SpanPreflight.Pressure.Critical))
                    using (var cleared = new SpanMemoryDialog(SpanPreflight.Pressure.Normal))
                    {
                        foreach (Form prompt in new Form[] {ready, trial, memory, cleared})
                        {
                            prompt.CreateControl();
                            prompt.Scale(factor);
                            Measure(prompt, code);
                        }
                    }
                }
            }
            foreach (string error in errors) Console.WriteLine(error);
            if (errors.Count != 0) return 1;
            Console.WriteLine("PASS Companion language resolution, embedded catalogs and scaled dashboard and span prompts");
            return 0;
        }

        private static void CheckTutorial(CompanionForm form, string code)
        {
            form.Opacity = 0;
            form.ShowInTaskbar = false;
            form.Show();
            form.ClientSize = new Size(form.ClientSize.Width, 420);
            form.StartDashboardTutorial();
            for (int step = 1; step <= 13; step++)
            {
                var overlay = Children(form).OfType<Panel>().Single(p => p.AccessibleName == Loc.T("Companion tutorial"));
                var card = overlay.Controls.OfType<Panel>().Single();
                var highlight = (Rectangle)overlay.GetType().GetField("Highlight",
                    System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic).GetValue(overlay);
                string detail = code + " step " + step;
                Check(overlay.ClientRectangle.Contains(card.Bounds) && !highlight.IntersectsWith(card.Bounds),
                    detail + " explanation covers target or leaves window");
                Check(overlay.AccessibleDescription.Contains(step + " / 13"), detail + " progress");
                foreach (Button button in card.Controls.OfType<Button>())
                    Check(TextRenderer.MeasureText(button.Text, button.Font).Width <= button.Width - 4,
                        detail + " clipped " + button.Text);
                if (step < 13) form.MoveDashboardTutorial(1);
            }
            form.EndDashboardTutorial(false);
            form.Hide();
        }
    }
}
