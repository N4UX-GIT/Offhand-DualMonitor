using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using System.Threading;
using System.Threading.Tasks;
using System.Globalization;
using SafeProcessHandle = Microsoft.Win32.SafeHandles.SafeProcessHandle;
using Timer = System.Windows.Forms.Timer;

#if UI_PREVIEW && (RDP_TEST || HDR_DPI_DIAGNOSTICS_TEST || GRAININESS_TEST || FOREVER_GRAPHICS_RECOVERY_TEST || RETAIL_GRAPHICS_RECOVERY_TEST || CLASSIC_GRAPHICS_RECOVERY_TEST)
#error UI preview requires its own isolated build configuration.
#endif

#if HDR_DPI_DIAGNOSTICS_TEST && (GRAININESS_TEST || FOREVER_GRAPHICS_RECOVERY_TEST || RETAIL_GRAPHICS_RECOVERY_TEST || CLASSIC_GRAPHICS_RECOVERY_TEST)
#error Diagnostics and rendering/recovery experiments require separate builds.
#endif
#if GRAININESS_TEST && (FOREVER_GRAPHICS_RECOVERY_TEST || RETAIL_GRAPHICS_RECOVERY_TEST || CLASSIC_GRAPHICS_RECOVERY_TEST)
#error Graininess and graphics recovery are separate experimental configurations.
#endif
#if (FOREVER_GRAPHICS_RECOVERY_TEST && RETAIL_GRAPHICS_RECOVERY_TEST) || (FOREVER_GRAPHICS_RECOVERY_TEST && CLASSIC_GRAPHICS_RECOVERY_TEST) || (RETAIL_GRAPHICS_RECOVERY_TEST && CLASSIC_GRAPHICS_RECOVERY_TEST)
#error Select exactly one graphics recovery client scope.
#endif

#if RDP_TEST && (HDR_DPI_DIAGNOSTICS_TEST || GRAININESS_TEST || FOREVER_GRAPHICS_RECOVERY_TEST || RETAIL_GRAPHICS_RECOVERY_TEST || CLASSIC_GRAPHICS_RECOVERY_TEST)
#error RDP test packaging must use the ordinary Companion runtime.
#endif

#if UI_PREVIEW
[assembly: AssemblyTitle("Offhand Companion UI Preview")]
#elif RDP_TEST
[assembly: AssemblyTitle("Offhand Companion RDP Test 1")]
#elif HDR_DPI_DIAGNOSTICS_TEST
[assembly: AssemblyTitle("Offhand Companion HDR DPI DIAGNOSTICS TEST 3")]
#elif FOREVER_GRAPHICS_RECOVERY_TEST
[assembly: AssemblyTitle("Offhand Companion FOREVER GRAPHICS TEST 5")]
#elif RETAIL_GRAPHICS_RECOVERY_TEST
[assembly: AssemblyTitle("Offhand Companion RETAIL GRAPHICS TEST 4")]
#elif CLASSIC_GRAPHICS_RECOVERY_TEST
[assembly: AssemblyTitle("Offhand Companion CLASSIC GRAPHICS TEST 3")]
#else
[assembly: AssemblyTitle("Offhand Companion")]
#endif
[assembly: AssemblyDescription("Dual-Monitor Multi-Display Controller for World of Warcraft")]
[assembly: AssemblyCompany("Offhand Project")]
[assembly: AssemblyProduct("Offhand Companion")]
[assembly: AssemblyCopyright("Copyright (C) 2026 Offhand Project")]
#if HDR_DPI_DIAGNOSTICS_TEST || GRAININESS_TEST || FOREVER_GRAPHICS_RECOVERY_TEST || RETAIL_GRAPHICS_RECOVERY_TEST || CLASSIC_GRAPHICS_RECOVERY_TEST
[assembly: AssemblyVersion("2.1.2.0")]
#elif RDP_TEST
[assembly: AssemblyVersion("2.1.3.0")]
#else
[assembly: AssemblyVersion("2.1.9.0")]
#endif
#if UI_PREVIEW
[assembly: AssemblyFileVersion("2.1.9.8005")]
[assembly: AssemblyInformationalVersion("2.1.9-beta.3")]
#elif RDP_TEST
[assembly: AssemblyFileVersion("2.1.3.7001")]
[assembly: AssemblyInformationalVersion("2.1.3-beta.6")]
#elif HDR_DPI_DIAGNOSTICS_TEST
[assembly: AssemblyFileVersion("2.1.2.2005")]
[assembly: AssemblyInformationalVersion("2.1.2-beta.20")]
#elif GRAININESS_TEST
[assembly: AssemblyFileVersion("2.1.2.2002")]
// Keep the public compatibility/writer identity parseable. Experimental
// identity belongs in FileVersion, the title, logs and package filename.
[assembly: AssemblyInformationalVersion("2.1.2-beta.20")]
#elif FOREVER_GRAPHICS_RECOVERY_TEST || RETAIL_GRAPHICS_RECOVERY_TEST || CLASSIC_GRAPHICS_RECOVERY_TEST
[assembly: AssemblyFileVersion("2.1.2.20")]
[assembly: AssemblyInformationalVersion("2.1.2-beta.20")]
#else
[assembly: AssemblyFileVersion("2.1.9.11")]
[assembly: AssemblyInformationalVersion("2.1.9-beta.11")]
#endif

namespace Offhand.Companion
{
    // Use the source text as the fallback. Never translate settings keys, client identifiers
    // or topology fields. Load once per launch so a layout operation cannot change languages.
    internal static class Loc
    {
        internal const string Setting = "Language";
        internal static readonly string[] Codes = {
            "enUS", "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW"
        };
        internal static readonly string[] Names = {
            "English", "Deutsch", "Español (España)", "Español (Latinoamérica)", "Français", "Italiano",
            "한국어", "Português (Brasil)", "Русский", "简体中文", "繁體中文"
        };
        private static Dictionary<string, string> translations;

        internal static string Resolve(string selection, string windows)
        {
            if (Array.IndexOf(Codes, selection) >= 0) return selection;
            string[] parts = (windows ?? "").ToLowerInvariant().Split('-', '_');
            switch (parts[0])
            {
                case "zh":
                    return Array.Exists(parts, p => p == "hant" || p == "tw" || p == "hk" || p == "mo" || p == "cht") ? "zhTW" : "zhCN";
                case "es": return parts.Length == 1 || parts[1] == "es" ? "esES" : "esMX";
                default:
                    return Array.Find(Codes, code => code.Substring(0, 2) == parts[0]) ?? "enUS";
            }
        }

        internal static void Load(string selection, string windows)
        {
            string code = Resolve(selection, windows);
            translations = null;
            if (code == "enUS") return;
            using (Stream resource = typeof(Loc).Assembly.GetManifestResourceStream("Offhand.Locale." + code))
            {
                if (resource == null) return;
                using (var reader = new StreamReader(resource, Encoding.UTF8))
                    translations = new JavaScriptSerializer().Deserialize<Dictionary<string, string>>(reader.ReadToEnd());
            }
        }

        internal static string T(string english)
        {
            string text;
            return translations != null && translations.TryGetValue(english, out text)
                && !string.IsNullOrWhiteSpace(text) ? text : english;
        }
    }

    internal sealed class CompanionReleaseVersion : IComparable<CompanionReleaseVersion>
    {
        internal Version Core;
        internal int? Beta;

        internal static bool TryParse(string value, out CompanionReleaseVersion result)
        {
            result = null;
            if (string.IsNullOrWhiteSpace(value)) return false;
            string normalized = value.Trim().TrimStart('v', 'V');
            string[] parts = normalized.Split(new char[] { '-' }, 2);
            Version core;
            if (!Version.TryParse(parts[0], out core)) return false;
            int? beta = null;
            if (parts.Length == 2)
            {
                const string prefix = "beta.";
                if (!parts[1].StartsWith(prefix, StringComparison.OrdinalIgnoreCase)) return false;
                int number;
                if (!int.TryParse(parts[1].Substring(prefix.Length), out number) || number < 0) return false;
                beta = number;
            }
            result = new CompanionReleaseVersion { Core = core, Beta = beta };
            return true;
        }

        public int CompareTo(CompanionReleaseVersion other)
        {
            if (other == null) return 1;
            int core = Core.CompareTo(other.Core);
            if (core != 0) return core;
            if (!Beta.HasValue) return other.Beta.HasValue ? 1 : 0;
            if (!other.Beta.HasValue) return -1;
            return Beta.Value.CompareTo(other.Beta.Value);
        }

        internal string Display
        {
            get { return "v" + Core.ToString(3) + (Beta.HasValue ? " Beta " + Beta.Value : ""); }
        }
    }

    internal sealed class GitHubReleaseInfo
    {
        public string tag_name { get; set; }
        public string html_url { get; set; }
        public string body { get; set; }
        public bool draft { get; set; }
        public bool prerelease { get; set; }
    }

    internal sealed class CompanionUpdateRelease
    {
        internal CompanionReleaseVersion Version;
        internal string Url;
    }

    internal static class CompanionUpdatePolicy
    {
        private static readonly Regex CompanionVersionMarker = new Regex(
            @"<!--\s*offhand-companion-version:\s*(?<version>[^\s>]+)\s*-->",
            RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

        internal static CompanionUpdateRelease SelectLatest(string json, CompanionReleaseVersion current)
        {
            if (current == null) throw new ArgumentNullException("current");
            GitHubReleaseInfo[] releases = new JavaScriptSerializer().Deserialize<GitHubReleaseInfo[]>(json);
            if (releases == null) throw new FormatException(Loc.T("GitHub returned no release list."));

            CompanionUpdateRelease latest = null;
            CompanionUpdateRelease legacyFallback = null;
            foreach (GitHubReleaseInfo release in releases)
            {
                if (release == null || release.draft) continue;
                if (!current.Beta.HasValue && release.prerelease) continue;

                Match marker = CompanionVersionMarker.Match(release.body ?? string.Empty);
                CompanionReleaseVersion version;
                bool hasMarker = marker.Success;
                string versionText = hasMarker ? marker.Groups["version"].Value : release.tag_name;
                if (!CompanionReleaseVersion.TryParse(versionText, out version)) continue;

                string url = release.html_url;
                if (string.IsNullOrWhiteSpace(url) && !string.IsNullOrWhiteSpace(release.tag_name))
                    url = "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/" + Uri.EscapeDataString(release.tag_name);
                CompanionUpdateRelease candidate = new CompanionUpdateRelease { Version = version, Url = url };
                if (hasMarker)
                {
                    if (latest == null || version.CompareTo(latest.Version) > 0) latest = candidate;
                }
                else if (legacyFallback == null || version.CompareTo(legacyFallback.Version) > 0)
                {
                    legacyFallback = candidate;
                }
            }

            // Releases created before Beta 19 do not carry the Companion marker.
            // Use their tags only while the repository has no marked releases.
            if (latest == null) latest = legacyFallback;
            if (latest == null)
                throw new FormatException(Loc.T("No published Companion release metadata was found."));
            return latest;
        }
    }

    internal static class CompanionDistribution
    {
        internal const string WebsiteUrl = "https://offhandwow.com/";
        internal const string SupportUrl = "https://www.offhandwow.com/support.html";
        internal const string DiscordUrl = "https://discord.gg/J2P3SM6pAY";
        internal const string CurseForgeUrl = "https://www.curseforge.com/wow/addons/offhand";

        internal const string StoreProductId = "9PL4PW84Q90W";
        internal const string StoreProductUri = "ms-windows-store://pdp/?ProductId=" + StoreProductId;

        private const int ErrorInsufficientBuffer = 122;
        private const int AppModelErrorNoPackage = 15700;

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        private static extern int GetCurrentPackageFullName(ref int packageFullNameLength,
            StringBuilder packageFullName);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        private static extern int GetCurrentPackageFamilyName(ref int length, StringBuilder familyName);

        internal static string PackageFamilyName()
        {
            try
            {
                int length = 0;
                int result = GetCurrentPackageFamilyName(ref length, null);
                if (result == AppModelErrorNoPackage) return null;
                if (result != ErrorInsufficientBuffer || length <= 0)
                    throw new IOException(Loc.T("Cannot locate Microsoft Store settings (Windows error ") + result + ").");
                var family = new StringBuilder(length);
                result = GetCurrentPackageFamilyName(ref length, family);
                if (result != 0) throw new IOException(Loc.T("Cannot locate Microsoft Store settings (Windows error ") + result + ").");
                return family.ToString();
            }
            catch (EntryPointNotFoundException) { return null; }
            catch (DllNotFoundException) { return null; }
        }

        internal static bool IsStorePackage()
        {
            try
            {
                int length = 0;
                int result = GetCurrentPackageFullName(ref length, null);
                if (result == AppModelErrorNoPackage) return false;
                if (result != ErrorInsufficientBuffer || length <= 0) return false;

                var packageFullName = new StringBuilder(length);
                result = GetCurrentPackageFullName(ref length, packageFullName);
                return result == 0 && packageFullName.Length > 0;
            }
            catch (EntryPointNotFoundException) { return false; }
            catch (DllNotFoundException) { return false; }
        }

        internal static string UpdateButtonText(bool storePackage)
        {
            return storePackage ? Loc.T("Store Updates") : Loc.T("Check for Updates");
        }

        internal static string UpdateButtonText(bool storePackage, StoreUpdateState state)
        {
            return storePackage && state == StoreUpdateState.Available ? Loc.T("Update available…") : UpdateButtonText(storePackage);
        }

        internal static string StoreUpdateTimeText(StoreUpdateState state, DateTime? attempted)
        {
            if (!attempted.HasValue) return Loc.T("No Store check recorded yet.");
            string caption = state == StoreUpdateState.Available || state == StoreUpdateState.NoUpdate
                ? Loc.T("Last checked: ") : Loc.T("Last attempted: ");
            return caption + attempted.Value.ToLocalTime().ToString("g", CultureInfo.CurrentCulture) + Loc.T(" (local time).");
        }

        internal static string StoreUpdateDetails(StoreUpdateState state, DateTime? attempted)
        {
            string status = state == StoreUpdateState.Available ? Loc.T("An update is available in Microsoft Store.")
                : state == StoreUpdateState.NoUpdate ? Loc.T("No update found at the last check.")
                : state == StoreUpdateState.Unavailable ? Loc.T("The last automatic check was unavailable.")
                : Loc.T("No current Store result. Quiet checks run every six hours.");
            return status + "\r\n" + StoreUpdateTimeText(state, attempted);
        }

        internal static string StoreUpdateTip(StoreUpdateState state, DateTime? attempted = null)
        {
            string status = state == StoreUpdateState.Available ? Loc.T("A Companion update is available. ")
                : state == StoreUpdateState.NoUpdate ? Loc.T("The last Store check found no update. ")
                : state == StoreUpdateState.Unavailable ? Loc.T("The automatic Store check was unavailable. ") : "";
            return status + Loc.T("Open Microsoft Store to check and install updates when convenient. The Companion never installs an update itself.\r\n")
                + StoreUpdateTimeText(state, attempted) + Loc.T(" Quiet checks run every six hours.");
        }

        internal static string UpdateMenuText(bool storePackage)
        {
            return storePackage ? Loc.T("Check Microsoft Store for Updates") : Loc.T("Check for Updates");
        }

        internal static string UpdateHelpText(bool storePackage)
        {
            return storePackage
                ? Loc.T("Store Updates: Companion quietly checks Microsoft Store after startup and then at most once every six hours, including while in the tray. Advanced and the Store button tooltip show the last check time in your local time. A failed or incomplete check is shown as an attempt. Update available means the Store reported an update. Click to open the official Store page and install when convenient. The Companion does not contact GitHub.")
                : Loc.T("Check for Updates: Make a one-time HTTPS request to the official GitHub Releases API. Update checks never run automatically.");
        }

        internal static string PrivacyNetworkText(bool storePackage)
        {
            return storePackage
                ? Loc.T("The Companion does not collect telemetry, credentials, chat, or gameplay data. It does not configure Windows startup persistence or inspect process security tokens. Store installations quietly ask Microsoft's Windows Store service about available Companion updates after startup, at most once every six hours. Failed attempts also wait six hours before retrying. A local cache stores the check time, build and result. Clicking Store Updates or Update available opens the official Store page; Microsoft Store manages downloading and installation.")
                : Loc.T("The Companion does not collect telemetry, credentials, chat, or gameplay data. It does not configure Windows startup persistence or inspect process security tokens. The Companion itself contacts the official GitHub Releases API only when you click Check for Updates. Release checksums, source, and build provenance are published with official GitHub releases.");
        }
    }

    internal enum StoreUpdateState { NotChecked, NoUpdate, Available, Unavailable }

    // Separate from layout preferences. A failed cache write skips the query,
    // so restarting the app cannot turn an unavailable Store into rapid retries.
    internal sealed class StoreUpdateCache
    {
        internal static readonly TimeSpan Interval = TimeSpan.FromHours(6);
        private readonly string path;
        private readonly string version;
        internal StoreUpdateCache(string path, string version) { this.path = path; this.version = version; }

        private Dictionary<string, string> Read()
        {
            if (File.Exists(path) && new FileInfo(path).Length > 4096) return new Dictionary<string, string>();
            return PreferenceFile.Read(path);
        }

        private static bool TryTime(IDictionary<string, string> values, DateTime now, out DateTime attempted)
        {
            string text;
            attempted = default(DateTime);
            return values.TryGetValue("AttemptUtc", out text)
                && DateTime.TryParseExact(text, "o", CultureInfo.InvariantCulture,
                    DateTimeStyles.RoundtripKind, out attempted)
                && attempted.Kind == DateTimeKind.Utc && attempted <= now + Interval;
        }

        internal StoreUpdateState Cached(DateTime now)
        {
            var values = Read(); DateTime attempted; string state, savedVersion; StoreUpdateState parsed;
            if (TryTime(values, now, out attempted) && now - attempted < Interval
                && values.TryGetValue("Build", out savedVersion) && savedVersion == version
                && values.TryGetValue("State", out state) && Enum.TryParse(state, out parsed)
                && Enum.IsDefined(typeof(StoreUpdateState), parsed)) return parsed;
            return StoreUpdateState.NotChecked;
        }

        internal DateTime? LastAttemptUtc(DateTime now)
        {
            DateTime attempted;
            return TryTime(Read(), now, out attempted) ? (DateTime?)attempted : null;
        }

        internal TimeSpan UntilDue(DateTime now)
        {
            DateTime attempted;
            return TryTime(Read(), now, out attempted) && now - attempted < Interval
                ? attempted + Interval - now : TimeSpan.Zero;
        }

        internal bool TryClaim(DateTime now)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            using (var gate = new FileStream(path + ".lock", FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None))
            {
                if (UntilDue(now) > TimeSpan.Zero) return false;
                PreferenceFile.Write(path, new Dictionary<string, string> {
                    { "Build", version }, { "AttemptUtc", now.ToString("o", CultureInfo.InvariantCulture) },
                    { "State", StoreUpdateState.NotChecked.ToString() } });
                return true;
            }
        }

        internal void Complete(DateTime attempted, StoreUpdateState state)
        {
            using (var gate = new FileStream(path + ".lock", FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None))
            {
                var values = Read(); string saved;
                string savedVersion;
                if (!values.TryGetValue("Build", out savedVersion) || savedVersion != version
                    || !values.TryGetValue("AttemptUtc", out saved)
                    || saved != attempted.ToString("o", CultureInfo.InvariantCulture)) return;
                values["State"] = state.ToString();
                PreferenceFile.Write(path, values);
            }
        }
    }

    internal static class StoreUpdateCheck
    {
        private static void Observe(Task task)
        {
            task.ContinueWith(t => { var observed = t.Exception; },
                TaskContinuationOptions.OnlyOnFaulted | TaskContinuationOptions.ExecuteSynchronously);
        }
        internal static bool Eligible(bool storePackage)
        {
#if UI_PREVIEW || RDP_TEST || HDR_DPI_DIAGNOSTICS_TEST || GRAININESS_TEST || FOREVER_GRAPHICS_RECOVERY_TEST || RETAIL_GRAPHICS_RECOVERY_TEST || CLASSIC_GRAPHICS_RECOVERY_TEST
            return false;
#else
            return storePackage;
#endif
        }

        internal static async Task<StoreUpdateState> RunAsync(
            Func<CancellationToken, Task<StoreUpdateState>> query, int timeoutMilliseconds, CancellationToken lifetime)
        {
            using (var cancellation = CancellationTokenSource.CreateLinkedTokenSource(lifetime))
            {
                Task<StoreUpdateState> pending = null;
                try
                {
                    lifetime.ThrowIfCancellationRequested();
                    pending = query(cancellation.Token);
                    if (await Task.WhenAny(pending, Task.Delay(timeoutMilliseconds, lifetime)) != pending)
                    {
                        cancellation.Cancel();
                        // A provider that ignores cancellation must not block shutdown or
                        // publish a late result. Observe eventual faults without UI work.
                        Observe(pending);
                        return StoreUpdateState.Unavailable;
                    }
                    lifetime.ThrowIfCancellationRequested();
                    return await pending;
                }
                catch (Exception)
                {
                    if (pending != null) Observe(pending);
                    return StoreUpdateState.Unavailable;
                }
            }
        }
    }

    internal static class StoreUpdateRuntime
    {
        [ComImport, Guid("3E68D4BD-7135-4D10-8018-9FB6D9F33FA1"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IInitializeWithWindow { void Initialize(IntPtr owner); }

        // Bind only the OS-provided WinRT metadata and framework async bridge.
        // This keeps portable/Wine builds free of a mandatory Windows SDK runtime
        // dependency. No package download or install API is invoked here.
        internal static MethodInfo TaskAdapter(Type resultType)
        {
            var bridge = Assembly.Load("System.Runtime.WindowsRuntime, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b77a5c561934e089");
            foreach (var method in bridge.GetType("System.WindowsRuntimeSystemExtensions").GetMethods())
            {
                var parameters = method.GetParameters();
                if (method.Name == "AsTask" && method.IsGenericMethodDefinition
                    && method.GetGenericArguments().Length == 1 && parameters.Length == 2
                    && parameters[0].ParameterType.IsGenericType
                    && parameters[0].ParameterType.GetGenericTypeDefinition().FullName == "Windows.Foundation.IAsyncOperation`1"
                    && parameters[1].ParameterType == typeof(CancellationToken)) return method.MakeGenericMethod(resultType);
            }
            throw new PlatformNotSupportedException(Loc.T("The Windows Store async bridge is unavailable."));
        }

        internal static async Task<StoreUpdateState> QueryAsync(IntPtr owner, CancellationToken cancellation)
        {
            cancellation.ThrowIfCancellationRequested();
            Type type = Type.GetType("Windows.Services.Store.StoreContext, Windows, ContentType=WindowsRuntime", true);
            MethodInfo query = type.GetMethod("GetAppAndOptionalStorePackageUpdatesAsync");
            MethodInfo adapter = TaskAdapter(query.ReturnType.GetGenericArguments()[0]);
            object context = type.GetMethod("GetDefault").Invoke(null, null);
            ((IInitializeWithWindow)context).Initialize(owner);
            object operation = query.Invoke(context, null);
            var task = (Task)adapter.Invoke(null, new object[] { operation, cancellation });
            await task;
            var updates = (System.Collections.IEnumerable)task.GetType().GetProperty("Result").GetValue(task, null);
            var iterator = updates.GetEnumerator();
            try { return iterator.MoveNext() ? StoreUpdateState.Available : StoreUpdateState.NoUpdate; }
            finally { var disposable = iterator as IDisposable; if (disposable != null) disposable.Dispose(); GC.KeepAlive(context); }
        }
    }

    internal static class RestoreGeometry
    {
        // Coordinates may be negative on monitors left of/above the primary.
        internal static Rectangle Fit(Rectangle desired, Rectangle workArea)
        {
            int width = Math.Max(1, Math.Min(desired.Width, workArea.Width));
            int height = Math.Max(1, Math.Min(desired.Height, workArea.Height));
            return new Rectangle(
                Math.Max(workArea.Left, Math.Min(desired.Left, workArea.Right - width)),
                Math.Max(workArea.Top, Math.Min(desired.Top, workArea.Bottom - height)), width, height);
        }
    }

    // Read-only Windows display state. This describes desktop outputs, not WoW's
    // swap chain or whether Auto HDR / a driver filter is active for the game.
    internal static class DisplayIdentity
    {
        internal sealed class ActivePath { internal string Device, Identity, FriendlyName, Detail; }
        internal sealed class Child { internal string Identity, LegacyIdentity; }
        internal sealed class State
        {
            internal string Identity, LegacyIdentity, FriendlyName, Detail;
            internal string[] Targets;
        }
        private const string MirrorPrefix = "Offhand-Mirror-1-";

        internal static bool IsMirror(string identity)
        {
            return identity != null && identity.StartsWith(MirrorPrefix, StringComparison.OrdinalIgnoreCase);
        }

        internal static string MirrorIdentity(string[] targets)
        {
            string[] canonical = Array.ConvertAll(targets, value => value.ToUpperInvariant());
            Array.Sort(canonical, StringComparer.Ordinal);
            using (var bytes = new MemoryStream())
            using (var writer = new BinaryWriter(bytes))
            using (var sha = SHA256.Create())
            {
                foreach (string target in canonical) writer.Write(target);
                writer.Flush();
                return MirrorPrefix + BitConverter.ToString(sha.ComputeHash(bytes.ToArray())).Replace("-", "");
            }
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        internal struct TargetName
        {
            internal DisplayColor.Header Header;
            internal uint Flags, Technology;
            internal ushort EdidManufacturer, EdidProduct;
            internal uint ConnectorInstance;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] internal string Name;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] internal string Path;
        }
        [DllImport("user32.dll", EntryPoint = "DisplayConfigGetDeviceInfo", ExactSpelling = true)]
        private static extern int GetTargetName(ref TargetName name);

        // Null paths mean the API is unsupported. An empty successful snapshot,
        // or missing target must never fall back to child zero.
        internal static State Resolve(string device, IList<ActivePath> paths, IList<Child> children, string failure)
        {
            var state = new State();
            if (paths == null)
            {
                if (failure != null) { state.Detail = failure; return state; }
                if (children.Count != 1 || string.IsNullOrWhiteSpace(children[0].Identity))
                { state.Detail = Loc.T("Active display paths unavailable; monitor entries are missing or ambiguous"); return state; }
                state.Identity = children[0].Identity.Trim();
                state.LegacyIdentity = children[0].LegacyIdentity;
                state.Detail = Loc.T("Single monitor interface fallback (active display paths unsupported)");
                return state;
            }
            ActivePath match = null;
            var targets = new SortedSet<string>(StringComparer.OrdinalIgnoreCase);
            var names = new SortedSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (var path in paths)
            {
                if (!string.Equals(path.Device, device, StringComparison.OrdinalIgnoreCase)) continue;
                if (string.IsNullOrWhiteSpace(path.Identity))
                { state.Detail = path.Detail ?? Loc.T("Windows did not identify an active monitor target for this display"); return state; }
                string target = path.Identity.Trim();
                if (target.Contains("|") || !targets.Add(target))
                { state.Detail = Loc.T("Windows returned an ambiguous active monitor target"); return state; }
                if (!string.IsNullOrWhiteSpace(path.FriendlyName)) names.Add(path.FriendlyName.Trim());
                match = path;
            }
            if (match == null)
            { state.Detail = Loc.T("Windows did not identify an active monitor target for this display"); return state; }
            foreach (var path in paths)
                if (!string.Equals(path.Device, device, StringComparison.OrdinalIgnoreCase)
                    && !string.IsNullOrWhiteSpace(path.Identity) && targets.Contains(path.Identity.Trim()))
                { state.Detail = Loc.T("Windows reported the same physical target on different desktop sources"); return state; }
            state.Targets = new List<string>(targets).ToArray();
            if (targets.Count > 1)
            {
                state.Identity = MirrorIdentity(state.Targets);
                state.FriendlyName = string.Join(" + ", new List<string>(names).ToArray());
                state.Detail = string.Format(Loc.T("Windows mirrors this desktop area to {0} active targets. Select the area once."), targets.Count);
                return state;
            }
            state.Identity = match.Identity.Trim();
            state.FriendlyName = string.IsNullOrWhiteSpace(match.FriendlyName) ? null : match.FriendlyName.Trim();
            int aliases = 0;
            foreach (var child in children)
                if (string.Equals(child.Identity, state.Identity, StringComparison.OrdinalIgnoreCase))
                { aliases++; state.LegacyIdentity = child.LegacyIdentity; }
            if (aliases != 1) state.LegacyIdentity = null;
            state.Detail = Loc.T("Windows active display path");
            return state;
        }

        private static List<ActivePath> ReadPaths(out string failure)
        {
            failure = null;
            try
            {
                for (int attempt = 0; attempt < 3; attempt++)
                {
                    uint count, modes;
                    int result = DisplayColor.GetDisplayConfigBufferSizes(2, out count, out modes);
                    if (result == 50) return null; // ERROR_NOT_SUPPORTED, including older display drivers.
                    if (result != 0) { failure = Loc.T("Active display enumeration failed: ") + result; return null; }
                    if (count > 256 || modes > 1024) { failure = Loc.T("Active display enumeration exceeded safe limits"); return null; }
                    var paths = new DisplayColor.Path[Math.Max(1u, count)];
                    var modeInfo = new DisplayColor.ModeInfo[Math.Max(1u, modes)];
                    result = DisplayColor.QueryDisplayConfig(2, ref count, paths, ref modes, modeInfo, IntPtr.Zero);
                    if (result == 122) continue;
                    if (result == 50) return null;
                    if (result != 0) { failure = Loc.T("Active display query failed: ") + result; return null; }
                    var values = new List<ActivePath>();
                    var sources = new Dictionary<string, DisplayColor.Header>(StringComparer.OrdinalIgnoreCase);
                    for (int i = 0; i < count; i++)
                    {
                        var source = new DisplayColor.SourceName { Header = new DisplayColor.Header { Type = 1,
                            Size = (uint)Marshal.SizeOf(typeof(DisplayColor.SourceName)), Adapter = paths[i].Source.Adapter, Id = paths[i].Source.Id } };
                        int sourceResult = DisplayColor.GetSourceName(ref source);
                        if (sourceResult != 0 || string.IsNullOrWhiteSpace(source.Name))
                        { failure = Loc.T("Windows could not identify an active display source (result ") + sourceResult + ")"; return null; }
                        DisplayColor.Header earlier;
                        if (sources.TryGetValue(source.Name, out earlier) && (earlier.Id != source.Header.Id
                            || earlier.Adapter.Low != source.Header.Adapter.Low || earlier.Adapter.High != source.Header.Adapter.High))
                        { failure = Loc.T("Windows reported different desktop sources with the same display name"); return null; }
                        sources[source.Name] = source.Header;
                        var target = new TargetName { Header = new DisplayColor.Header { Type = 2,
                            Size = (uint)Marshal.SizeOf(typeof(TargetName)), Adapter = paths[i].Target.Adapter, Id = paths[i].Target.Id } };
                        int named = GetTargetName(ref target);
                        values.Add(new ActivePath { Device = source.Name,
                            Identity = named == 0 && paths[i].Target.Available != 0 ? target.Path : null,
                            FriendlyName = named == 0 && paths[i].Target.Available != 0 && !string.IsNullOrWhiteSpace(target.Name) ? target.Name.Trim() : null,
                            Detail = named != 0 ? Loc.T("Active monitor target name query failed: ") + named
                                : paths[i].Target.Available == 0 ? Loc.T("Active monitor target is unavailable")
                                : Loc.T("Windows returned an empty active monitor device path") });
                    }
                    return values;
                }
                failure = Loc.T("Display configuration kept changing; try again after reconnecting displays");
            }
            catch (DllNotFoundException) { }
            catch (EntryPointNotFoundException) { }
            return null;
        }

        private static List<Child> ReadChildren(string device)
        {
            var children = new List<Child>();
            for (uint index = 0; index < 256; index++)
            {
                var current = new NativeMethods.DISPLAY_DEVICE();
                current.cb = Marshal.SizeOf(typeof(NativeMethods.DISPLAY_DEVICE));
                if (!NativeMethods.EnumDisplayDevices(device, index, ref current, 1)) return children;
                var legacy = new NativeMethods.DISPLAY_DEVICE();
                legacy.cb = current.cb;
                bool found = NativeMethods.EnumDisplayDevices(device, index, ref legacy, 0);
                children.Add(new Child { Identity = (current.DeviceID ?? "").Trim(),
                    LegacyIdentity = found && !string.IsNullOrWhiteSpace(legacy.DeviceID) ? legacy.DeviceID.Trim() : null });
            }
            // Do not accept a truncated enumeration as a unique legacy alias.
            return new List<Child>();
        }

        internal static Dictionary<string, State> Read(IEnumerable<string> devices)
        {
            string failure;
            var paths = ReadPaths(out failure);
            var result = new Dictionary<string, State>(StringComparer.OrdinalIgnoreCase);
            foreach (string device in devices)
                result[device] = Resolve(device, paths, ReadChildren(device), failure);
            if (paths != null)
            {
                bool incomplete = false;
                foreach (State state in result.Values) if (state.Identity == null) incomplete = true;
                foreach (var path in paths)
                    if (!result.ContainsKey(path.Device))
                    {
                        foreach (State state in result.Values)
                        {
                            state.Identity = state.LegacyIdentity = null;
                            state.Detail = Loc.T("Windows display enumeration changed. Wait for the displays to settle.");
                        }
                        break;
                    }
                if (incomplete)
                    foreach (State state in result.Values)
                        if (IsMirror(state.Identity))
                        {
                            state.Identity = null;
                            state.Detail = Loc.T("Windows could not verify every active target for the mirrored display. Wait for a complete display reading.");
                        }
            }
            return result;
        }
    }

    // Explanations only. Span authorization stays in MonitorSelection and the
    // existing confirmation/session guards; this never repairs or saves a plan.
    internal static class DisplaySelectionFeedback
    {
        internal sealed class State
        {
            internal string Code, Message;
        }

        internal static string Label(MonitorSelection.Display display, int index)
        {
            return string.Format(Loc.T("Display {0} ({1}x{2})"), index + 1, display.Bounds.Width, display.Bounds.Height);
        }

        // The order is deliberate. Keep the chosen game and workspace in
        // their roles, even when the added display sorts before both.
        internal static int[] ThirdDisplayDraft(IList<MonitorSelection.Display> displays, IList<int> pair, int game, int added)
        {
            if (pair.Count != 2 || !pair.Contains(game) || pair.Contains(added) || pair[0] == pair[1]) return null;
            int[] roles = { game, pair[0] == game ? pair[1] : pair[0], added };
            if (Inspect(displays, roles, game).Code != "IDENTITY_BINDINGS_PRESENT") return null;
            foreach (int index in roles) if (DisplayIdentity.IsMirror(displays[index].StableId)) return null;
            return roles;
        }

        internal static State Inspect(IList<MonitorSelection.Display> displays, IList<int> selected, int mainhand)
        {
            if (displays == null || selected == null)
                return new State { Code = "SELECTION_UNAVAILABLE", Message = Loc.T("Display selection is unavailable. Review the checked displays and Mainhand, then try again.") };
            if (selected.Count == 0)
                return new State { Code = "NO_CHECKED_DISPLAYS", Message = Loc.T("No displays are checked. Check the displays you want to use, then choose Mainhand (game).") };
            if (mainhand < 0 || mainhand >= displays.Count)
                return new State { Code = "MAINHAND_NOT_SELECTED", Message = Loc.T("No Mainhand display is selected. Choose Mainhand (game) from the checked displays.") };
            if (!selected.Contains(mainhand))
                return new State { Code = "MAINHAND_NOT_CHECKED", Message = Loc.T("The Mainhand display is not checked. Check it in the display list, or choose a checked display as Mainhand (game).") };
            var missing = new List<string>();
            var identityDetails = new List<string>();
            foreach (int index in selected)
            {
                if (index < 0 || index >= displays.Count || displays[index] == null)
                    return new State { Code = "SELECTION_UNAVAILABLE", Message = Loc.T("The display selection changed. Review the checked displays and Mainhand, then try again.") };
                var display = displays[index];
                if (!string.IsNullOrWhiteSpace(display.StableId)) continue;
                string label = Label(display, index);
                missing.Add(label);
                if (!string.IsNullOrWhiteSpace(display.IdentityDetail))
                    identityDetails.Add(label + " [" + display.IdentityDetail + "]");
            }
            if (missing.Count > 0)
            {
                string message = Loc.T("Companion could not read a monitor identity for ") + string.Join(", ", missing.ToArray()) + ".";
                if (identityDetails.Count > 0)
                    message += Environment.NewLine + string.Join(Environment.NewLine, identityDetails.ToArray());
                return new State { Code = "MISSING_MONITOR_IDENTITY", Message = message + Environment.NewLine
                    + Loc.T("Open Display Diagnostics, click Copy Display Diagnostics, and include the text in your report.") };
            }
            foreach (int index in selected)
                if (MonitorSelection.FindDisplay(displays, displays[index].StableId, null) != index)
                    return new State { Code = "AMBIGUOUS_MONITOR_IDENTITY", Message = Loc.T("Companion could not distinguish the monitor identity for ")
                        + Label(displays[index], index) + Loc.T(". Click Copy Display Diagnostics and send the text with your report.") };
            return new State { Code = "IDENTITY_BINDINGS_PRESENT", Message = Loc.T("Selected displays have monitor identities. The saved plan and remaining span checks still require validation.") };
        }
    }

    internal static class DisplayColor
    {
        internal enum Mode { Unknown, Sdr, Wcg, Hdr }
        internal sealed class State
        {
            internal Mode Active;
            internal bool? HdrSupported;
            internal string Detail;
            internal string Label
            {
                get
                {
                    if (Active == Mode.Hdr) return Loc.T("HDR on");
                    if (Active == Mode.Wcg) return Loc.T("SDR (wide color)");
                    if (Active == Mode.Sdr) return HdrSupported == true ? Loc.T("SDR, HDR available") : "SDR";
                    return Loc.T("Color mode unavailable");
                }
            }
        }

        internal static string Guidance { get { return Loc.T("Offhand spans one WoW window across the selected displays. Mixed HDR/SDR output may cause excessive brightness or washed-out colors. ") +
            Loc.T("This message identifies a possible compatibility issue, not a confirmed rendering problem. Spanning remains available.\r\n\r\n") +
            Loc.T("1. If you use Windows Auto HDR or NVIDIA RTX HDR for WoW, disable that game HDR feature and restart WoW. Leave Windows HDR on for this first comparison.\r\n\r\n") +
            Loc.T("2. If brightness remains incorrect, compare with Windows HDR disabled on the HDR display. Restore your preferred settings after testing.\r\n\r\n") +
            Loc.T("3. Include the copied display diagnostics, WoW version, Windows version, GPU/driver and monitor models when reporting the result.\r\n\r\n") +
            Loc.T("Detection reads Windows display modes. It cannot tell whether WoW, Auto HDR or a driver filter is producing HDR, measure image brightness, or correct colors. ") +
            Loc.T("No HDR, driver or game settings are changed by the Companion. Older Windows versions, drivers and Wine may not provide an unambiguous HDR mode."); } }

        [StructLayout(LayoutKind.Sequential)]
        internal struct Luid { internal uint Low; internal int High; }
        [StructLayout(LayoutKind.Sequential)]
        internal struct Header { internal uint Type, Size; internal Luid Adapter; internal uint Id; }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        internal struct SourceName
        {
            internal Header Header;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] internal string Name;
        }
        [StructLayout(LayoutKind.Sequential)]
        internal struct ColorInfo
        {
            internal Header Header;
            internal uint Flags, Encoding, Bits, ActiveMode;
        }
        [StructLayout(LayoutKind.Sequential)]
        internal struct Source { internal Luid Adapter; internal uint Id, ModeIndex, Status; }
        [StructLayout(LayoutKind.Sequential)]
        internal struct Target
        {
            internal Luid Adapter;
            internal uint Id, ModeIndex, Technology, Rotation, Scaling, RefreshNumerator, RefreshDenominator, Scanline;
            internal int Available;
            internal uint Status;
        }
        [StructLayout(LayoutKind.Sequential)]
        internal struct Path { internal Source Source; internal Target Target; internal uint Flags; }
        [StructLayout(LayoutKind.Explicit, Size = 64)]
        internal struct ModeInfo { [FieldOffset(0)] internal uint Type; }

        [DllImport("user32.dll")]
        internal static extern int GetDisplayConfigBufferSizes(uint flags, out uint paths, out uint modes);
        [DllImport("user32.dll")]
        internal static extern int QueryDisplayConfig(uint flags, ref uint pathCount, [Out] Path[] paths,
            ref uint modeCount, [Out] ModeInfo[] modes, IntPtr topology);
        [DllImport("user32.dll", EntryPoint = "DisplayConfigGetDeviceInfo", CharSet = CharSet.Unicode)]
        internal static extern int GetSourceName(ref SourceName name);
        [DllImport("user32.dll", EntryPoint = "DisplayConfigGetDeviceInfo")]
        private static extern int GetColorInfo(ref ColorInfo info);

        internal static State DecodeModern(uint flags, uint mode)
        {
            return new State { Active = mode == 2 ? Mode.Hdr : mode == 1 ? Mode.Wcg : mode == 0 ? Mode.Sdr : Mode.Unknown,
                HdrSupported = (flags & 16) != 0, Detail = Loc.T("Windows active color mode=") + mode + "; flags=" + flags };
        }

        internal static State DecodeLegacy(uint flags)
        {
            // Legacy AdvancedColorEnabled can also mean WCG on newer Windows.
            // Never advertise it as confirmed HDR, or infer HDR capability from
            // AdvancedColorSupported. A successful modern query resolves both.
            return new State { Active = (flags & 2) == 0 ? Mode.Sdr : Mode.Unknown,
                Detail = Loc.T("Legacy advanced color flags=") + flags + Loc.T("; HDR-specific state unavailable") };
        }

        private static State ReadTarget(Target target)
        {
            ColorInfo info = new ColorInfo();
            info.Header = new Header { Type = 15, Size = (uint)Marshal.SizeOf(typeof(ColorInfo)), Adapter = target.Adapter, Id = target.Id };
            int modern = GetColorInfo(ref info);
            if (modern == 0) return DecodeModern(info.Flags, info.ActiveMode);
            // The legacy structure ends before ActiveMode (32 bytes).
            info = new ColorInfo();
            info.Header = new Header { Type = 9, Size = 32, Adapter = target.Adapter, Id = target.Id };
            int legacy = GetColorInfo(ref info);
            if (legacy == 0) return DecodeLegacy(info.Flags);
            return new State { Detail = Loc.T("Windows color query failed: modern=") + modern + ", legacy=" + legacy };
        }

        internal static void Merge(Dictionary<string, State> states, string device, State value)
        {
            // A cloned source can drive multiple physical targets. Conflicting
            // target modes must not silently become whichever target came last.
            State previous;
            if (states.TryGetValue(device, out previous))
                states[device] = new State { Detail = Loc.T("Multiple active targets share this display source; color mode is ambiguous") };
            else states[device] = value;
        }

        internal static Dictionary<string, State> Read(out string failure)
        {
            failure = null;
            var states = new Dictionary<string, State>(StringComparer.OrdinalIgnoreCase);
            try
            {
                // Retry only a bounded number of times if hotplug changes the
                // required buffer sizes between enumeration calls.
                for (int attempt = 0; attempt < 3; attempt++)
                {
                    uint pathCount, modeCount;
                    int result = GetDisplayConfigBufferSizes(2, out pathCount, out modeCount);
                    if (result != 0) { failure = Loc.T("Windows display enumeration failed: ") + result; return states; }
                    if (pathCount > 256 || modeCount > 1024) { failure = Loc.T("Windows display enumeration exceeded safe limits"); return states; }
                    var paths = new Path[pathCount];
                    var modes = new ModeInfo[modeCount];
                    result = QueryDisplayConfig(2, ref pathCount, paths, ref modeCount, modes, IntPtr.Zero);
                    if (result == 122) continue;
                    if (result != 0) { failure = Loc.T("Windows display query failed: ") + result; return states; }
                    for (int i = 0; i < pathCount; i++)
                    {
                        SourceName name = new SourceName();
                        name.Header = new Header { Type = 1, Size = (uint)Marshal.SizeOf(typeof(SourceName)),
                            Adapter = paths[i].Source.Adapter, Id = paths[i].Source.Id };
                        if (GetSourceName(ref name) != 0 || string.IsNullOrEmpty(name.Name)) continue;
                        Merge(states, name.Name, ReadTarget(paths[i].Target));
                    }
                    return states;
                }
                failure = Loc.T("Display configuration kept changing; color mode unavailable");
            }
            catch (DllNotFoundException) { failure = Loc.T("Windows color detection is unavailable on this system"); }
            catch (EntryPointNotFoundException) { failure = Loc.T("Windows color detection is unavailable on this system"); }
            catch (NotSupportedException) { failure = Loc.T("Windows color detection is unsupported on this system"); }
            return states;
        }

        internal static State Lookup(Dictionary<string, State> states, string device, string failure)
        {
            State state;
            return device != null && states.TryGetValue(device, out state) ? state :
                new State { Detail = failure ?? Loc.T("No unambiguous active Windows output matched this display") };
        }

        internal static bool IsMixed(State mainhand, State workspace, bool singleSplit)
        {
            return !singleSplit && ((mainhand.Active == Mode.Hdr && (workspace.Active == Mode.Sdr || workspace.Active == Mode.Wcg))
                || (workspace.Active == Mode.Hdr && (mainhand.Active == Mode.Sdr || mainhand.Active == Mode.Wcg)));
        }
    }

    internal static class DisplayScaling
    {
        internal sealed class State
        {
            internal int? Percent;
            internal string Detail;
            internal string Label { get { return Percent.HasValue ? Percent.Value + Loc.T("% scale") : Loc.T("Scale unavailable"); } }
        }

        internal static string BlurrySpanRecovery { get { return Loc.T("If the world and text look blurry, click Restore Window, apply Windowed in WoW's Graphics settings, then click Span WoW Now."); } }
        internal static string FullscreenExplanation { get { return Loc.T("In Fullscreen (Windowed), WoW can keep drawing a single monitor's image while the window spans several displays. Enlarging that image softens scenery and text together, even at 100% render scale."); } }
        internal static string Guidance { get { return Loc.T("The display percentages describe Windows scaling, not the monitor's physical pixel density, WoW's UI scale or its render resolution. ") +
            Loc.T("Different scales, or scales above 100%, are supported configurations and do not by themselves indicate a problem.\r\n\r\n") +
            FullscreenExplanation + " " + BlurrySpanRecovery + "\r\n\r\n" +
            Loc.T("If the problem continues in Windowed mode:\r\n\r\n") +
            Loc.T("1. Confirm each monitor uses its recommended native resolution in Windows Display Settings. Record each display's Scale setting.\r\n\r\n") +
            Loc.T("2. Compare Restore Window with the same scene after Span WoW Now. Include the copied display diagnostics and /offhand diag in your report.\r\n\r\n") +
            Loc.T("3. If needed, temporarily compare both monitors at the same Windows scale, then restart WoW and span again. ") +
            Loc.T("Restore your preferred scales after testing. Follow any Windows sign-out prompt before comparing results.\r\n\r\n") +
            Loc.T("The Companion does not change Windows scaling, compatibility overrides, WoW UI scale or render scale. ") +
            Loc.T("Detected percentages do not prove that Windows is stretching WoW or identify the cause of blur."); } }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        internal struct MonitorInfo
        {
            internal uint Size;
            internal NativeMethods.RECT Bounds, WorkArea;
            internal uint Flags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] internal string Device;
        }
        [DllImport("user32.dll")]
        private static extern IntPtr MonitorFromRect(ref NativeMethods.RECT rect, uint flags);
        [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "GetMonitorInfoW")]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GetMonitorInfo(IntPtr monitor, ref MonitorInfo info);
        [DllImport("shcore.dll")]
        private static extern int GetScaleFactorForMonitor(IntPtr monitor, out int scale);

        internal static State FromResult(int result, int percent)
        {
            // Windows can return a default factor even on failure. Never turn
            // that fallback into an observed 100% scale.
            return result == 0 && percent > 0 && percent <= 1000
                ? new State { Percent = percent, Detail = "Windows GetScaleFactorForMonitor=" + percent + "%" }
                : new State { Detail = Loc.T("Windows scale query unavailable: result=") + result + "; value=" + percent };
        }

        internal static State Read(MonitorSelection.Display display)
        {
            if (display == null) return new State { Detail = Loc.T("No selected display to query") };
            try
            {
                var rect = new NativeMethods.RECT { Left = display.Bounds.Left, Top = display.Bounds.Top,
                    Right = display.Bounds.Right, Bottom = display.Bounds.Bottom };
                IntPtr monitor = MonitorFromRect(ref rect, 0); // No primary/nearest fallback.
                var info = new MonitorInfo { Size = (uint)Marshal.SizeOf(typeof(MonitorInfo)) };
                if (monitor == IntPtr.Zero || !GetMonitorInfo(monitor, ref info)
                    || !string.Equals(info.Device, display.DeviceName, StringComparison.OrdinalIgnoreCase))
                    return new State { Detail = Loc.T("Selected display no longer matches a Windows monitor") };
                int percent;
                int result = GetScaleFactorForMonitor(monitor, out percent);
                return FromResult(result, percent);
            }
            catch (DllNotFoundException) { return new State { Detail = Loc.T("Windows scale detection is unavailable on this system") }; }
            catch (EntryPointNotFoundException) { return new State { Detail = Loc.T("Windows scale detection is unavailable on this system") }; }
            catch (NotSupportedException) { return new State { Detail = Loc.T("Windows scale detection is unsupported on this system") }; }
        }

        internal static bool IsMixed(State game, State work, bool singleSplit)
        {
            return !singleSplit && game.Percent.HasValue && work.Percent.HasValue && game.Percent != work.Percent;
        }

        internal static string Summary(State game, State work, bool singleSplit)
        {
            if (!game.Percent.HasValue || (!singleSplit && !work.Percent.HasValue))
                return Loc.T("Windows scale unavailable for one or more selected displays.");
            if (IsMixed(game, work, singleSplit))
                return Loc.T("Different Windows scales detected. This is supported; see troubleshooting if WoW looks blurry.");
            return singleSplit ? Loc.T("One physical display uses ") + game.Percent + Loc.T("% Windows scaling.")
                : Loc.T("Both selected displays use ") + game.Percent + Loc.T("% Windows scaling.");
        }

        internal static string Summary(IList<State> selected)
        {
            if(selected==null||selected.Count==0)return Loc.T("Windows scale unavailable for one or more selected displays.");
            int? first=null;bool mixed=false;
            foreach(var state in selected){if(state==null||!state.Percent.HasValue)return Loc.T("Windows scale unavailable for one or more selected displays.");
                if(first.HasValue&&first.Value!=state.Percent.Value)mixed=true;first=state.Percent;}
            if(selected.Count==1)return Loc.T("Selected display uses ")+first+Loc.T("% Windows scaling.");
            return mixed?Loc.T("Different Windows scales detected. Physical multi-monitor DPI testing remains pending. See Display Troubleshooting.")
                : Loc.T("All ")+selected.Count+Loc.T(" selected displays use ")+first+Loc.T("% Windows scaling.");
        }
    }

    internal static class MonitorSelection
    {
        internal sealed class Display
        {
            internal int Index;
            internal string DeviceName;
            internal string StableId;
            internal string LegacyStableId;
            internal string FriendlyName;
            internal string IdentityDetail;
            internal string[] Targets;
            internal Rectangle Bounds;
            internal Rectangle WorkArea;
            internal bool Primary;
        }

        internal static int DeviceOrdinal(string deviceName)
        {
            if (string.IsNullOrWhiteSpace(deviceName)) return int.MaxValue;
            var match = Regex.Match(deviceName.Trim(), @"(?:^|\\)DISPLAY(\d+)$", RegexOptions.IgnoreCase);
            int ordinal;
            return match.Success && int.TryParse(match.Groups[1].Value, out ordinal) && ordinal > 0
                ? ordinal : int.MaxValue;
        }

        // Order displays deterministically by Windows GDI device number
        // (\\.\DISPLAY1, \\.\DISPLAY2, ...) so Companion display numbers match
        // Windows even when a secondary monitor is physically left of primary.
        internal static List<Display> SortDisplays(IList<Display> displays)
        {
            var ordered = new List<Display>();
            if (displays == null) return ordered;
            foreach (var display in displays)
                if (display != null) ordered.Add(display);
            ordered.Sort((a, b) =>
            {
                int cmp = DeviceOrdinal(a.DeviceName).CompareTo(DeviceOrdinal(b.DeviceName));
                if (cmp != 0) return cmp;
                if (a.Primary != b.Primary) return a.Primary ? -1 : 1;
                cmp = StringComparer.OrdinalIgnoreCase.Compare(a.DeviceName ?? "", b.DeviceName ?? "");
                if (cmp != 0) return cmp;
                cmp = a.Bounds.X.CompareTo(b.Bounds.X);
                if (cmp != 0) return cmp;
                return a.Bounds.Y.CompareTo(b.Bounds.Y);
            });
            for (int i = 0; i < ordered.Count; i++) ordered[i].Index = i;
            return ordered;
        }

        internal sealed class Plan
        {
            internal int[] Indices;
            internal int MainhandIndex;
            internal int WorkspaceIndex;
            internal bool SplitSingle;
            internal bool GameOnLeft;
            internal bool PartialSingle;
            internal bool PartialSecondary;
            internal bool FlexibleLayout;
            internal int TopologySchema { get { return FlexibleLayout ? 3 : MultiRegion ? 2 : 1; } }
            internal WorkspaceRegion[] Workspaces;
            internal string PrimaryWorkspaceId;
            internal string WorkspaceProfileID;
            internal string WorkspaceProfileName;
            internal bool MultiRegion { get { return Workspaces != null; } }
            internal bool IsCustom { get { return PartialSingle || PartialSecondary || MultiRegion; } }
            internal Rectangle Bounds;
            internal Rectangle MainhandBounds;
            internal Rectangle WorkspaceBounds;
        }

        internal sealed class WorkspaceRegion
        {
            internal string Id;
            internal int DisplayIndex;
            internal Rectangle Bounds;
        }

        internal static string WindowPixelSummary(Plan plan, Rectangle? plannedWindow = null)
        {
            Rectangle window = plannedWindow ?? plan.Bounds, game = plan.MainhandBounds;
            if (window.Width <= 0 || window.Height <= 0 || game.Width <= 0 || game.Height <= 0)
                return "";
            long pixels = (long)window.Width * window.Height;
            double ratio = pixels / ((double)game.Width * game.Height);
            return string.Format(Loc.T("Planned WoW window: {0} × {1} = {2:N0} pixels ({3:0.##}× the Mainhand pixel area)."),
                window.Width, window.Height, pixels, ratio);
        }

        internal static string CompareWindowPixels(Plan plan, Size current)
        {
            string summary = WindowPixelSummary(plan);
            if (current.Width <= 0 || current.Height <= 0)
                return summary + Loc.T("\r\nCurrent WoW client dimensions unavailable.");
            long currentPixels = (long)current.Width * current.Height;
            long change = (long)plan.Bounds.Width * plan.Bounds.Height - currentPixels;
            return summary + string.Format(Loc.T("\r\nCurrent WoW client: {0} × {1} = {2:N0} pixels.\r\nChange: {3:+#,0;-#,0;0} pixels ({4:+0.##%;-0.##%;0%})."),
                current.Width, current.Height, currentPixels, change, change / (double)currentPixels);
        }

        internal static bool MultiEnabled(IDictionary<string,string> settings)
        {
            string value;
            return settings.TryGetValue("WorkspaceRegionsEnabled",out value)
                && string.Equals(value,"True",StringComparison.OrdinalIgnoreCase);
        }

        private static Plan CreateMultiPlan(IDictionary<string,string> settings,IList<Display> displays)
        {
            if(displays==null||displays.Count==0)throw new InvalidOperationException(Loc.T("Windows reports no connected displays."));
            Func<string,string> read=key=>settings.ContainsKey(key)?settings[key]:null;
            Func<string,int> number=key=> {int value;if(!int.TryParse(read(key),out value))
                throw new InvalidOperationException(Loc.T("Workspace dimensions are incomplete. Review Workspaces."));return value;};
            if(read("WorkspaceRegionVersion")!="2") throw new InvalidOperationException(Loc.T("Unsupported workspace plan. Review Workspaces."));
            int count=number("WorkspaceRegionCount");
            if(count<1||count>WorkspaceLayoutPlanner.MaximumWorkspaces)throw new InvalidOperationException(Loc.T("Select one to three workspaces."));
            Func<string,int> display=id=> {
                if(string.IsNullOrWhiteSpace(id))throw new InvalidOperationException(Loc.T("A workspace display identity is missing."));
                int found=FindDisplay(displays,id,null);
                if(found == -2)throw new InvalidOperationException(Loc.T("A display identity is ambiguous. Review the connected monitors."));
                if(found<0)throw new InvalidOperationException(Loc.T("A required workspace display is disconnected. Restore WoW or reconnect it."));
                return found;
            };
            int main=display(read("MainhandIdentity"));
            Rectangle game=displays[main].Bounds, bounds=game;
            if(game.Width<960||game.Height<600)throw new InvalidOperationException(Loc.T("The game display must be at least 960 x 600 pixels."));
            var indices=new List<int>{main};var workspaces=new List<WorkspaceRegion>();
            var ids=new HashSet<string>(StringComparer.Ordinal);
            var deviceNames=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            if(string.IsNullOrWhiteSpace(displays[main].DeviceName))throw new InvalidOperationException(Loc.T("The game display device is unavailable."));
            deviceNames.Add(displays[main].DeviceName);
            string primary=read("WorkspacePrimary");Rectangle primaryBounds=Rectangle.Empty;int primaryIndex=-1;
            for(int n=1;n<=count;n++) {
                string prefix="WorkspaceRegion"+n, id=read(prefix+"Id");
                if(string.IsNullOrEmpty(id)||id.Length>32||!Regex.IsMatch(id,@"^[A-Za-z0-9_-]+$")||!ids.Add(id))
                    throw new InvalidOperationException(Loc.T("Workspace IDs must be unique. Review Workspaces."));
                int index=display(read(prefix+"Identity"));
                if(indices.Contains(index))throw new InvalidOperationException(Loc.T("Choose a different monitor for each workspace and the game."));
                if(string.IsNullOrWhiteSpace(displays[index].DeviceName)||!deviceNames.Add(displays[index].DeviceName))
                    throw new InvalidOperationException(Loc.T("Selected display devices are ambiguous. Review the connected monitors."));
                Rectangle monitor=displays[index].Bounds;
                if(number(prefix+"MonitorWidth")!=monitor.Width||number(prefix+"MonitorHeight")!=monitor.Height)
                    throw new InvalidOperationException(Loc.T("A workspace display resolution changed. Review and save its area."));
                int x=number(prefix+"X"),y=number(prefix+"Y"),w=number(prefix+"Width"),h=number(prefix+"Height");
                if(x<0||y<0||w<480||h<600||(long)x+w>monitor.Width||(long)y+h>monitor.Height)
                    throw new InvalidOperationException(Loc.T("Each workspace must fit its monitor and be at least 480 x 600 pixels."));
                Rectangle area;
                try {area=new Rectangle(checked(monitor.Left+x),checked(monitor.Top+y),w,h);}
                catch(OverflowException){throw new InvalidOperationException(Loc.T("Workspace coordinates exceed the supported desktop range."));}
                if(area.IntersectsWith(game))throw new InvalidOperationException(Loc.T("A workspace overlaps the game display."));
                foreach(var previous in workspaces)if(area.IntersectsWith(previous.Bounds))
                    throw new InvalidOperationException(Loc.T("Workspace areas must not overlap."));
                indices.Add(index);workspaces.Add(new WorkspaceRegion{Id=id,DisplayIndex=index,Bounds=area});
                bounds=Rectangle.Union(bounds,area);
                if(id==primary){primaryBounds=area;primaryIndex=index;}
            }
            if(primaryIndex<0)throw new InvalidOperationException(Loc.T("Choose a primary workspace."));
            if(bounds.Width<=0||bounds.Height<=0||bounds.Width>16384||bounds.Height>16384
                || (long)bounds.Width*bounds.Height>(long)game.Width*game.Height*4)
                throw new InvalidOperationException(Loc.T("This workspace plan exceeds the prototype surface budget (16384 pixels per axis and four times the game area). Move or reduce the workspace areas."));
            // A saved selection must account for every workspace and Mainhand.
            var selected=new HashSet<int>();
            foreach(string identity in Tokens(read("MonitorIdentities"),'|')) {
                int index=display(identity);
                if(!selected.Add(index))throw new InvalidOperationException(Loc.T("Selected monitor identities are duplicated. Review Workspaces."));
            }
            if(selected.Count!=indices.Count)throw new InvalidOperationException(Loc.T("Selected monitors differ from the workspace plan. Review Workspaces."));
            foreach(int index in indices)if(!selected.Contains(index))throw new InvalidOperationException(Loc.T("Selected monitors differ from the workspace plan. Review Workspaces."));
            ValidatePhysicalIdentities(displays,indices);
            string profileID=read("WorkspaceProfileID"),profileName=read("WorkspaceProfileName");
            if(profileID!=null&&(!Regex.IsMatch(profileID,"^[a-f0-9]{32}$")||WorkspacePlanProfiles.Name(profileName)!=profileName))
                throw new InvalidOperationException(Loc.T("The workspace profile identity is invalid. Review Workspace profiles."));
            return new Plan{Indices=indices.ToArray(),MainhandIndex=main,WorkspaceIndex=primaryIndex,
                MainhandBounds=game,WorkspaceBounds=primaryBounds,Bounds=bounds,
                Workspaces=workspaces.ToArray(),PrimaryWorkspaceId=primary,WorkspaceProfileID=profileID,WorkspaceProfileName=profileName};
        }

        internal static string AlignmentGuidance(Plan plan, IList<Display> displays, bool actionableOnly = false)
        {
            if (plan == null || plan.Indices == null || plan.Indices.Length != 2 || displays == null) return null;
            int first = plan.Indices[0], second = plan.Indices[1];
            if (first == second || first < 0 || first >= displays.Count || second < 0 || second >= displays.Count)
                return null;

            // Measure whole monitors. A custom workspace may only use a small area of either display.
            Rectangle a = displays[first].Bounds, b = displays[second].Bounds;
            if (a.Width <= 0 || b.Width <= 0 || a.Height <= 0 || b.Height <= 0 || a.IntersectsWith(b)) return null;
            int overlapX = Math.Min(a.Right, b.Right) - Math.Max(a.Left, b.Left);
            int overlapY = Math.Min(a.Bottom, b.Bottom) - Math.Max(a.Top, b.Top);
            bool sideBySide = overlapX == 0 && overlapY > 0;
            bool stacked = overlapY == 0 && overlapX > 0;
            if (!sideBySide && !stacked)
                return Loc.T("These two displays share no edge in Windows. If they sit together, drag them edge to edge in Windows Display Settings.");

            int startOffset = sideBySide ? Math.Abs(a.Top - b.Top) : Math.Abs(a.Left - b.Left);
            int endOffset = sideBySide ? Math.Abs(a.Bottom - b.Bottom) : Math.Abs(a.Right - b.Right);
            if (startOffset == 0 && endOffset == 0) return null;
            string dimension = sideBySide ? Loc.T("height") : Loc.T("width");
            string startEdge = sideBySide ? Loc.T("top") : Loc.T("left");
            string endEdge = sideBySide ? Loc.T("bottom") : Loc.T("right");

            // Any offset that keeps the shorter edge fully covered already has the minimum span.
            int extra = sideBySide ? Math.Min(a.Height, b.Height) - overlapY : Math.Min(a.Width, b.Width) - overlapX;
            string coverage = extra == 0 ? Loc.T("The combined display ") + dimension + Loc.T(" is already at its minimum.")
                : Loc.T("The offset adds ") + extra + Loc.T(" px to the combined display ") + dimension + ".";
            // Report tiny Windows offsets without suggesting a desktop change. All coordinates stay exact.
            const int nearEdgePixels = 8;
            if (extra > nearEdgePixels)
                return coverage + Loc.T(" To reduce it, align the ") + startEdge + Loc.T(" or ") + endEdge + Loc.T(" edges in Windows Display Settings.");
            if (actionableOnly) return null;
            int nearest = Math.Min(startOffset, endOffset);
            if (nearest <= nearEdgePixels)
            {
                string edge = startOffset <= endOffset ? startEdge : endEdge;
                return Loc.T("The ") + edge + Loc.T(" edges ") + (nearest == 0 ? Loc.T("align.") : Loc.T("are ") + nearest + Loc.T(" px apart.")) + " " + coverage;
            }
            return string.Format(Loc.T("The {0} edges are {1} px apart and the {2} edges are {3} px apart. {4}"),
                startEdge, startOffset, endEdge, endOffset, coverage);
        }

        private static string[] Tokens(string value, char separator)
        {
            return string.IsNullOrWhiteSpace(value)
                ? new string[0]
                : value.Split(new char[] { separator }, StringSplitOptions.RemoveEmptyEntries);
        }

        internal static bool HasStableIdentitySettings(IDictionary<string, string> settings)
        {
            string version;
            if (settings == null || !settings.TryGetValue("DisplayIdentityVersion",out version) || version!="2") return false;
            return HasSavedIdentitySettings(settings);
        }

        internal static bool HasSavedIdentitySettings(IDictionary<string,string> settings)
        {
            string version,identities,mainhand;
            if(settings==null || !settings.TryGetValue("DisplayIdentityVersion",out version) || (version!="1" && version!="2")
                || !settings.TryGetValue("MonitorIdentities",out identities) || !settings.TryGetValue("MainhandIdentity",out mainhand)
                || string.IsNullOrWhiteSpace(mainhand))return false;
            var unique=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach(string identity in (identities??"").Split('|'))if(string.IsNullOrWhiteSpace(identity)||identity!=identity.Trim()||!unique.Add(identity))return false;
            return unique.Count>0 && unique.Contains(mainhand);
        }

        // Legacy IDs are read only for reviewed migration/profile recovery.
        // Resolve over both namespaces together; never let an alias hide a collision.
        internal static int FindDisplay(IList<Display> displays, string stableId, string deviceName)
        {
            if(displays==null)return -1;
            int found=-1;
            for(int i=0;i<displays.Count;i++) {
                Display display=displays[i];if(display==null)continue;
                bool match=!string.IsNullOrWhiteSpace(stableId)
                    ? string.Equals(display.StableId,stableId,StringComparison.OrdinalIgnoreCase)
                        || string.Equals(display.LegacyStableId,stableId,StringComparison.OrdinalIgnoreCase)
                    : !string.IsNullOrWhiteSpace(deviceName) && string.Equals(display.DeviceName,deviceName,StringComparison.OrdinalIgnoreCase);
                if(!match)continue;if(found>=0)return -2;found=i;
            }
            return found;
        }

        internal static void ValidatePhysicalIdentities(IList<Display> displays,IEnumerable<int> indices)
        {
            var devices=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            var selected = new List<Display>();
            foreach(int index in indices) {
                Display display=displays[index];
                if(display==null || string.IsNullOrWhiteSpace(display.StableId))
                    throw new InvalidOperationException(Loc.T("Windows did not provide a per-monitor interface identity. Reconnect the display or review the dock/adapter; no span was applied."));
                if(FindDisplay(displays,display.StableId,null)!=index)
                    throw new InvalidOperationException(Loc.T("Windows returned the same monitor identity for multiple displays. Offhand cannot safely distinguish their roles; no span was applied."));
                if(string.IsNullOrWhiteSpace(display.DeviceName)||!devices.Add(display.DeviceName))
                    throw new InvalidOperationException(Loc.T("Selected display devices are ambiguous. Review the connected monitors; no span was applied."));
                foreach (Display other in selected)
                    if ((DisplayIdentity.IsMirror(display.StableId) || DisplayIdentity.IsMirror(other.StableId))
                        && display.Bounds.IntersectsWith(other.Bounds))
                        throw new InvalidOperationException(Loc.T("The mirrored display and another selected area overlap. Choose distinct desktop areas before spanning."));
                selected.Add(display);
            }
        }

        internal static Dictionary<string,string> UpgradeIdentitySettings(IDictionary<string,string> settings,IList<Display> displays)
        {
            Plan plan=CreatePlan(settings,displays);
            var result=new Dictionary<string,string>(settings);
            var identities=new List<string>();var devices=new List<string>();var indices=new List<string>();
            foreach(int index in plan.Indices){identities.Add(displays[index].StableId);devices.Add(displays[index].DeviceName);indices.Add(index.ToString());}
            result["MonitorIdentities"]=string.Join("|",identities);result["MonitorDevices"]=string.Join("|",devices);result["Monitors"]=string.Join(",",indices);
            result["MainhandIdentity"]=displays[plan.MainhandIndex].StableId;result["MainhandDevice"]=displays[plan.MainhandIndex].DeviceName;
            if(plan.PartialSingle)result["PartialDisplayIdentity"]=displays[plan.MainhandIndex].StableId;
            if(plan.PartialSecondary)result["SecondaryAreaIdentity"]=displays[plan.WorkspaceIndex].StableId;
            if(plan.FlexibleLayout)result[WorkspaceLayoutSettings.DocumentKey]=WorkspaceLayoutSettings.Encode(WorkspaceLayoutSettings.Read(settings),displays);
            else if(plan.MultiRegion)for(int n=1;n<=plan.Workspaces.Length;n++)
                result["WorkspaceRegion"+n+"Identity"]=displays[plan.Workspaces[n-1].DisplayIndex].StableId;
            result["DisplayIdentityVersion"]="2";
            CreatePlan(result,displays);
            return result;
        }

        internal static bool HasDisconnectedSavedDisplay(string savedIdentities, string savedDevices,
            IList<Display> displays)
        {
            string requestedValues = savedIdentities ?? savedDevices;
            if (string.IsNullOrWhiteSpace(requestedValues)) return false;
            bool useStableIdentities = savedIdentities != null;
            foreach (string requested in Tokens(requestedValues, '|'))
            {
                if (FindDisplay(displays, useStableIdentities ? requested : null,
                    useStableIdentities ? null : requested) < 0) return true;
            }
            return false;
        }

        internal enum SavedDisplayState { Available, Disconnected, ReviewMirror, Inconclusive }

        internal static void RememberMirrorTargets(IDictionary<string,string> settings, IList<Display> displays)
        {
            string saved;
            settings.TryGetValue("MonitorIdentities", out saved);
            var active = new HashSet<string>(Tokens(saved, '|'), StringComparer.OrdinalIgnoreCase);
            foreach (string entry in new List<string>(settings.Keys))
                if (entry.StartsWith("MirrorMembers.", StringComparison.Ordinal) && !active.Contains(entry.Substring("MirrorMembers.".Length)))
                    settings.Remove(entry);
            foreach (string key in active)
            {
                if (!DisplayIdentity.IsMirror(key)) continue;
                int index = FindDisplay(displays, key, null);
                if (index >= 0 && displays[index].Targets != null)
                    settings["MirrorMembers." + key] = string.Join("|", displays[index].Targets);
            }
        }

        internal static SavedDisplayState InspectSavedDisplays(IDictionary<string,string> settings, IList<Display> displays)
        {
            string saved, devices;
            settings.TryGetValue("MonitorDevices", out devices);
            bool physical = HasSavedIdentitySettings(settings);
            string version;
            if (!physical && settings.TryGetValue("DisplayIdentityVersion", out version) && version == "2")
                return SavedDisplayState.Inconclusive;
            if (physical) saved = settings["MonitorIdentities"]; else saved = devices;
            if (string.IsNullOrWhiteSpace(saved)) return SavedDisplayState.Available;
            if (displays == null || displays.Count == 0) return SavedDisplayState.Inconclusive;
            string[] routes = Tokens(devices, '|'), requested = Tokens(saved, '|');
            var state = SavedDisplayState.Available;
            for (int i = 0; i < requested.Length; i++)
            {
                string key = requested[i];
                int found = FindDisplay(displays, physical ? key : null, physical ? null : key);
                bool mirror = physical && DisplayIdentity.IsMirror(key);
                string[] members = new[]{key};
                if (mirror)
                {
                    string stored;
                    if (!settings.TryGetValue("MirrorMembers." + key, out stored)) return SavedDisplayState.ReviewMirror;
                    members = (stored ?? "").Split('|');
                    if (members.Length < 2 || members.Length > 256 || Array.Exists(members, string.IsNullOrWhiteSpace)
                        || new HashSet<string>(members, StringComparer.OrdinalIgnoreCase).Count != members.Length
                        || !string.Equals(key, DisplayIdentity.MirrorIdentity(members), StringComparison.OrdinalIgnoreCase))
                        return SavedDisplayState.Inconclusive;
                }
                if (found >= 0) continue;
                if (found == -2) return SavedDisplayState.Inconclusive;
                foreach (Display display in displays)
                    if (string.IsNullOrWhiteSpace(display.StableId)) return SavedDisplayState.Inconclusive;
                if (physical)
                {
                    var previous = new HashSet<string>(members, StringComparer.OrdinalIgnoreCase);
                    foreach (Display display in displays)
                        if (previous.Contains(display.StableId) || (display.Targets != null && previous.Overlaps(display.Targets))
                            || ((mirror || DisplayIdentity.IsMirror(display.StableId)) && i < routes.Length
                                && string.Equals(routes[i], display.DeviceName, StringComparison.OrdinalIgnoreCase)))
                            return SavedDisplayState.ReviewMirror;
                }
                state = SavedDisplayState.Disconnected;
            }
            return state;
        }

        internal static string ReviewMirrorMessage { get { return Loc.T("Windows changed or could not confirm a mirrored display. In Setup, tick the affected desktop area under Span displays. If it is already ticked, untick it and tick it again. Choose the Mainhand game display, then click Span WoW Now and confirm the roles."); } }
        internal static string ReviewCustomMirrorMessage { get { return Loc.T("Open Advanced > Workspace layout, reselect the current display for each affected area, and save the layout. Click Span WoW Now to apply it."); } }

        internal sealed class DisconnectObservation
        {
            private WoWClientWindow previousClient;
            private IList<Display> previousDisplays;

            internal bool Settled(WoWClientWindow client, IList<Display> missingOn)
            {
                bool settled = client != null && client.SameWindow(previousClient) && missingOn != null
                    && SameDisplays(previousDisplays, missingOn);
                previousClient = client;
                previousDisplays = missingOn;
                return settled;
            }
        }

        internal static Display RecoveryDisplay(string mainhandIdentity, string mainhandDevice,
            IList<Display> displays)
        {
            if (displays == null || displays.Count == 0) return null;
            int match = FindDisplay(displays, mainhandIdentity, mainhandDevice);
            if (match >= 0) return displays[match];
            foreach (Display display in displays) if (display.Primary) return display;
            return displays[0];
        }

        internal static bool SameDisplays(IList<Display> left, IList<Display> right)
        {
            if (ReferenceEquals(left, right)) return true;
            if (left == null || right == null || left.Count != right.Count) return false;
            for (int i = 0; i < left.Count; i++)
            {
                if (!string.Equals(left[i].DeviceName, right[i].DeviceName, StringComparison.OrdinalIgnoreCase)
                    || !string.Equals(left[i].StableId, right[i].StableId, StringComparison.OrdinalIgnoreCase)
                    || !string.Equals(left[i].LegacyStableId, right[i].LegacyStableId, StringComparison.OrdinalIgnoreCase)
                    || !string.Equals(left[i].FriendlyName, right[i].FriendlyName, StringComparison.OrdinalIgnoreCase)
                    || left[i].Bounds != right[i].Bounds
                    || left[i].WorkArea != right[i].WorkArea
                    || left[i].Primary != right[i].Primary)
                    return false;
            }
            return true;
        }

        internal static Plan CreatePlan(string savedIdentities, string savedDevices, string legacySaved,
            string mainhandIdentity, string mainhandDevice, bool splitSingle, bool gameOnLeft,
            IList<Display> displays)
        {
            if (displays == null || displays.Count == 0)
                throw new InvalidOperationException(Loc.T("Windows reports no connected displays."));

            var selected = new List<int>();
            string selectedValues = savedIdentities ?? savedDevices;
            string[] devices = Tokens(selectedValues, '|');
            bool useStableIdentities = savedIdentities != null;
            if (selectedValues != null)
            {
                var requestedSet=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (string requested in devices)
                {
                    if(!requestedSet.Add(requested))throw new InvalidOperationException(Loc.T("The saved display selection contains duplicate identities. Review the checked displays and Mainhand."));
                    int match = FindDisplay(displays, useStableIdentities ? requested : null,
                        useStableIdentities ? null : requested);
                    if(match == -2)throw new InvalidOperationException(Loc.T("Windows returned the same monitor identity for multiple displays. Offhand cannot safely distinguish their roles; no span was applied."));
                    if (match < 0)
                        throw new InvalidOperationException(Loc.T("A saved display is disconnected (") + requested + Loc.T("). Restore the WoW window or reconnect it; Offhand will not collapse the span onto the remaining screen."));
                    if (!selected.Contains(match)) selected.Add(match);
                }
            }
            else if (legacySaved != null)
            {
                foreach (string token in Tokens(legacySaved, ','))
                {
                    int index;
                    if (!int.TryParse(token, out index) || index < 0 || index >= displays.Count)
                        throw new InvalidOperationException(Loc.T("A previously selected display is disconnected. Review the display selection before spanning."));
                    if (!selected.Contains(index)) selected.Add(index);
                }
            }
            else
            {
                for (int i = 0; i < displays.Count; i++) selected.Add(i);
            }

            if (selected.Count == 0)
                throw new InvalidOperationException(Loc.T("Select displays before spanning."));
            if (selected.Count == 1 && !splitSingle)
                throw new InvalidOperationException(Loc.T("Select exactly two displays, or enable Single-display 32:9 split for one super-ultrawide monitor."));
            if (selected.Count > 2)
                throw new InvalidOperationException(Loc.T("Standard uses exactly two displays. For three or four, open Advanced > Workspace layout > Multiple workspaces."));
            if(useStableIdentities)ValidatePhysicalIdentities(displays,selected);

            int mainhand = -1;
            if (!string.IsNullOrWhiteSpace(mainhandIdentity) || !string.IsNullOrWhiteSpace(mainhandDevice))
            {
                mainhand=FindDisplay(displays,mainhandIdentity,string.IsNullOrWhiteSpace(mainhandIdentity)?mainhandDevice:null);
                if(mainhand == -2)throw new InvalidOperationException(Loc.T("The Mainhand monitor identity is ambiguous. Review the display selection; no span was applied."));
                if (mainhand < 0 || !selected.Contains(mainhand))
                    throw new InvalidOperationException(Loc.T("The saved Mainhand display is unavailable. Select the connected game-view display before spanning."));
            }
            if (mainhand < 0)
            {
                foreach (int index in selected) if (displays[index].Primary) { mainhand = index; break; }
                if (mainhand < 0) mainhand = selected[selected.Count - 1];
            }

            Rectangle union = displays[selected[0]].Bounds;
            foreach (int index in selected) union = Rectangle.Union(union, displays[index].Bounds);
            Rectangle game = displays[mainhand].Bounds;
            int workspaceIndex = selected.Count == 2 ? selected[0] == mainhand ? selected[1] : selected[0] : mainhand;
            Rectangle workspace = displays[workspaceIndex].Bounds;
            if (selected.Count == 1)
            {
                int workspaceWidth = workspace.Width / 2;
                int gameWidth = workspace.Width - workspaceWidth;
                if (gameOnLeft)
                {
                    game = new Rectangle(workspace.Left, workspace.Top, gameWidth, workspace.Height);
                    workspace = new Rectangle(game.Right, workspace.Top, workspaceWidth, workspace.Height);
                }
                else
                {
                    workspace = new Rectangle(workspace.Left, workspace.Top, workspaceWidth, workspace.Height);
                    game = new Rectangle(workspace.Right, workspace.Top, gameWidth, workspace.Height);
                }
            }

            return new Plan { Indices = selected.ToArray(), MainhandIndex = mainhand,
                WorkspaceIndex = workspaceIndex, SplitSingle = selected.Count == 1,
                GameOnLeft = gameOnLeft, Bounds = union, MainhandBounds = game,
                WorkspaceBounds = workspace };
        }

        internal static Plan CreatePlan(IDictionary<string, string> settings, IList<Display> displays)
        {
            string identityVersion;
            if(settings.TryGetValue("DisplayIdentityVersion",out identityVersion) && identityVersion!="1" && identityVersion!="2")
                throw new InvalidOperationException(Loc.T("Unsupported display identity settings. Existing preferences were retained; review them before applying."));
            Func<string, string> read = key => settings.ContainsKey(key) ? settings[key] : null;
            if (WorkspaceLayoutSettings.Enabled(settings)) return WorkspaceLayoutSettings.CreatePlan(settings, displays);
            bool partial = string.Equals(read("PartialSpanEnabled"), "True", StringComparison.OrdinalIgnoreCase);
            bool secondary = string.Equals(read("SecondaryAreaEnabled"), "True", StringComparison.OrdinalIgnoreCase);
            if(MultiEnabled(settings)) {
                if(partial||secondary)throw new InvalidOperationException(Loc.T("Choose one custom workspace mode before spanning."));
                return CreateMultiPlan(settings,displays);
            }
            if (partial && secondary) throw new InvalidOperationException(Loc.T("Choose one custom layout mode before spanning."));
            bool stable = HasSavedIdentitySettings(settings);
            if(settings.ContainsKey("MonitorIdentities") && !stable)
                throw new InvalidOperationException(Loc.T("The saved monitor identities are incomplete or duplicated. Review the checked displays and Mainhand."));
            Plan plan = CreatePlan(stable ? read("MonitorIdentities") : null, read("MonitorDevices"), read("Monitors"),
                stable ? read("MainhandIdentity") : null, read("MainhandDevice"),
                partial || string.Equals(read("SingleDisplaySplit"), "True", StringComparison.OrdinalIgnoreCase),
                string.Equals(read("SingleGameSide"), "LEFT", StringComparison.OrdinalIgnoreCase), displays);
            string profileID = read("WorkspaceProfileID"), profileName = read("WorkspaceProfileName");
            if (plan.Indices.Length == 2 && !plan.SplitSingle && !partial
                && profileID != null && Regex.IsMatch(profileID, @"\A[a-f0-9]{32}\z") && profileName != null)
            {
                plan.WorkspaceProfileID = profileID;
                plan.WorkspaceProfileName = WorkspacePlanProfiles.Name(profileName);
            }
            if (secondary) {
                if (plan.Indices.Length != 2) throw new InvalidOperationException(Loc.T("A partial secondary workspace requires exactly two selected monitors."));
                Display workDisplay = displays[plan.WorkspaceIndex];
                if (FindDisplay(displays,read("SecondaryAreaIdentity"),null)!=plan.WorkspaceIndex)
                    throw new InvalidOperationException(Loc.T("The custom workspace monitor changed. Review Secondary area before spanning."));
                int x, y, w, h, mw, mh;
                if (!int.TryParse(read("SecondaryAreaX"), out x) || !int.TryParse(read("SecondaryAreaY"), out y)
                    || !int.TryParse(read("SecondaryAreaWidth"), out w) || !int.TryParse(read("SecondaryAreaHeight"), out h)
                    || !int.TryParse(read("SecondaryMonitorWidth"), out mw) || !int.TryParse(read("SecondaryMonitorHeight"), out mh))
                    throw new InvalidOperationException(Loc.T("The custom workspace dimensions are incomplete. Review Secondary area."));
                if (mw != workDisplay.Bounds.Width || mh != workDisplay.Bounds.Height)
                    throw new InvalidOperationException(Loc.T("The workspace monitor resolution changed. Review and save Secondary area."));
                if (mw > 32768 || mh > 32768 || x < 0 || y < 0 || w < 480 || h < 600
                    || (long)x + w > mw || (long)y + h > mh)
                    throw new InvalidOperationException(Loc.T("The workspace must fit its monitor and be at least 480 x 600 pixels."));
                Rectangle work = new Rectangle(workDisplay.Bounds.Left + x, workDisplay.Bounds.Top + y, w, h);
                Rectangle occupied = Rectangle.Union(plan.MainhandBounds, work);
                if (work.IntersectsWith(plan.MainhandBounds) || occupied.Width > 32768 || occupied.Height > 32768)
                    throw new InvalidOperationException(Loc.T("The game and workspace must not overlap and their combined surface must fit within 32768 pixels per axis."));
                plan.PartialSecondary = true; plan.WorkspaceBounds = work; plan.Bounds = occupied;
                return plan;
            }
            if (!partial) return plan;
            if (plan.Indices.Length != 1)
                throw new InvalidOperationException(Loc.T("This custom layout needs exactly one display. Open Advanced > Workspace layout to review it."));
            Display display = displays[plan.MainhandIndex];
            if (FindDisplay(displays,read("PartialDisplayIdentity"),null)!=plan.MainhandIndex)
                throw new InvalidOperationException(Loc.T("The custom region belongs to a different display. Open Advanced > Workspace layout and save it for this monitor."));
            int width, workspace, monitorWidth, monitorHeight;
            if (!int.TryParse(read("PartialWidth"), out width) || !int.TryParse(read("PartialWorkspaceWidth"), out workspace)
                || !int.TryParse(read("PartialMonitorWidth"), out monitorWidth) || !int.TryParse(read("PartialMonitorHeight"), out monitorHeight))
                throw new InvalidOperationException(Loc.T("Custom region dimensions are incomplete. Open Advanced > Workspace layout and save a valid layout."));
            if (display.Bounds.Width != monitorWidth || display.Bounds.Height != monitorHeight)
                throw new InvalidOperationException(Loc.T("The custom display resolution changed. Open Advanced > Workspace layout and save the revised layout before spanning."));
            string edge = read("PartialEdge"), side = read("PartialGameSide");
            if ((edge != "LEFT" && edge != "RIGHT") || (side != "LEFT" && side != "RIGHT"))
                throw new InvalidOperationException(Loc.T("Choose a valid occupied edge and game side in Workspace layout."));
            // Physical-pixel guardrails, not a promise that all panels are readable.
            if (display.Bounds.Width > 32768 || display.Bounds.Height > 32768 || display.Bounds.Height < 600
                || width < 1440 || width > display.Bounds.Width || workspace < 480 || workspace >= width || width - workspace < 960)
                throw new InvalidOperationException(Loc.T("Custom region needs at least 480px workspace, 960px game and 600px height, within the selected display (maximum 32768px)."));
            plan.PartialSingle = true;
            plan.GameOnLeft = side == "LEFT";
            plan.Bounds = new Rectangle(display.Bounds.Left + (edge == "RIGHT" ? display.Bounds.Width - width : 0), display.Bounds.Top, width, display.Bounds.Height);
            plan.MainhandBounds = new Rectangle(plan.Bounds.Left + (plan.GameOnLeft ? 0 : workspace), plan.Bounds.Top, width - workspace, plan.Bounds.Height);
            plan.WorkspaceBounds = new Rectangle(plan.Bounds.Left + (plan.GameOnLeft ? width - workspace : 0), plan.Bounds.Top, workspace, plan.Bounds.Height);
            return plan;
        }

        internal static Rectangle[] VisibleRectangles(Plan plan)
        {
            if(!plan.MultiRegion)return new Rectangle[] { plan.MainhandBounds, plan.WorkspaceBounds };
            var result=new List<Rectangle>{plan.MainhandBounds};
            foreach(var workspace in plan.Workspaces)result.Add(workspace.Bounds);
            return result.ToArray();
        }
    }

    internal static class CoACanvas
    {
        internal static bool Applies(bool wrathWindow, MonitorSelection.Plan plan)
        {
            return wrathWindow && plan != null && !plan.SplitSingle && plan.Indices != null && plan.Indices.Length >= 2
                && (plan.MultiRegion || (!plan.IsCustom && plan.Indices.Length == 2));
        }

        internal static Size Resolution(string wowDir, Size fallback)
        {
            // Wrath can keep the configured aspect even when its native window is resized.
            string path = Path.Combine(wowDir, "WTF", "Config.wtf");
            try
            {
                foreach (string line in File.ReadLines(path))
                {
                    Match match = Regex.Match(line, @"^\s*SET\s+gxResolution\s+""(\d+)[xX](\d+)""\s*$",
                        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);
                    int width, height;
                    if (match.Success && int.TryParse(match.Groups[1].Value, out width)
                        && int.TryParse(match.Groups[2].Value, out height) && width > 0 && height > 0)
                        return new Size(width, height);
                }
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            return fallback;
        }

        internal static Rectangle Fit(Rectangle visible, Size aspect)
        {
            if (aspect.Width <= 0 || aspect.Height <= 0)
                throw new InvalidOperationException(Loc.T("Could not read the Wrath client's starting canvas size."));
            long width = visible.Width, height = visible.Height;
            if (width * aspect.Height < height * aspect.Width)
                width = (height * aspect.Width + aspect.Height / 2) / aspect.Height;
            else
                height = (width * aspect.Height + aspect.Width / 2) / aspect.Width;
            if (width > int.MaxValue || height > int.MaxValue || visible.X + width > int.MaxValue
                || visible.Y + height > int.MaxValue)
                throw new InvalidOperationException(Loc.T("The requested Wrath canvas is too large."));
            return new Rectangle(visible.X, visible.Y, (int)width, (int)height);
        }

        internal static bool HasPaddedBounds(Rectangle visible, Rectangle window)
        {
            return visible.Location == window.Location && (window.Width == visible.Width && window.Height > visible.Height
                || window.Height == visible.Height && window.Width > visible.Width);
        }

        internal static Rectangle FitPlan(MonitorSelection.Plan plan, Size aspect)
        {
            Rectangle canvas = Fit(plan.Bounds, aspect);
            if (plan.MultiRegion && (canvas.Width > WorkspaceLayoutPlanner.MaximumAxis
                || canvas.Height > WorkspaceLayoutPlanner.MaximumAxis
                || (long)canvas.Width * canvas.Height > (long)plan.MainhandBounds.Width * plan.MainhandBounds.Height * 4))
                throw new InvalidOperationException(Loc.T("The aspect-correct Wrath canvas exceeds the custom workspace size limit. Reduce the workspace area."));
            return canvas;
        }
    }

    internal static class ForeverControllerAim
    {
        internal const string Setting = "ForeverControllerAim";
        internal const string ProfileSetting = "WorkspaceProfileControllerAim";

        internal static bool HasProfileOverride(IDictionary<string, string> settings)
        {
            string value;
            bool enabled;
            return settings.ContainsKey("WorkspaceProfileID") && settings.TryGetValue(ProfileSetting, out value)
                && bool.TryParse(value, out enabled);
        }

        internal static string Preview(MonitorSelection.Plan plan)
        {
            if (!SupportsLayout(plan)) return Loc.T("Gamepad aim alignment needs two full displays or a Secondary Area.");
            Rectangle ordinary = Rectangle.Union(plan.MainhandBounds, plan.WorkspaceBounds);
            Rectangle aligned;
            if (!TryBounds(plan, out aligned))
                return string.Format(Loc.T("Ordinary span: {0} × {1}. The aligned span exceeds the window limit. Try a smaller Secondary Area or adjust the display arrangement in Windows."),
                    ordinary.Width, ordinary.Height);
            double increase = (double)aligned.Width * aligned.Height / ((double)ordinary.Width * ordinary.Height) - 1;
            return string.Format(Loc.T("Ordinary span: {0} × {1}. Aligned span: {2} × {3} ({4:0.#%} more pixels)."),
                ordinary.Width, ordinary.Height, aligned.Width, aligned.Height, increase);
        }

        internal static bool Enabled(IDictionary<string, string> settings)
        {
            string value;
            bool enabled;
            return settings.TryGetValue(HasProfileOverride(settings) ? ProfileSetting : Setting, out value) && bool.TryParse(value, out enabled) && enabled;
        }

        internal static bool SupportsLayout(MonitorSelection.Plan plan)
        {
            return plan != null && !plan.MultiRegion && !plan.PartialSingle && !plan.SplitSingle
                && plan.Indices != null && plan.Indices.Length == 2;
        }

        internal static bool Applies(IDictionary<string, string> settings, bool local, string wowDir, MonitorSelection.Plan plan)
        {
            return local && Enabled(settings) && SupportsLayout(plan)
                && ClassicGraphicsRecovery.IsSupportedClient(wowDir, ClassicGraphicsRecovery.ClientScope.Forever);
        }

        internal static string EnableConfirmation(MonitorSelection.Plan plan)
        {
            string message = Loc.T("Align gamepad hover, targeted pings and the ping wheel with the dot on Mainhand while both displays stay spanned.");
            Rectangle padded;
            if (TryBounds(plan, out padded))
            {
                Rectangle ordinary = Rectangle.Union(plan.MainhandBounds, plan.WorkspaceBounds);
                double ratio = ((double)padded.Width * padded.Height) / ((double)ordinary.Width * ordinary.Height);
                message += string.Format(Loc.T("\r\n\r\nFor these displays, {0} × {1} becomes {2} × {3} ({4:0.#}% more window pixels)."),
                    ordinary.Width, ordinary.Height, padded.Width, padded.Height, 100 * (ratio - 1));
            }
            else message += Loc.T("\r\n\r\nA size estimate is available after selecting Mainhand and a second display or Secondary Area.");
            if (plan != null && plan.PartialSecondary)
                message += Loc.T("\r\nThe visible workspace stays inside your saved Secondary Area.");
            return message + Loc.T("\r\n\r\nPadding can increase GPU load and lower FPS. The cost depends on your display arrangement and graphics settings.")
                + Loc.T("\r\n\r\nOK remembers this choice for Span WoW Now and auto-span on Forever with two full displays or a Secondary Area. To apply now, click Span WoW Now, then type /reload in WoW.")
                + Loc.T(" To return to the ordinary span, clear Align Gamepad Aim, span again and /reload.");
        }

        // The reporter's vertical aim is 60% up from the bottom. In top-down
        // Windows coordinates the target is two fifths of the way down Mainhand.
        internal static bool TryBounds(MonitorSelection.Plan plan, out Rectangle bounds)
        {
            bounds = Rectangle.Empty;
            if (!SupportsLayout(plan)) return false;
            Rectangle game = plan.MainhandBounds;
            if (game.Width <= 0 || game.Height <= 0 || plan.WorkspaceBounds.IsEmpty) return false;
            Rectangle visible = Rectangle.Union(game, plan.WorkspaceBounds);
            long side = Math.Max((long)game.Left - visible.Left, (long)visible.Right - game.Right);
            long width = game.Width + 2 * side;
            // Each added row above the window shifts its aim up by 3/5 pixel.
            // Each added row below shifts aim down by 2/5 pixel.
            long deltaFifths = 5L * (visible.Top - (long)game.Top) + 2L * (visible.Height - (long)game.Height);
            long up = deltaFifths > 0 ? (deltaFifths + 1) / 3 : 0;
            long down = deltaFifths < 0 ? (-deltaFifths + 1) / 2 : 0;
            long height = visible.Height + up + down;
            // Budget padding against the two drawable displays. A bottom-aligned portrait
            // may need padding on both axes even though both visible areas remain unchanged.
            long visiblePixels = (long)game.Width * game.Height + (long)plan.WorkspaceBounds.Width * plan.WorkspaceBounds.Height;
            if (width > WorkspaceLayoutPlanner.MaximumAxis || height > WorkspaceLayoutPlanner.MaximumAxis
                || width * height > 4L * visiblePixels
                || game.Left - side < int.MinValue || game.Right + side > int.MaxValue
                || visible.Top - up < int.MinValue || visible.Bottom + down > int.MaxValue) return false;
            bounds = new Rectangle((int)(game.Left - side), (int)(visible.Top - up), (int)width, (int)height);
            return true;
        }

        internal static bool Matches(IntPtr window, MonitorSelection.Plan plan, Rectangle bounds)
        {
            NativeMethods.RECT client;
            Point origin = Point.Empty;
            return NativeMethods.GetClientRect(window, out client) && NativeMethods.ClientToScreen(window, ref origin)
                && origin == bounds.Location && client.Width == bounds.Width && client.Height == bounds.Height
                && SpanClipRegion.Matches(window, plan, bounds);
        }
    }

    internal static class SpanClipRegion
    {
        internal static Rectangle VisibleBounds(MonitorSelection.Plan plan)
        {
            Rectangle visible = Rectangle.Union(plan.MainhandBounds, plan.WorkspaceBounds);
            visible.Offset(-plan.Bounds.X, -plan.Bounds.Y);
            return visible;
        }

        // Caller owns the handle until SetWindowRgn succeeds.
        internal static IntPtr Create(MonitorSelection.Plan plan, Rectangle bounds)
        {
            IntPtr combined = IntPtr.Zero;
            try
            {
                foreach (Rectangle b in MonitorSelection.VisibleRectangles(plan))
                {
                    IntPtr next = NativeMethods.CreateRectRgn(b.Left - bounds.X, b.Top - bounds.Y, b.Right - bounds.X, b.Bottom - bounds.Y);
                    if (next == IntPtr.Zero) throw new IOException(Loc.T("Could not create window clipping region."));
                    if (combined == IntPtr.Zero) combined = next;
                    else {
                        try { if (NativeMethods.CombineRgn(combined, combined, next, 2) == 0) throw new IOException(Loc.T("Could not combine window clipping regions.")); }
                        finally { NativeMethods.DeleteObject(next); }
                    }
                }
                IntPtr result = combined; combined = IntPtr.Zero; return result;
            }
            finally { if (combined != IntPtr.Zero) NativeMethods.DeleteObject(combined); }
        }

        internal static bool Matches(IntPtr window, MonitorSelection.Plan plan, Rectangle bounds)
        {
            IntPtr actual = NativeMethods.CreateRectRgn(0, 0, 0, 0);
            if (actual == IntPtr.Zero) return false;
            IntPtr expected = IntPtr.Zero;
            try
            {
                if (NativeMethods.GetWindowRgn(window, actual) == 0) return false;
                expected = Create(plan, bounds);
                // RGN_XOR yields NULLREGION only when every pixel agrees.
                return NativeMethods.CombineRgn(actual, actual, expected, 3) == 1;
            }
            finally
            {
                if (expected != IntPtr.Zero) NativeMethods.DeleteObject(expected);
                NativeMethods.DeleteObject(actual);
            }
        }
    }

    // Physical-pixel selection model. Editing never changes a native game window.
    internal sealed class PartialRegionSelection
    {
        internal readonly int MonitorWidth;
        internal int Width, WorkspaceWidth;
        internal bool OccupiedRight, GameLeft;
        internal PartialRegionSelection(int monitorWidth, int width, int workspace, bool right, bool gameLeft)
        {
            if (monitorWidth < 1440 || monitorWidth > 32768) throw new ArgumentOutOfRangeException("monitorWidth");
            MonitorWidth = monitorWidth; Width = Math.Max(1440, Math.Min(monitorWidth, width));
            WorkspaceWidth = Math.Max(480, Math.Min(Width - 960, workspace));
            OccupiedRight = right; GameLeft = gameLeft;
        }
        internal int Left { get { return OccupiedRight ? MonitorWidth - Width : 0; } }
        internal int OuterDivider { get { return OccupiedRight ? Left : Width; } }
        internal int WorkspaceDivider { get { return Left + (GameLeft ? Width - WorkspaceWidth : WorkspaceWidth); } }
        internal void ResizeOccupied(int x)
        {
            Width = Math.Max(WorkspaceWidth + 960, Math.Min(MonitorWidth, OccupiedRight ? MonitorWidth - x : x));
        }
        internal void ResizeWorkspace(int x)
        {
            WorkspaceWidth = Math.Max(480, Math.Min(Width - 960, GameLeft ? Left + Width - x : x - Left));
        }
        internal void Move(int delta, bool startedRight)
        {
            // This first editor supports the two validated monitor-edge anchors.
            long centerTwice = (startedRight ? 2L * MonitorWidth - Width : Width) + 2L * delta;
            OccupiedRight = centerTwice == MonitorWidth ? startedRight : centerTwice > MonitorWidth;
        }
    }

    // Shared presentation for the dashboard's workspace editors. Geometry and
    // preference publication remain owned by the existing planners and callers.
    internal static class CompanionUi
    {
        [DllImport("uxtheme.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        private static extern int SetWindowTheme(IntPtr window, string application, string classes);

        [DllImport("user32.dll", ExactSpelling = true)]
        private static extern int GetSystemMetricsForDpi(int index, uint dpi);

        internal static int ScrollbarGutter(float scale)
        {
            try
            {
                int width = GetSystemMetricsForDpi(2, (uint)Math.Max(96, Math.Round(96 * scale)));
                if (width > 0) return width;
            }
            catch (DllNotFoundException) { }
            catch (EntryPointNotFoundException) { }
            return Math.Max(SystemInformation.VerticalScrollBarWidth, (int)Math.Ceiling(17 * scale));
        }

        internal static void PrimeScrollbars(Control parent)
        {
            // Hidden log/editor controls otherwise create their native handles
            // during Show, exposing the default non-client paint before theming.
            if (parent is ScrollableControl || parent is TextBoxBase || parent is ListBox)
            {
                IntPtr handle = parent.Handle;
            }
            foreach (Control child in parent.Controls) PrimeScrollbars(child);
        }

        // Theme only managed controls owned by this process. Native scrolling,
        // focus, text selection and accessibility remain with Windows.
        internal static void StyleScrollbars(Control parent)
        {
            var form = parent as Form;
            if (form != null) form.Load += (s, e) => { PrimeScrollbars(form); };
            if (parent is ScrollableControl || parent is TextBoxBase || parent is ListBox)
            {
                EventHandler apply = (s, e) =>
                {
                    if (!parent.IsHandleCreated || parent.IsDisposed) return;
                    try { SetWindowTheme(parent.Handle, SystemInformation.HighContrast ? null : "DarkMode_Explorer", null); }
                    catch (DllNotFoundException) { }
                    catch (EntryPointNotFoundException) { }
                };
                parent.HandleCreated += apply;
                parent.SystemColorsChanged += apply;
                apply(parent, EventArgs.Empty);
            }
            foreach (Control child in parent.Controls) StyleScrollbars(child);
        }
        internal static readonly Color Background=Color.FromArgb(12,12,14), Surface=Color.FromArgb(20,20,24),
            Field=Color.FromArgb(28,28,34), Text=Color.FromArgb(235,230,215), Muted=Color.FromArgb(176,170,158),
            Gold=Color.FromArgb(240,184,54), Border=Color.FromArgb(101,87,58), Warning=Color.FromArgb(255,205,104);
        private static readonly Lazy<Icon> appIcon = new Lazy<Icon>(() =>
        {
            try { return Icon.ExtractAssociatedIcon(Application.ExecutablePath); }
            catch (ArgumentException) { return null; }
            catch (System.ComponentModel.Win32Exception) { return null; }
        });
        internal static Icon AppIcon { get { return appIcon.Value; } }
        internal static string DisplayName(MonitorSelection.Display display, int index)
        {
            string friendly = string.IsNullOrWhiteSpace(display.FriendlyName) ? "" : " — " + display.FriendlyName.Trim();
            return string.Format(Loc.T("Display {0}: {1} x {2}{3}{4}"), index + 1, display.Bounds.Width, display.Bounds.Height,
                friendly, display.Primary ? Loc.T(" (primary)") : "");
        }
        internal static void StyleButton(Button button,bool primary)
        {
            button.FlatStyle=FlatStyle.Flat;button.UseVisualStyleBackColor=false;
            button.BackColor=primary?Color.FromArgb(44,35,20):Field;button.ForeColor=primary?Gold:Text;
            button.FlatAppearance.BorderColor=primary?Gold:Border;button.FlatAppearance.BorderSize=1;
            button.FlatAppearance.MouseOverBackColor=Color.FromArgb(53,48,37);
            button.FlatAppearance.MouseDownBackColor=Color.FromArgb(69,57,32);
            button.MinimumSize=new Size(button.MinimumSize.Width,32);button.Padding=new Padding(8,3,8,3);
            button.Cursor=Cursors.Hand;StyleDisabledButton(button);
        }
        internal static void StyleDisabledButton(Button button)
        {
            button.Paint+=(s,e)=>{if(button.Enabled)return;e.Graphics.Clear(button.BackColor);
                using(var border=new Pen(Border))e.Graphics.DrawRectangle(border,0,0,button.Width-1,button.Height-1);
                TextRenderer.DrawText(e.Graphics,button.Text,button.Font,Rectangle.Inflate(button.ClientRectangle,-6,-2),Muted,
                    TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.WordBreak|TextFormatFlags.NoPrefix);};
        }
        internal static void Wrap(Label label)
        {
            int maximum=label.MaximumSize.Width,initialFontHeight=label.Font.Height;
            Action fit=()=>{if(label.Parent==null)return;int width=Math.Max(1,label.Parent.ClientSize.Width-label.Margin.Horizontal);
                if(maximum>0)width=Math.Min(width,(int)Math.Round(maximum*label.Font.Height/(double)initialFontHeight));
                if(label.MaximumSize.Width!=width)label.MaximumSize=new Size(width,0);};
            if(label.Parent!=null)label.Parent.SizeChanged+=(s,e)=>fit();fit();
        }
        internal static void StyleCombo(ComboBox combo, Func<object, bool, string> formatItem = null)
        {
            combo.BackColor=Field;combo.ForeColor=Text;combo.FlatStyle=FlatStyle.Flat;combo.DrawMode=DrawMode.OwnerDrawFixed;
            Action height=()=>combo.ItemHeight=Math.Max(20,combo.Font.Height+6);height();combo.FontChanged+=(s,e)=>height();
            combo.DrawItem+=(s,e)=>{
                bool selected=(e.State&DrawItemState.Selected)!=0;
                bool inEdit=(e.State&DrawItemState.ComboBoxEdit)!=0;
                using(var fill=new SolidBrush(selected?Color.FromArgb(59,49,30):Field))e.Graphics.FillRectangle(fill,e.Bounds);
                string text=Loc.T("Choose an option");
                if(e.Index>=0&&e.Index<combo.Items.Count)
                {
                    object item=combo.Items[e.Index];
                    text=formatItem!=null?formatItem(item,inEdit):combo.GetItemText(item);
                }
                TextRenderer.DrawText(e.Graphics,text,combo.Font,Rectangle.Inflate(e.Bounds,-5,0),combo.Enabled?Text:Muted,
                    TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix);
                if((e.State&DrawItemState.Focus)!=0)e.DrawFocusRectangle();
            };
        }
        private static void StyleChildren(Control parent,IButtonControl primary)
        {
            foreach(Control child in parent.Controls) {
                child.ForeColor=Text;
                var button=child as Button;
                if(button!=null)StyleButton(button,ReferenceEquals(button,primary));
                else if(child is TextBox || child is NumericUpDown || child is ComboBox || child is ListBox)child.BackColor=Field;
                else child.BackColor=Background;
                var combo=child as ComboBox;if(combo!=null)StyleCombo(combo);
                var text=child as TextBox;if(text!=null)text.BorderStyle=BorderStyle.FixedSingle;
                var number=child as NumericUpDown;if(number!=null){number.BorderStyle=BorderStyle.FixedSingle;number.ThousandsSeparator=true;}
                var label=child as Label;if(label!=null){label.UseMnemonic=false;label.TabStop=false;if(label.AutoSize)Wrap(label);}
                if(!(child is Label)&&string.IsNullOrEmpty(child.AccessibleName)&&!string.IsNullOrEmpty(child.Text))child.AccessibleName=child.Text.Replace("&","");
                if(!(child is NumericUpDown)&&!(child is TextBox)&&!(child is ComboBox))StyleChildren(child,primary);
            }
        }
        internal static void Apply(Form form)
        {
            form.BackColor=Background;form.ForeColor=Text;StyleChildren(form,form.AcceptButton);
            StyleScrollbars(form);
            if (AppIcon != null) form.Icon = AppIcon;
            form.Load += (s, e) => Fit(form, Screen.FromControl(form.Owner ?? form).WorkingArea);
        }
        internal static void Fit(Form form,Rectangle work)
        {
            form.MinimumSize=new Size(Math.Min(form.MinimumSize.Width,work.Width),Math.Min(form.MinimumSize.Height,work.Height));
            form.Size=new Size(Math.Min(form.Width,work.Width),Math.Min(form.Height,work.Height));
            form.Location=new Point(Math.Max(work.Left,Math.Min(form.Left,work.Right-form.Width)),Math.Max(work.Top,Math.Min(form.Top,work.Bottom-form.Height)));
        }
    }

    internal sealed class DashboardViewport : Panel
    {
        internal DashboardViewport() { DoubleBuffered = true; }
    }

    internal sealed class DashboardStack : TableLayoutPanel
    {
        internal DashboardStack() { DoubleBuffered = true; }
    }

    internal sealed class WorkspaceEditorLayout
    {
        internal static string ApplySteps { get { return Loc.T("Save plan updates your settings. Click Span WoW Now to apply, then reload the WoW UI."); } }
        internal static string SelectArea { get { return Loc.T("Select area on monitor..."); } }
        internal static string InvalidPlan { get { return Loc.T("Check your layout. "); } }
        internal static string Standard { get { return Loc.T("Standard display layout"); } }
        internal static string Single { get { return Loc.T("One monitor"); } }
        internal static string Secondary { get { return Loc.T("Two monitors"); } }
        internal static string Multiple { get { return Loc.T("Multiple workspaces"); } }
        internal static string Flexible { get { return Loc.T("Flexible layout (prototype)"); } }
        internal static string FlexibleAddon { get { return Loc.T("Use the Offhand addon paired with this Companion build."); } }

        internal readonly TableLayoutPanel Table;
        private readonly Form form;
        private readonly Panel scroll;

        internal WorkspaceEditorLayout(Form form, string title, Size size, Size minimum, params float[] widths)
        {
            this.form = form;
            form.SuspendLayout();
            form.Text = title;
            form.AutoScaleDimensions = new SizeF(96F, 96F);
            form.AutoScaleMode = AutoScaleMode.Dpi;
            form.Font = new Font("Segoe UI", 10);
            form.ClientSize = size;
            form.MinimumSize = minimum;
            form.StartPosition = FormStartPosition.CenterParent;
            form.MinimizeBox = false;
            form.MaximizeBox = false;
            form.ShowInTaskbar = false;
            scroll = new Panel { Dock = DockStyle.Fill, AutoScroll = true, Padding = new Padding(20, 16, 20, 12) };
            Table = new TableLayoutPanel { Dock = DockStyle.Top, AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink,
                ColumnCount = widths.Length, Margin = Padding.Empty, Padding = Padding.Empty };
            scroll.SuspendLayout();
            Table.SuspendLayout();
            foreach (float width in widths) Table.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, width));
            scroll.Controls.Add(Table);
        }

        internal static string CurrentMode(IDictionary<string, string> settings)
        {
            if (WorkspaceLayoutSettings.Enabled(settings)) return Flexible;
            if (MonitorSelection.MultiEnabled(settings)) return Multiple;
            string value;
            if (settings.TryGetValue("SecondaryAreaEnabled", out value) && string.Equals(value, "True", StringComparison.OrdinalIgnoreCase)) return Secondary;
            if (settings.TryGetValue("PartialSpanEnabled", out value) && string.Equals(value, "True", StringComparison.OrdinalIgnoreCase)) return Single;
            return Standard;
        }

        internal void AddWide(Control control)
        {
            int row = Table.RowCount++;
            Table.RowStyles.Add(new RowStyle(SizeType.AutoSize));
            Table.Controls.Add(control, 0, row);
            Table.SetColumnSpan(control, Table.ColumnCount);
        }

        internal void Field(string label, Control control)
        {
            int row = Table.RowCount++;
            Table.RowStyles.Add(new RowStyle(SizeType.AutoSize));
            Table.Controls.Add(new Label { Text = label, AutoSize = true, Dock = DockStyle.Fill,
                TextAlign = ContentAlignment.MiddleLeft, Margin = new Padding(0, 4, 12, 4) }, 0, row);
            control.AccessibleName = control is CheckBox || control is Button ? control.Text : label;
            control.Margin = new Padding(0, 4, 0, 4);
            Table.Controls.Add(control, 1, row);
        }

        internal Label Heading(string text)
        {
            var heading = new Label { Text = text, Font = new Font(form.Font, FontStyle.Bold), AutoSize = true,
                Dock = DockStyle.Fill, Margin = new Padding(0, Table.RowCount == 0 ? 0 : 14, 0, 5) };
            AddWide(heading);
            return heading;
        }

        internal Label Guide(string text, int bottom = 8)
        {
            var guide = new Label { Text = text, AutoSize = true, Dock = DockStyle.Fill, Margin = new Padding(0, 0, 0, bottom) };
            AddWide(guide);
            return guide;
        }

        internal void ExplainReplacement(IDictionary<string, string> settings, string mode)
        {
            string current = CurrentMode(settings);
            if (current != Standard && current != mode)
                Guide(Loc.T("Saving here replaces the active custom plan (") + current + Loc.T("). Choose Cancel to keep it."));
        }

        internal void Finish(Button save, Label status = null, Button defaultChoice = null, bool fitHeight = false, Control pinnedPreview = null)
        {
            var cancel = new Button { Text = Loc.T("Cancel"), DialogResult = DialogResult.Cancel, AutoSize = true, Margin = Padding.Empty };
            var actions = new FlowLayoutPanel { Dock = DockStyle.Bottom, AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink,
                Padding = new Padding(20, 8, 20, 12), FlowDirection = FlowDirection.RightToLeft, WrapContents = false };
            actions.Controls.Add(cancel);
            if (save != null)
            {
                save.Margin = new Padding(0, 0, 8, 0);
                actions.Controls.Add(save);
                status.AutoSize = true;
                status.Dock = DockStyle.Bottom;
                status.Padding = new Padding(20, 9, 20, 5);
                status.AccessibleName = Loc.T("Plan status");
            }
            form.Controls.Add(scroll);
            if (pinnedPreview != null) form.Controls.Add(pinnedPreview);
            if (status != null) form.Controls.Add(status);
            form.Controls.Add(actions);
            form.CancelButton = cancel;
            form.AcceptButton = save ?? defaultChoice;
            CompanionUi.Apply(form);
            foreach (Control control in Table.Controls)
                if (control is Label && control.Font.Bold) control.ForeColor = CompanionUi.Gold;
            actions.BackColor = CompanionUi.Surface;
            form.Load += (s, e) => FitContent(fitHeight);
            form.ResumeLayout(true);
            scroll.ResumeLayout(true);
            Table.ResumeLayout(true);
        }

        internal void FitContent(bool allowShrink)
        {
            Rectangle work = Screen.FromControl(form.Owner ?? form).WorkingArea;
            form.PerformLayout();
            int needed = Table.Height + scroll.Padding.Vertical + 2;
            int height = Math.Min(work.Height, Math.Max(form.MinimumSize.Height, form.Height + needed - scroll.ClientSize.Height));
            if (height == form.Height || (!allowShrink && height < form.Height)) return;
            var bounds = new Rectangle(form.Left, form.Top + (form.Height - height) / 2, form.Width, height);
            form.Bounds = RestoreGeometry.Fit(bounds, work);
            scroll.AutoScrollPosition = Point.Empty;
        }

        internal static void UpdateStatus(Button save, Label status, WorkspacePlanPreview diagram,
            MonitorSelection.Plan plan, string text, bool canSave, bool showEmptyPreview = false)
        {
            save.Enabled = canSave;
            status.Text = canSave ? text + "\r\n" + ApplySteps : text;
            status.ForeColor = canSave ? CompanionUi.Text : CompanionUi.Warning;
            diagram.Plan = plan;
            diagram.Visible = plan != null || showEmptyPreview;
            diagram.Invalidate();
        }
    }

    internal sealed class WorkspacePlanPreview : Control
    {
        internal MonitorSelection.Plan Plan;
        internal IList<MonitorSelection.Display> Displays;
        internal WorkspacePlanPreview(){Height=164;Dock=DockStyle.Fill;DoubleBuffered=true;TabStop=false;AccessibleName=Loc.T("Display layout preview");}
        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);e.Graphics.Clear(CompanionUi.Surface);
            if (Plan == null || Displays == null)
            {
                TextRenderer.DrawText(e.Graphics, Loc.T("Choose a valid game monitor and Workspace 1 to preview your layout."), Font, Rectangle.Inflate(ClientRectangle, -12, -8),
                    CompanionUi.Muted, TextFormatFlags.WordBreak | TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
                return;
            }
            Rectangle all=Rectangle.Empty;
            foreach(int index in Plan.Indices)all=all.IsEmpty?Displays[index].Bounds:Rectangle.Union(all,Displays[index].Bounds);
            if(all.Width<=0||all.Height<=0)return;
            int inset=Math.Max(8,Font.Height*3/4),legendHeight=Font.Height+inset;
            float scale=Math.Min(Math.Max(1,Width-2*inset)/(float)all.Width,Math.Max(1,Height-legendHeight-2*inset)/(float)all.Height);
            float x=(Width-all.Width*scale)/2,y=inset;
            Func<Rectangle,RectangleF> map=r=>new RectangleF(x+(r.X-all.X)*scale,y+(r.Y-all.Y)*scale,r.Width*scale,r.Height*scale);
            using(var edge=new Pen(CompanionUi.Border))foreach(int index in Plan.Indices){var r=map(Displays[index].Bounds);e.Graphics.DrawRectangle(edge,r.X,r.Y,r.Width,r.Height);}
            using(var game=new SolidBrush(Color.FromArgb(55,105,74)))e.Graphics.FillRectangle(game,map(Plan.MainhandBounds));
            using(var work=new SolidBrush(Color.FromArgb(175,130,44)))foreach(var r in MonitorSelection.VisibleRectangles(Plan))if(r!=Plan.MainhandBounds)e.Graphics.FillRectangle(work,map(r));
            using(var brush=new SolidBrush(CompanionUi.Text))using(var font=new Font(Font,FontStyle.Regular)) {
                var center=new StringFormat{Alignment=StringAlignment.Center,LineAlignment=StringAlignment.Center};
                e.Graphics.DrawString(Loc.T("Game"),font,brush,map(Plan.MainhandBounds),center);
                if(Plan.MultiRegion)using(var edge=new Pen(CompanionUi.Text)) {
                    for(int i=0;i<Plan.Workspaces.Length;i++) {
                        var area=map(Plan.Workspaces[i].Bounds);
                        e.Graphics.DrawRectangle(edge,area.X+.5f,area.Y+.5f,Math.Max(0,area.Width-1),Math.Max(0,area.Height-1));
                        if(area.Width>=font.Height&&area.Height>=font.Height)
                            e.Graphics.DrawString(((char)('A'+i)).ToString(),font,brush,area,center);
                    }
                }
                center.Dispose();
                e.Graphics.DrawString(Loc.T("Game (green)   Workspace (gold)   Free desktop (unfilled)"),font,brush,new RectangleF(inset,Height-legendHeight,Width-2*inset,legendHeight));
            }
        }
    }

    internal sealed class PartialRegionOverlay : Form
    {
        internal readonly PartialRegionSelection Selection;
        private int drag, startX;
        private bool startRight;
        internal PartialRegionOverlay(Rectangle monitor, PartialRegionSelection selection)
        {
            if (monitor.Height < 600 || monitor.Height > 32768 || monitor.Width != selection.MonitorWidth)
                throw new ArgumentException(Loc.T("The selected monitor cannot use this custom layout."));
            Selection = selection; Text = Loc.T("Select custom workspace area");
            Icon = CompanionUi.AppIcon;
            FormBorderStyle = FormBorderStyle.None; StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None; Bounds = monitor; TopMost = true;
            // Keep the borderless modal reachable through Alt+Tab and accessible
            // as its own desktop window, including when its owner is elsewhere.
            ShowInTaskbar = true; KeyPreview = true; DoubleBuffered = true;
            BackColor = Color.FromArgb(20, 23, 28); Opacity = 0.93;
            var buttons = new FlowLayoutPanel { Dock = DockStyle.Bottom, AutoSize = true,
                FlowDirection = FlowDirection.RightToLeft, Padding = new Padding(16), BackColor = BackColor };
            var cancel = new Button { Text = Loc.T("Cancel"), DialogResult = DialogResult.Cancel, AutoSize = true };
            var use = new Button { Text = Loc.T("Use selection"), DialogResult = DialogResult.OK, AutoSize = true };
            var flip = new Button { Text = Loc.T("Swap game and workspace"), AutoSize = true };
            foreach (Button button in new Button[] { cancel, use, flip }) {
                button.Font = new Font("Segoe UI", 11); button.Padding = new Padding(12, 6, 12, 6);
                CompanionUi.StyleButton(button,button==use); buttons.Controls.Add(button);
            }
            flip.Click += (s,e) => { Selection.GameLeft = !Selection.GameLeft; Invalidate(); };
            CancelButton = cancel; AcceptButton = use; Controls.Add(buttons);
        }
        protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
        {
            if (keyData == Keys.Enter || keyData == Keys.Escape) {
                DialogResult = keyData == Keys.Enter ? DialogResult.OK : DialogResult.Cancel;
                Close(); return true;
            }
            if (keyData == Keys.Left || keyData == Keys.Right) {
                Selection.OccupiedRight = keyData == Keys.Right; Invalidate(); return true;
            }
            return base.ProcessCmdKey(ref msg, keyData);
        }
        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            var s = Selection; int gameWidth = s.Width - s.WorkspaceWidth;
            Rectangle workspace = new Rectangle(s.Left + (s.GameLeft ? gameWidth : 0), 0, s.WorkspaceWidth, ClientSize.Height);
            Rectangle game = new Rectangle(s.Left + (s.GameLeft ? 0 : s.WorkspaceWidth), 0, gameWidth, ClientSize.Height);
            using (var brush = new SolidBrush(Color.FromArgb(46, 83, 98))) e.Graphics.FillRectangle(brush, workspace);
            using (var brush = new SolidBrush(Color.FromArgb(48, 67, 46))) e.Graphics.FillRectangle(brush, game);
            using (var font = new Font("Segoe UI", 15))
            using (var white = new SolidBrush(Color.White))
            using (var center = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
                e.Graphics.DrawString(Loc.T("Drag a divider to resize. Drag the combined area to snap it left or right.\nUse Left or Right to choose an edge. Press Enter to use the selection or Esc to cancel."),
                    font, white, new RectangleF(20, 20, ClientSize.Width - 40, 130));
                e.Graphics.DrawString(Loc.T("Workspace\n") + s.WorkspaceWidth + " x " + ClientSize.Height, font, white,
                    new RectangleF(workspace.X, ClientSize.Height / 2 - 100, workspace.Width, 120), center);
                e.Graphics.DrawString(Loc.T("Game\n") + gameWidth + " x " + ClientSize.Height, font, white,
                    new RectangleF(game.X, ClientSize.Height / 2 - 100, game.Width, 120), center);
                int free = s.MonitorWidth - s.Width;
                if (free > 0) e.Graphics.DrawString(Loc.T("Free desktop\n") + free + " px", font, white,
                    new RectangleF(s.OccupiedRight ? 0 : s.Width, ClientSize.Height / 2 - 100, free, 120), center);
            }
            using (var pen = new Pen(Color.White, 3)) {
                e.Graphics.DrawLine(pen, s.OuterDivider, 160, s.OuterDivider, ClientSize.Height - 110);
                e.Graphics.DrawLine(pen, s.WorkspaceDivider, 160, s.WorkspaceDivider, ClientSize.Height - 110);
            }
            using (var brush = new SolidBrush(Color.White)) {
                e.Graphics.FillRectangle(brush, s.OuterDivider - 4, ClientSize.Height / 2 + 50, 8, 70);
                e.Graphics.FillRectangle(brush, s.WorkspaceDivider - 4, ClientSize.Height / 2 + 50, 8, 70);
            }
        }
        private int Hit(int x)
        {
            if (Math.Abs(x - Selection.OuterDivider) <= 14) return 1;
            if (Math.Abs(x - Selection.WorkspaceDivider) <= 14) return 2;
            return x >= Selection.Left && x <= Selection.Left + Selection.Width ? 3 : 0;
        }
        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if (e.Button != MouseButtons.Left || e.Y < 160 || e.Y > ClientSize.Height - 110) return;
            drag = Hit(e.X); startX = e.X; startRight = Selection.OccupiedRight;
            if (drag != 0) Capture = true;
        }
        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            if (drag == 1) Selection.ResizeOccupied(e.X);
            else if (drag == 2) Selection.ResizeWorkspace(e.X);
            else if (drag == 3) Selection.Move(e.X - startX, startRight);
            Cursor = (drag == 0 ? Hit(e.X) : drag) == 3 ? Cursors.SizeAll : Cursors.SizeWE;
            if (drag != 0) Invalidate();
        }
        protected override void OnMouseUp(MouseEventArgs e)
        { base.OnMouseUp(e); if (e.Button == MouseButtons.Left) { drag = 0; Capture = false; } }
        protected override void OnMouseCaptureChanged(EventArgs e)
        { base.OnMouseCaptureChanged(e); if (!Capture) drag = 0; }
    }

    internal sealed class WorkspaceAreaSelection
    {
        internal readonly Size Monitor;
        internal Rectangle Area;
        internal WorkspaceAreaSelection(Size monitor, Rectangle area)
        {
            if (monitor.Width < 480 || monitor.Height < 600 || monitor.Width > 32768 || monitor.Height > 32768)
                throw new ArgumentException(Loc.T("Workspace monitor must be at least 480 x 600 pixels (maximum 32768 per axis)."));
            Monitor = monitor;
            int w = Math.Max(480, Math.Min(monitor.Width, area.Width)), h = Math.Max(600, Math.Min(monitor.Height, area.Height));
            Area = new Rectangle(Math.Max(0, Math.Min(monitor.Width-w, area.X)), Math.Max(0, Math.Min(monitor.Height-h, area.Y)), w, h);
        }
        // Edge bits: left=1, right=2, top=4, bottom=8; zero moves the rectangle.
        internal void Drag(Rectangle original, Point delta, int edges)
        {
            if (edges == 0) {
                Area = new Rectangle(Math.Max(0, Math.Min(Monitor.Width-original.Width, original.X+delta.X)),
                    Math.Max(0, Math.Min(Monitor.Height-original.Height, original.Y+delta.Y)), original.Width, original.Height); return;
            }
            int l=original.Left, r=original.Right, t=original.Top, b=original.Bottom;
            if ((edges & 1) != 0) l=Math.Max(0, Math.Min(r-480, l+delta.X));
            if ((edges & 2) != 0) r=Math.Max(l+480, Math.Min(Monitor.Width, r+delta.X));
            if ((edges & 4) != 0) t=Math.Max(0, Math.Min(b-600, t+delta.Y));
            if ((edges & 8) != 0) b=Math.Max(t+600, Math.Min(Monitor.Height, b+delta.Y));
            Area = Rectangle.FromLTRB(l,t,r,b);
        }
    }

    internal sealed class WorkspaceAreaOverlay : Form
    {
        internal readonly WorkspaceAreaSelection Selection;
        private bool dragging;
        private int edges;
        private Point start;
        private Rectangle original;
        internal WorkspaceAreaOverlay(Rectangle monitor, WorkspaceAreaSelection selection)
        {
            Selection=selection; Text=Loc.T("Select secondary workspace area");
            Icon = CompanionUi.AppIcon;
            FormBorderStyle=FormBorderStyle.None; StartPosition=FormStartPosition.Manual;
            AutoScaleMode=AutoScaleMode.None; Bounds=monitor; TopMost=true; ShowInTaskbar=true;
            DoubleBuffered=true; BackColor=Color.FromArgb(20,23,28); Opacity=0.93;
            var buttons=new FlowLayoutPanel { Dock=DockStyle.Bottom, Height=78, Padding=new Padding(12), FlowDirection=FlowDirection.RightToLeft, BackColor=CompanionUi.Background };
            var cancel=new Button {Text=Loc.T("Cancel"),AutoSize=true,DialogResult=DialogResult.Cancel};
            var use=new Button {Text=Loc.T("Use selection"),AutoSize=true,DialogResult=DialogResult.OK};
            foreach (Button button in new Button[] {cancel,use}) {
                button.Font=new Font("Segoe UI",11); CompanionUi.StyleButton(button,button==use); buttons.Controls.Add(button);
            }
            Controls.Add(buttons); CancelButton=cancel; AcceptButton=use;
        }
        protected override bool ProcessCmdKey(ref Message msg, Keys key)
        {
            if (key==Keys.Enter || key==Keys.Escape) { DialogResult=key==Keys.Enter?DialogResult.OK:DialogResult.Cancel; Close(); return true; }
            Point delta=Point.Empty;int step=(key&Keys.Control)==Keys.Control?1:10;Keys arrow=key&Keys.KeyCode;
            if (arrow==Keys.Left) delta.X=-step; else if(arrow==Keys.Right) delta.X=step;
            else if(arrow==Keys.Up) delta.Y=-step; else if(arrow==Keys.Down) delta.Y=step;
            else return base.ProcessCmdKey(ref msg,key);
            int resize=(key&Keys.Shift)==Keys.Shift?(delta.X!=0?2:8):0;
            Selection.Drag(Selection.Area,delta,resize); Invalidate(); return true;
        }
        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e); Rectangle a=Selection.Area;
            using(var brush=new SolidBrush(Color.FromArgb(46,83,98))) e.Graphics.FillRectangle(brush,a);
            using(var pen=new Pen(Color.White,3)) e.Graphics.DrawRectangle(pen,a.X,a.Y,a.Width-1,a.Height-1);
            using(var white=new SolidBrush(Color.White))
            using(var font=new Font("Segoe UI",14))
            using(var center=new StringFormat {Alignment=StringAlignment.Center,LineAlignment=StringAlignment.Center}) {
                e.Graphics.DrawString(Loc.T("Drag to move the area or drag its edges to resize.\nUse arrows to move 10 px. Hold Ctrl for 1 px or Shift to resize.\nPress Enter to use the selection or Esc to cancel."),font,white,new RectangleF(16,16,Math.Max(120,ClientSize.Width-32),124));
                e.Graphics.DrawString(Loc.T("Workspace\n")+a.Width+" x "+a.Height+Loc.T("\nOffset ")+a.X+", "+a.Y,font,white,a,center);
                foreach(Point p in new Point[] {a.Location,new Point(a.Right-8,a.Top),new Point(a.Left,a.Bottom-8),new Point(a.Right-8,a.Bottom-8)})
                    e.Graphics.FillRectangle(white,p.X,p.Y,8,8);
            }
        }
        private int Hit(Point p)
        {
            Rectangle a=Selection.Area; var hit=a; hit.Inflate(12,12); if(!hit.Contains(p)) return -1;
            int result=0;
            if(Math.Abs(p.X-a.Left)<=12) result|=1; else if(Math.Abs(p.X-a.Right)<=12) result|=2;
            if(Math.Abs(p.Y-a.Top)<=12) result|=4; else if(Math.Abs(p.Y-a.Bottom)<=12) result|=8;
            return result;
        }
        protected override void OnMouseDown(MouseEventArgs e)
        { base.OnMouseDown(e); if(e.Button!=MouseButtons.Left || Hit(e.Location)<0) return; edges=Hit(e.Location); start=e.Location; original=Selection.Area; dragging=true; Capture=true; }
        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            if(dragging) { Selection.Drag(original,new Point(e.X-start.X,e.Y-start.Y),edges); Invalidate(); }
            int hit=dragging?edges:Hit(e.Location);
            Cursor=hit<0?Cursors.Default:hit==0?Cursors.SizeAll:(hit==1||hit==2)?Cursors.SizeWE:(hit==4||hit==8)?Cursors.SizeNS:(hit==5||hit==10)?Cursors.SizeNWSE:Cursors.SizeNESW;
        }
        protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); if(e.Button==MouseButtons.Left) {dragging=false;Capture=false;} }
        protected override void OnMouseCaptureChanged(EventArgs e) {base.OnMouseCaptureChanged(e);if(!Capture)dragging=false;}
    }

    internal sealed class CustomRegionModeDialog : Form
    {
        internal bool Secondary;
        internal bool Multiple;
        internal bool Flexible;
        internal bool UseStandard;
        internal readonly Button StandardButton, SingleButton, SecondaryButton, MultipleButton, FlexibleButton;
        internal readonly CheckBox EnableCustom = new CheckBox { Text = Loc.T("I want custom workspace areas (optional)"), AutoSize = true };

        internal CustomRegionModeDialog(IDictionary<string,string> settings)
        {
            string current = WorkspaceEditorLayout.CurrentMode(settings);
            bool standardActive = current == WorkspaceEditorLayout.Standard;
            var layout = new WorkspaceEditorLayout(this, Loc.T("Standard layout or optional custom areas"),
                new Size(660, 740), new Size(470, 360), 100);
            layout.Heading(Loc.T("Active layout: ") + current);
            layout.Guide(standardActive
                ? Loc.T("Standard layout is already selected. For normal two-monitor setup, use the full game monitor and full Offhand monitor. You do not need a custom workspace.")
                : Loc.T("A saved custom workspace is active. It will be restored on launch until you choose standard layout. Your named plans remain saved."));
            StandardButton = AddOption(layout, standardActive ? Loc.T("Keep standard layout (recommended)") : Loc.T("Use standard display layout"),
                Loc.T("For two full monitors, choose Span displays and Mainhand on the dashboard. The equal single-display split is also a standard layout. No custom area editor is needed."));
            StandardButton.Click += (s, e) => { UseStandard = true; DialogResult = DialogResult.OK; Close(); };
            layout.Heading(Loc.T("Optional: custom workspace areas"));
            layout.Guide(Loc.T("Use a custom area only when you want an unequal split, only part of another monitor, or extra workspace regions. Two physical monitors alone do not require the two-monitor custom editor."));
            EnableCustom.Checked = !standardActive;
            EnableCustom.AccessibleDescription = Loc.T("Enable only to intentionally edit custom areas. This does not change your saved layout.");
            layout.AddWide(EnableCustom);
            SingleButton = AddOption(layout, Loc.T("Custom split on one monitor"), Loc.T("Choose unequal game/workspace widths or leave part of one screen for other desktop apps."));
            SecondaryButton = AddOption(layout, Loc.T("Custom area on a second monitor"), Loc.T("Use only a chosen rectangle on the second screen. For the whole second monitor, keep standard layout instead."));
            MultipleButton = AddOption(layout, Loc.T("Custom areas on separate monitors"), Loc.T("Use one full game monitor and up to three selected workspace regions on other monitors."));
            FlexibleButton = AddOption(layout, Loc.T("Flexible custom layout (prototype)"), Loc.T("Place game and workspace rectangles on one screen. ") + WorkspaceEditorLayout.FlexibleAddon);

            Button savedChoice = current == WorkspaceEditorLayout.Flexible ? FlexibleButton
                : current == WorkspaceEditorLayout.Multiple ? MultipleButton
                : current == WorkspaceEditorLayout.Secondary ? SecondaryButton
                : current == WorkspaceEditorLayout.Single ? SingleButton : StandardButton;
            Button[] customButtons = { SingleButton, SecondaryButton, MultipleButton, FlexibleButton };
            Action updateChoices = () => {
                foreach (Button button in customButtons) button.Enabled = EnableCustom.Checked;
                AcceptButton = EnableCustom.Checked ? savedChoice : StandardButton;
            };
            EnableCustom.CheckedChanged += (s, e) => updateChoices();
            foreach (Button button in customButtons)
            {
                Button target = button;
                target.Click += (s, e) => {
                    if (!EnableCustom.Checked) return;
                    Secondary = target == SecondaryButton;
                    Multiple = target == MultipleButton;
                    Flexible = target == FlexibleButton;
                    DialogResult = DialogResult.OK;
                    Close();
                };
            }
            layout.Finish(null, defaultChoice: savedChoice);
            updateChoices();
            ActiveControl = (Control)AcceptButton;
        }

        private static Button AddOption(WorkspaceEditorLayout layout, string title, string description)
        {
            var button = new Button { Text = title, TextAlign = ContentAlignment.MiddleLeft, AutoSize = true,
                Dock = DockStyle.Fill, Margin = new Padding(0, 3, 0, 3), AccessibleDescription = description };
            layout.AddWide(button);
            layout.Guide(description);
            return button;
        }
    }

    // Named plans store only display geometry. Launcher, update, graphics and
    // window recovery preferences never travel with a workspace profile.
    internal static class WorkspacePlanProfiles
    {
        internal const string Key="WorkspaceProfilesV1";
        internal const string KeyV2="WorkspaceProfilesV2";
        public sealed class Record
        {
            public string ID;
            public string Name;
            public int MainWidth;
            public int MainHeight;
            public int WorkspaceWidth;
            public int WorkspaceHeight;
            public bool? ControllerAim;
            public Dictionary<string,string> Settings;
            public override string ToString() { return Name; }
        }
        public sealed class Store { public int Version=1; public List<Record> Items=new List<Record>(); }
        internal static bool PlanKey(string key)
        {
            return key.StartsWith("MirrorMembers.", StringComparison.Ordinal) || WorkspaceLayoutSettings.IsSetting(key) || WorkspaceLayoutSettings.IsWorkspaceRegionSetting(key)
                || IsSecondaryAreaKey(key)
                || Array.IndexOf(new[]{"WorkspacePrimary","MainhandIdentity","MainhandDevice","DisplayIdentityVersion","MonitorIdentities","MonitorDevices","Monitors","SingleDisplaySplit","PartialSpanEnabled","SecondaryAreaEnabled"},key)>=0;
        }
        private static bool IsSecondaryAreaKey(string key)
        {
            return Array.IndexOf(new[] { "SecondaryAreaIdentity", "SecondaryAreaX", "SecondaryAreaY", "SecondaryAreaWidth",
                "SecondaryAreaHeight", "SecondaryMonitorWidth", "SecondaryMonitorHeight" }, key) >= 0;
        }

        internal static string Name(string name)
        {
            name=(name??"").Trim();
            if(name.Length<1||name.Length>48||name.IndexOf('|')>=0)throw new InvalidOperationException(Loc.T("Use a profile name with 1 to 48 characters, without vertical bars or control characters."));
            foreach(char c in name)if(char.IsControl(c))throw new InvalidOperationException(Loc.T("Profile names cannot contain control characters."));
            return name;
        }

        internal static bool CanSaveLayout(IDictionary<string, string> settings, IList<MonitorSelection.Display> displays)
        {
            try
            {
                var plan = MonitorSelection.CreatePlan(settings, displays);
                return plan.MultiRegion || ForeverControllerAim.SupportsLayout(plan);
            }
            catch (InvalidOperationException) { return false; }
        }
        private static Store ReadLegacy(IDictionary<string,string> settings)
        {
            string raw;if(!settings.TryGetValue(Key,out raw))return new Store();
            try {
                if(raw.Length>196608)throw new FormatException();
                byte[] bytes=Convert.FromBase64String(raw);if(bytes.Length>131072)throw new FormatException();
                var store=new JavaScriptSerializer{MaxJsonLength=131072,RecursionLimit=8}.Deserialize<Store>(Encoding.UTF8.GetString(bytes));
                if(store==null||store.Version!=1||store.Items==null||store.Items.Count>20)throw new FormatException();
                var ids=new HashSet<string>(StringComparer.Ordinal);var names=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach(var item in store.Items) {
                    if(item==null||item.ID==null||!Regex.IsMatch(item.ID,"^[a-f0-9]{32}$")||!ids.Add(item.ID)
                        ||Name(item.Name)!=item.Name||!names.Add(item.Name)||item.Settings==null||item.Settings.Count>40
                        ||item.MainWidth<960||item.MainHeight<600)throw new FormatException();
                    foreach(var pair in item.Settings)if(!PlanKey(pair.Key)||WorkspaceLayoutSettings.IsSetting(pair.Key)||pair.Value==null||pair.Value.Length>4096)throw new FormatException();
                }
                return store;
            } catch(Exception ex) {
                if(!(ex is FormatException||ex is ArgumentException||ex is InvalidOperationException))throw;
                throw new InvalidOperationException(Loc.T("Saved workspace profiles could not be read. Existing preferences were retained."));
            }
        }
        internal static Store Read(IDictionary<string,string> settings)
        {
            string raw;if(!settings.TryGetValue(KeyV2,out raw))return ReadLegacy(settings);
            try {
                if(raw.Length>699052)throw new FormatException();
                byte[] bytes=Convert.FromBase64String(raw);if(bytes.Length>524288)throw new FormatException();
                var store=new JavaScriptSerializer{MaxJsonLength=524288,RecursionLimit=12}.Deserialize<Store>(new UTF8Encoding(false,true).GetString(bytes));
                if(store==null||store.Version!=2||store.Items==null||store.Items.Count>20)throw new FormatException();
                var ids=new HashSet<string>(StringComparer.Ordinal);var names=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach(var item in store.Items) {
                    if(item==null||item.ID==null||!Regex.IsMatch(item.ID,@"\A[a-f0-9]{32}\z")||!ids.Add(item.ID)
                        ||Name(item.Name)!=item.Name||!names.Add(item.Name)||item.Settings==null||item.Settings.Count>64
                        ||item.MainWidth<960||item.MainHeight<600)throw new FormatException();
                    foreach(var pair in item.Settings)if(!PlanKey(pair.Key)||pair.Value==null||pair.Value.Length>(WorkspaceLayoutSettings.IsSetting(pair.Key)?32768:4096))throw new FormatException();
                    if(WorkspaceLayoutSettings.Enabled(item.Settings))WorkspaceLayoutSettings.Read(item.Settings);
                }
                return store;
            } catch(Exception ex) {
                if(!(ex is FormatException||ex is ArgumentException||ex is InvalidOperationException))throw;
                throw new InvalidOperationException(Loc.T("Saved version 2 workspace profiles could not be read. Existing preferences were retained."));
            }
        }
        private static Dictionary<string,string> Write(IDictionary<string,string> current,Store store)
        {
            var result=new Dictionary<string,string>(current);
            if(store.Version==2||current.ContainsKey(KeyV2)||WorkspaceLayoutSettings.Enabled(current)) {
                store.Version=2;
                string version2=new JavaScriptSerializer{MaxJsonLength=524288,RecursionLimit=12}.Serialize(store);
                result[KeyV2]=Convert.ToBase64String(Encoding.UTF8.GetBytes(version2));
                Read(result);return result;
            }
            string json=new JavaScriptSerializer{MaxJsonLength=131072,RecursionLimit=8}.Serialize(store);
            result[Key]=Convert.ToBase64String(Encoding.UTF8.GetBytes(json));
            Read(result);
            return result;
        }
        private static Record Find(Store store,string id)
        {
            var record=store.Items.Find(item=>item.ID==id);
            if(record==null)throw new InvalidOperationException(Loc.T("Select an existing workspace profile."));return record;
        }
        internal static Dictionary<string,string> Save(IDictionary<string,string> current,string name,string replaceID,IList<MonitorSelection.Display> displays, bool? controllerAim = null)
        {
            name=Name(name);var store=Read(current);
            var plan=MonitorSelection.CreatePlan(current,displays);
            if (!plan.MultiRegion && !ForeverControllerAim.SupportsLayout(plan))
                throw new InvalidOperationException(Loc.T("Choose a two-display or multi-workspace layout before saving a workspace profile."));
            var geometry = plan.MultiRegion ? current : MonitorSelection.UpgradeIdentitySettings(current, displays);
            var item=replaceID==null?null:Find(store,replaceID);
            if(store.Items.Exists(other=>other!=item&&string.Equals(other.Name,name,StringComparison.OrdinalIgnoreCase)))throw new InvalidOperationException(Loc.T("A workspace profile already has that name."));
            if(item==null){if(store.Items.Count>=20)throw new InvalidOperationException(Loc.T("Keep at most 20 workspace profiles."));item=new Record{ID=Guid.NewGuid().ToString("N")};store.Items.Add(item);}
            item.Name=name;item.MainWidth=plan.MainhandBounds.Width;item.MainHeight=plan.MainhandBounds.Height;item.Settings=new Dictionary<string,string>();
            item.WorkspaceWidth = plan.MultiRegion ? 0 : displays[plan.WorkspaceIndex].Bounds.Width;
            item.WorkspaceHeight = plan.MultiRegion ? 0 : displays[plan.WorkspaceIndex].Bounds.Height;
            item.ControllerAim = controllerAim;
            foreach (var pair in geometry)
            {
                if (!PlanKey(pair.Key) || (!plan.FlexibleLayout && WorkspaceLayoutSettings.IsSetting(pair.Key))
                    || (!plan.PartialSecondary && IsSecondaryAreaKey(pair.Key))
                    || (!plan.MultiRegion && WorkspaceLayoutSettings.IsWorkspaceRegionSetting(pair.Key))) continue;
                item.Settings[pair.Key] = pair.Value;
            }
            var result = Write(geometry, store);
            SelectProfile(result, item);
            return result;
        }

        private static void SelectProfile(Dictionary<string, string> settings, Record item)
        {
            settings["WorkspaceProfileID"] = item.ID;
            settings["WorkspaceProfileName"] = item.Name;
            if (item.ControllerAim.HasValue) settings[ForeverControllerAim.ProfileSetting] = item.ControllerAim.Value.ToString();
            else settings.Remove(ForeverControllerAim.ProfileSetting);
        }
        internal static Dictionary<string,string> Load(IDictionary<string,string> current,string id,IList<MonitorSelection.Display> displays)
        {
            var item=Find(Read(current),id);var result=new Dictionary<string,string>(current);
            foreach(string key in new List<string>(result.Keys))if(PlanKey(key))result.Remove(key);
            foreach(var pair in item.Settings)result[pair.Key]=pair.Value;
            result["AutoSpan"]="False";
            SelectProfile(result, item);
            var plan=MonitorSelection.CreatePlan(result,displays);
            ValidateDisplays(item, plan, displays);
            return result;
        }

        internal static void ValidateSelected(IDictionary<string, string> settings, IList<MonitorSelection.Display> displays)
        {
            string id;
            if (!settings.TryGetValue("WorkspaceProfileID", out id)) return;
            ValidateDisplays(Find(Read(settings), id), MonitorSelection.CreatePlan(settings, displays), displays);
        }

        private static void ValidateDisplays(Record item, MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays)
        {
            bool workspaceMatches = plan.MultiRegion || (ForeverControllerAim.SupportsLayout(plan)
                && displays[plan.WorkspaceIndex].Bounds.Size == new Size(item.WorkspaceWidth, item.WorkspaceHeight));
            if(!workspaceMatches||plan.MainhandBounds.Width!=item.MainWidth||plan.MainhandBounds.Height!=item.MainHeight)
                throw new InvalidOperationException(Loc.T("A profile display resolution changed. Review the connected monitors and save an updated plan."));
        }
        internal static Dictionary<string,string> Rename(IDictionary<string,string> current,string id,string name)
        {
            name=Name(name);var store=Read(current);var item=Find(store,id);
            if(store.Items.Exists(other=>other!=item&&string.Equals(other.Name,name,StringComparison.OrdinalIgnoreCase)))throw new InvalidOperationException(Loc.T("A workspace profile already has that name."));
            item.Name=name;var result=Write(current,store);string active;
            if(result.TryGetValue("WorkspaceProfileID",out active)&&active==id)result["WorkspaceProfileName"]=name;
            return result;
        }
        internal static Dictionary<string,string> Delete(IDictionary<string,string> current,string id)
        {
            var store=Read(current);store.Items.Remove(Find(store,id));var result=Write(current,store);string active;
            if(result.TryGetValue("WorkspaceProfileID",out active)&&active==id){result.Remove("WorkspaceProfileID");result.Remove("WorkspaceProfileName");result.Remove(ForeverControllerAim.ProfileSetting);}
            return result;
        }
    }

    internal sealed class WorkspaceProfilesDialog : Form
    {
        internal Dictionary<string,string> Settings;
        internal bool PlanStaged;
        private readonly ComboBox selection=new ComboBox{DropDownStyle=ComboBoxStyle.DropDownList,Dock=DockStyle.Fill,DisplayMember="Name"};
        private readonly TextBox name=new TextBox{Dock=DockStyle.Fill,MaxLength=48};
        private readonly Func<List<MonitorSelection.Display>> readDisplays;
        private readonly Dictionary<string,Button> actionsByName=new Dictionary<string,Button>();
        private readonly ComboBox aimMode = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill };
        private readonly Label feedback=new Label{AutoSize=true,Dock=DockStyle.Fill,Margin=new Padding(0,12,0,8),AccessibleName=Loc.T("Profile status")};
        internal WorkspaceProfilesDialog(IDictionary<string,string> current,Func<List<MonitorSelection.Display>> displays)
        {
            Settings=new Dictionary<string,string>(current);readDisplays=displays;Text=Loc.T("Workspace profiles");ClientSize=new Size(620,400);MinimumSize=new Size(510,345);
            AutoScaleMode=AutoScaleMode.Dpi;Font=new Font("Segoe UI",10);StartPosition=FormStartPosition.CenterParent;MinimizeBox=false;MaximizeBox=false;
            var layout=new TableLayoutPanel{Dock=DockStyle.Fill,Padding=new Padding(16),ColumnCount=1,AutoScroll=true};
            layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));
            layout.Controls.Add(new Label{Text=Loc.T("Save your monitor areas as named display plans. Update selected replaces that plan with the display areas currently configured in Companion. To switch plans, choose Load selected, Save changes, and Span WoW Now. Then type /reload in WoW to load the matching panel layout."),AutoSize=true,MaximumSize=new Size(540,0),Margin=new Padding(0,0,0,12)});
            selection.AccessibleName=Loc.T("Saved workspace profiles");name.AccessibleName=Loc.T("Profile name");
            layout.Controls.Add(new Label{Text=Loc.T("Saved profiles"),AutoSize=true});layout.Controls.Add(selection);layout.Controls.Add(new Label{Text=Loc.T("Profile name"),AutoSize=true,Margin=new Padding(0,12,0,4)});layout.Controls.Add(name);
            aimMode.Items.AddRange(new object[] { Loc.T("Use Companion default"), Loc.T("On"), Loc.T("Off") });
            aimMode.SelectedIndex = 0;
            aimMode.AccessibleName = Loc.T("Align Gamepad Aim for this plan (Forever)");
            layout.Controls.Add(new Label { Text = aimMode.AccessibleName, AutoSize = true, Margin = new Padding(0, 12, 0, 4) });
            layout.Controls.Add(aimMode);
            var actions=new FlowLayoutPanel{AutoSize=true,Dock=DockStyle.Fill,WrapContents=true,Margin=new Padding(0,12,0,0)};
            Action<string,Action> button=(text,action)=>{var b=new Button{Text=Loc.T(text),AutoSize=true};actionsByName[text]=b;b.Click+=(s,e)=>{try{var previous=Settings;action();if(ReferenceEquals(previous,Settings))return;RefreshProfiles();feedback.ForeColor=CompanionUi.Text;feedback.Text=Loc.T("Changes are pending. Save changes keeps them; Cancel discards them. WoW has not been resized.");}catch(Exception ex){feedback.ForeColor=CompanionUi.Warning;feedback.Text=ex.Message;}};actions.Controls.Add(b);};
            button("Save as new",()=>{
                Settings=WorkspacePlanProfiles.Save(Settings,name.Text,null,readDisplays(),SelectedAim());
                Settings["AutoSpan"]="False";
                PlanStaged = true;
                selection.SelectedIndex=-1;
            });
            button("Update selected",()=>
            {
                var item = Selected();
                var prompt = string.Format(Loc.T("Replace the display areas and gamepad aim setting in {0} with the current settings?"), item.Name);
                if (MessageBox.Show(this, prompt, Text, MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK) return;
                Settings = WorkspacePlanProfiles.Save(Settings, item.Name, item.ID, readDisplays(), SelectedAim());
                Settings["AutoSpan"] = "False";
                PlanStaged = true;
            });
            button("Load selected",()=>{Settings=WorkspacePlanProfiles.Load(Settings,Selected().ID,readDisplays());PlanStaged=true;});
            button("Rename",()=>Settings=WorkspacePlanProfiles.Rename(Settings,Selected().ID,name.Text));
            button("Delete",()=>{var item=Selected();if(MessageBox.Show(this,Loc.T("Delete the saved profile '")+item.Name+Loc.T("'? The current display areas and addon layouts are retained."),Text,MessageBoxButtons.OKCancel,MessageBoxIcon.Question)==DialogResult.OK)Settings=WorkspacePlanProfiles.Delete(Settings,item.ID);});
            layout.Controls.Add(actions);layout.Controls.Add(feedback);
            var done=new Button{Text=Loc.T("Save changes"),AutoSize=true,DialogResult=DialogResult.OK};var cancel=new Button{Text=Loc.T("Cancel"),AutoSize=true,DialogResult=DialogResult.Cancel};
            var footer=new FlowLayoutPanel{Dock=DockStyle.Bottom,AutoSize=true,FlowDirection=FlowDirection.RightToLeft,Padding=new Padding(12)};footer.Controls.Add(cancel);footer.Controls.Add(done);
            Controls.Add(layout);Controls.Add(footer);AcceptButton=done;CancelButton=cancel;
            selection.SelectedIndexChanged+=(s,e)=>{var item=selection.SelectedItem as WorkspacePlanProfiles.Record;if(item!=null){name.Text=item.Name;aimMode.SelectedIndex=item.ControllerAim.HasValue ? (item.ControllerAim.Value ? 1 : 2) : 0;}UpdateActions();};
            name.TextChanged+=(s,e)=>UpdateActions();RefreshProfiles();CompanionUi.Apply(this);
            if (!WorkspacePlanProfiles.CanSaveLayout(Settings, readDisplays()))
            {
                feedback.Text = Loc.T("Choose two full displays or save a Secondary Area, Multiple workspaces, or Flexible layout. Then return here to name the plan.");
            }
            else if (selection.Items.Count == 0)
            {
                feedback.Text = Loc.T("Enter a name and choose Save as new. Click Save changes to keep the profile.");
            }
            else
            {
                feedback.Text = Loc.T("Choose a saved plan to load or manage. Changes stay pending until Save changes.");
            }
        }
        private void UpdateActions()
        {
            bool selected=selection.SelectedItem is WorkspacePlanProfiles.Record,validName=true;
            try{WorkspacePlanProfiles.Name(name.Text);}catch(InvalidOperationException){validName=false;}
            bool plan=WorkspacePlanProfiles.CanSaveLayout(Settings, readDisplays());
            aimMode.Enabled = plan;
            var store=WorkspacePlanProfiles.Read(Settings);bool fresh=!store.Items.Exists(item=>string.Equals(item.Name,name.Text.Trim(),StringComparison.OrdinalIgnoreCase));
            foreach(var pair in actionsByName)pair.Value.Enabled=pair.Key=="Save as new"?plan&&validName&&fresh&&store.Items.Count<20:
                pair.Key=="Update selected"?selected&&plan:pair.Key=="Rename"?selected&&validName:selected;
        }
        private bool? SelectedAim()
        {
            return aimMode.SelectedIndex == 0 ? (bool?)null : aimMode.SelectedIndex == 1;
        }

        private WorkspacePlanProfiles.Record Selected()
        {
            var item=selection.SelectedItem as WorkspacePlanProfiles.Record;
            if(item==null)throw new InvalidOperationException(Loc.T("Select a saved workspace profile."));return item;
        }
        private void RefreshProfiles()
        {
            var selected=selection.SelectedItem as WorkspacePlanProfiles.Record;string id=selected==null?null:selected.ID;
            var items=WorkspacePlanProfiles.Read(Settings).Items;items.Sort((a,b)=>string.Compare(a.Name,b.Name,StringComparison.CurrentCultureIgnoreCase));
            selection.Items.Clear();foreach(var item in items)selection.Items.Add(item);
            if(id==null)Settings.TryGetValue("WorkspaceProfileID",out id);
            int index=items.FindIndex(item=>item.ID==id);selection.SelectedIndex=index>=0?index:(items.Count>0?0:-1);
            UpdateActions();
        }
    }

    internal sealed class WorkspaceRegionsDialog : Form
    {
        internal Dictionary<string,string> Settings;
        internal readonly ComboBox Game=new ComboBox{DropDownStyle=ComboBoxStyle.DropDownList,Dock=DockStyle.Fill};
        internal readonly ComboBox Primary=new ComboBox{DropDownStyle=ComboBoxStyle.DropDownList,Dock=DockStyle.Fill};
        internal readonly CheckBox UseRegions=new CheckBox{Text=Loc.T("Use this layout"),Checked=true,AutoSize=true};
        internal readonly CheckBox Second=new CheckBox{Text=Loc.T("Use Workspace 2"),Checked=true,AutoSize=true};
        internal readonly CheckBox Third=new CheckBox{Text=Loc.T("Use Workspace 3"),Checked=false,AutoSize=true};
        internal const int Slots=WorkspaceLayoutPlanner.MaximumWorkspaces;
        internal static string WorkspaceName(int index)
        {
            return Loc.T("Workspace ") + (index + 1);
        }
        internal readonly ComboBox[] Monitors=new ComboBox[Slots];
        internal readonly NumericUpDown[,] Areas=new NumericUpDown[Slots,4];
        internal readonly Button[] SelectAreas=new Button[Slots];
        private readonly IList<MonitorSelection.Display> displays;
        private readonly IDictionary<string,string> original;
        private readonly string[] ids=new string[Slots];
        private bool loading;
        private Label preview;
        private readonly Label[] slotHeadings=new Label[Slots];
        private readonly Panel pinnedPreview;
        internal readonly Button SavePlan=new Button{Text=Loc.T("Save plan"),AutoSize=true};
        internal readonly WorkspacePlanPreview Diagram=new WorkspacePlanPreview();
        internal WorkspaceRegionsDialog(IList<MonitorSelection.Display> connected,IDictionary<string,string> settings, int[] draft = null)
        {
            displays = connected;
            original = settings;
            var layout = new WorkspaceEditorLayout(this, WorkspaceEditorLayout.Multiple, new Size(670, 768), new Size(520, 440), 39, 61);
            var table = layout.Table;
            layout.Heading(Loc.T("1. Choose the game monitor"));
            layout.Guide(Loc.T("Use one full monitor for the game and a different monitor for each workspace (up to three workspaces, four monitors in total). The default workspace receives panels without a workspace assignment."));
            layout.ExplainReplacement(settings, WorkspaceEditorLayout.Multiple);
            for(int i=0;i<displays.Count;i++)Game.Items.Add(CompanionUi.DisplayName(displays[i],i));
            string main;settings.TryGetValue("MainhandIdentity",out main);
            Game.SelectedIndex=draft == null ? Find(main,displays.Count > 0 ? 0 : -1) : draft[0];
            string count;
            if (draft != null) { Second.Checked=true; Third.Checked=false; }
            else if(settings.TryGetValue("WorkspaceRegionCount",out count)){Second.Checked=count!="1";Third.Checked=count=="3";}
            else{Second.Checked=displays.Count>=3;Third.Checked=false;}
            layout.Field(Loc.T("Layout"), UseRegions);
            layout.Field(Loc.T("Game monitor"), Game);
            layout.Field(Loc.T("Second workspace"), Second);
            layout.Field(Loc.T("Third workspace"), Third);
            Third.AccessibleDescription = Loc.T("Adds Workspace 3 on a fourth monitor.");
            layout.Field(Loc.T("Default workspace"), Primary);
            Primary.AccessibleDescription = Loc.T("Where supported panels go when they have no assigned workspace.");
            loading = true;
            for (int i = 0; i < Slots; i++)
            {
                int slot = i;
                string p = "WorkspaceRegion" + (i + 1), id, identity;
                slotHeadings[i] = layout.Heading((i + 2) + Loc.T(". Set ") + WorkspaceName(i));
                ids[i]=settings.TryGetValue(p+"Id",out id)?id:("workspace-" + (char)('a' + i));
                settings.TryGetValue(p+"Identity",out identity);
                Monitors[i]=new ComboBox{DropDownStyle=ComboBoxStyle.DropDownList,Dock=DockStyle.Fill};
                for(int j=0;j<displays.Count;j++)Monitors[i].Items.Add(CompanionUi.DisplayName(displays[j],j));
                int fallback = -1;
                for (int j = 0; j < displays.Count; j++)
                {
                    bool used = j == Game.SelectedIndex;
                    for (int k = 0; k < i; k++) used = used || j == Monitors[k].SelectedIndex;
                    if (!used) { fallback = j; break; }
                }
                Monitors[i].SelectedIndex=draft != null && i + 1 < draft.Length ? draft[i + 1] : Find(identity,fallback);
                layout.Field(WorkspaceName(i) + Loc.T(" monitor"), Monitors[i]);
                var visual = new Button { Text = WorkspaceEditorLayout.SelectArea, AutoSize = true, Dock = DockStyle.Fill, MaximumSize = new Size(0, 38) };
                SelectAreas[i] = visual;
                layout.Field(Loc.T("Pick an area"), visual);
                string[] labels = { Loc.T("Left offset (px)"), Loc.T("Top offset (px)"), Loc.T("Width (px)"), Loc.T("Height (px)") };
                for (int n = 0; n < 4; n++)
                {
                    Areas[i,n] = new NumericUpDown { Minimum = 0, Maximum = 32768, Dock = DockStyle.Fill };
                    layout.Field(labels[n], Areas[i,n]);
                    Areas[i,n].AccessibleName = WorkspaceName(i) + " " + labels[n];
                }
                visual.AccessibleName=Loc.T("Select ") + WorkspaceName(i) + Loc.T(" area on monitor");
                visual.Click+=(s,e)=>EditArea(slot);
                Monitors[i].SelectedIndexChanged+=(s,e)=> {if(!loading){LoadArea(slot);UpdatePreview();}};
                for(int n=0;n<4;n++)Areas[i,n].ValueChanged+=(s,e)=>{if(!loading)UpdatePreview();};
                LoadArea(i, draft != null && i + 1 < draft.Length, 1024);
            }
            UpdateDefaultChoices();
            // Allow room for Character and its side tabs at common UI scales.
            // Keep the smaller draft available for more distant displays.
            if (draft != null)
            {
                try { MonitorSelection.CreatePlan(Proposed(), displays); }
                catch (InvalidOperationException)
                {
                    for (int i=0; i<ActiveCount(); i++) LoadArea(i, true, 800);
                }
            }
            string primary;
            if(settings.TryGetValue("WorkspacePrimary",out primary))
                for(int i=1;i<Slots;i++)if(primary==ids[i]&&i<ActiveCount())Primary.SelectedIndex=i;
            loading=false;
            Diagram.Displays = displays;
            pinnedPreview = new Panel { Dock = DockStyle.Bottom, Height = 164, Padding = new Padding(20, 6, 20, 0) };
            pinnedPreview.Controls.Add(Diagram);
            preview = new Label();
            Game.SelectedIndexChanged+=(s,e)=>UpdatePreview();Primary.SelectedIndexChanged+=(s,e)=>UpdatePreview();UseRegions.CheckedChanged+=(s,e)=>UpdatePreview();
            Second.CheckedChanged += (s, e) => UpdatePreview();
            Third.CheckedChanged += (s, e) => UpdatePreview();
            SavePlan.Click += (s, e) =>
            {
                try
                {
                    var proposed = Proposed();
                    if (UseRegions.Checked)
                    {
                        MonitorSelection.CreatePlan(proposed, displays);
                        if (!ConfirmWorkspaceRemoval()) return;
                    }
                    Settings = proposed;
                    DialogResult = DialogResult.OK;
                    Close();
                }
                catch (Exception ex)
                {
                    MessageBox.Show(this, ex.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Information);
                }
            };
            layout.Finish(SavePlan, preview, pinnedPreview: pinnedPreview);
            UpdatePreview();
        }
        internal void FitToWorkingArea(Rectangle workArea)
        {
            CompanionUi.Fit(this,workArea);
        }
        private int Find(string identity, int fallback)
        {
            return string.IsNullOrEmpty(identity) ? fallback : Math.Max(-1, MonitorSelection.FindDisplay(displays, identity, null));
        }
        private void LoadArea(int slot, bool nearGame = false, int draftWidth = 800)
        {
            if(Monitors[slot].SelectedIndex<0)return;
            bool prior=loading;loading=true;
            var monitor=displays[Monitors[slot].SelectedIndex];string p="WorkspaceRegion"+(slot+1),identity;
            bool saved=original.TryGetValue(p+"Identity",out identity)&&MonitorSelection.FindDisplay(displays,identity,null)==Monitors[slot].SelectedIndex;
            string[] keys={"X","Y","Width","Height"};int[] defaults={0,0,Math.Min(nearGame && !saved ? draftWidth : 800,monitor.Bounds.Width),Math.Min(1080,monitor.Bounds.Height)};
            // Start a new dashboard draft against the game-facing edge.
            // With an offset or portrait display the desktop's top-left can
            // needlessly enlarge the backing surface beyond the safety limit.
            if (nearGame && !saved && Game.SelectedIndex >= 0)
            {
                Rectangle game = displays[Game.SelectedIndex].Bounds;
                defaults[0] = Math.Max(0, Math.Min(monitor.Bounds.Width - defaults[2], game.Left - monitor.Bounds.Left));
                defaults[1] = Math.Max(0, Math.Min(monitor.Bounds.Height - defaults[3], game.Top - monitor.Bounds.Top));
            }
            for(int n=0;n<4;n++){string value;int parsed;Areas[slot,n].Value=saved&&original.TryGetValue(p+keys[n],out value)&&int.TryParse(value,out parsed)?Math.Max(0,Math.Min(32768,parsed)):defaults[n];}
            loading=prior;
        }
        private void EditArea(int slot)
        {
            if(Monitors[slot].SelectedIndex<0)return;
            try{var monitor=displays[Monitors[slot].SelectedIndex].Bounds;
                var selection=new WorkspaceAreaSelection(monitor.Size,new Rectangle((int)Areas[slot,0].Value,(int)Areas[slot,1].Value,(int)Areas[slot,2].Value,(int)Areas[slot,3].Value));
                using(var overlay=new WorkspaceAreaOverlay(monitor,selection)){if(overlay.ShowDialog(this)!=DialogResult.OK)return;
                    loading=true;int[] values={selection.Area.X,selection.Area.Y,selection.Area.Width,selection.Area.Height};for(int n=0;n<4;n++)Areas[slot,n].Value=values[n];loading=false;UpdatePreview();}}
            catch(ArgumentException ex){loading=false;MessageBox.Show(this,ex.Message,Text);}
        }
        // Workspaces in use: A always, B when checked, C only together with B.
        internal int ActiveCount()
        {
            return 1 + (Second.Checked ? 1 : 0) + (Second.Checked && Third.Checked ? 1 : 0);
        }

        internal Dictionary<string,string> Proposed()
        {
            return Proposed(ActiveCount());
        }

        private bool ConfirmWorkspaceRemoval()
        {
            string value;
            int savedCount;
            int count = ActiveCount();
            if (!MonitorSelection.MultiEnabled(original)
                || !original.TryGetValue("WorkspaceRegionCount", out value)
                || !int.TryParse(value, out savedCount) || savedCount <= count) return true;

            string removed = savedCount == 3 && count == 1
                ? Loc.T("Workspaces 2 and 3") : WorkspaceName(count);
            return MessageBox.Show(this, Loc.T("Remove ") + removed + Loc.T(" from the next plan? Their panels will use the default workspace. Saved positions are retained."),
                Text, MessageBoxButtons.OKCancel, MessageBoxIcon.Question) == DialogResult.OK;
        }

        private void UpdateDefaultChoices()
        {
            int count = ActiveCount();
            if (Primary.Items.Count == count) return;
            int selected = Primary.SelectedIndex;
            Primary.Items.Clear();
            for (int i = 0; i < count; i++) Primary.Items.Add(WorkspaceName(i));
            Primary.SelectedIndex = selected >= 0 && selected < count ? selected : 0;
        }

        private Dictionary<string,string> Proposed(int count)
        {
            if(!UseRegions.Checked) {
                // Turning the feature off must remain possible after a required
                // display disappears. Retain all saved region definitions.
                var disabled=new Dictionary<string,string>(original);
                disabled[WorkspaceLayoutSettings.EnabledKey]="False";disabled["WorkspaceRegionsEnabled"]="False";disabled["PartialSpanEnabled"]="False";
                disabled["SecondaryAreaEnabled"]="False";disabled["SingleDisplaySplit"]="False";disabled["AutoSpan"]="False";
                int game=Game.SelectedIndex,workspace=Monitors[0].SelectedIndex;
                if(game>=0&&workspace>=0&&game!=workspace) {
                    var g=displays[game];var w=displays[workspace];
                    disabled["DisplayIdentityVersion"]="2";disabled["MainhandIdentity"]=g.StableId;disabled["MainhandDevice"]=g.DeviceName;
                    disabled["MonitorIdentities"]=g.StableId+"|"+w.StableId;disabled["MonitorDevices"]=g.DeviceName+"|"+w.DeviceName;
                    disabled["Monitors"]=game+","+workspace;
                }
                return disabled;
            }
            if (Game.SelectedIndex < 0 || Monitors[0].SelectedIndex < 0)
                throw new InvalidOperationException(Loc.T("Choose connected monitors for the game and Workspace 1."));
            for (int slot = 1; slot < count; slot++)
            {
                string name = WorkspaceName(slot);
                if (displays.Count < slot + 2)
                    throw new InvalidOperationException(name + Loc.T(" needs ") + (slot == 1 ? Loc.T("a third") : Loc.T("a fourth"))
                        + Loc.T(" connected monitor. Connect one or turn off ") + name + ".");
                int chosen = Monitors[slot].SelectedIndex;
                bool clash = chosen < 0 || chosen == Game.SelectedIndex;
                for (int k = 0; k < slot; k++) clash = clash || chosen == Monitors[k].SelectedIndex;
                if (clash) throw new InvalidOperationException(Loc.T("Choose a separate monitor for ") + name + ".");
            }
            var result=new Dictionary<string,string>(original);
            result[WorkspaceLayoutSettings.EnabledKey]="False";result["WorkspaceRegionsEnabled"]=UseRegions.Checked.ToString();result["WorkspaceRegionVersion"]="2";result["WorkspaceRegionCount"]=count.ToString();
            result["PartialSpanEnabled"]="False";result["SecondaryAreaEnabled"]="False";result["SingleDisplaySplit"]="False";result["AutoSpan"]="False";
            result["DisplayIdentityVersion"]="2";result["MainhandIdentity"]=displays[Game.SelectedIndex].StableId;result["MainhandDevice"]=displays[Game.SelectedIndex].DeviceName;
            result["WorkspacePrimary"]=ids[Primary.SelectedIndex>0&&Primary.SelectedIndex<count?Primary.SelectedIndex:0];
            var identities=new List<string>{displays[Game.SelectedIndex].StableId};var devices=new List<string>{displays[Game.SelectedIndex].DeviceName};var legacy=new List<string>{Game.SelectedIndex.ToString()};
            for(int i=0;i<count;i++) {
                var monitor=displays[Monitors[i].SelectedIndex];string p="WorkspaceRegion"+(i+1);result[p+"Id"]=ids[i];result[p+"Identity"]=monitor.StableId;
                result[p+"MonitorWidth"]=monitor.Bounds.Width.ToString();result[p+"MonitorHeight"]=monitor.Bounds.Height.ToString();
                string[] keys={"X","Y","Width","Height"};for(int n=0;n<4;n++)result[p+keys[n]]=Areas[i,n].Value.ToString();
                identities.Add(monitor.StableId);devices.Add(monitor.DeviceName);legacy.Add(Monitors[i].SelectedIndex.ToString());
            }
            result["MonitorIdentities"]=string.Join("|",identities.ToArray());result["MonitorDevices"]=string.Join("|",devices.ToArray());result["Monitors"]=string.Join(",",legacy.ToArray());return result;
        }
        private void UpdatePreview()
        {
            if(loading||preview==null)return;
            bool enabled=UseRegions.Checked;
            int count=ActiveCount();
            Second.Enabled=enabled;Third.Enabled=enabled&&Second.Checked;Primary.Enabled=enabled&&count>1;
            pinnedPreview.Visible = enabled;
            var table = (TableLayoutPanel)Monitors[1].Parent;
            table.SuspendLayout();
            try
            {
                for (int slot = 1; slot < Slots; slot++)
                {
                    bool shown = slot < count;
                    slotHeadings[slot].Visible = shown;
                    foreach (Control field in new Control[] { Monitors[slot], Areas[slot,0], Areas[slot,1], Areas[slot,2], Areas[slot,3], SelectAreas[slot] })
                    {
                        field.Visible = shown;
                        var label = table.GetControlFromPosition(0, table.GetRow(field));
                        if (label != null) label.Visible = shown;
                    }
                }
            }
            finally { table.ResumeLayout(true); }
            loading = true;
            try { UpdateDefaultChoices(); }
            finally { loading = false; }
            for(int i=0;i<Slots;i++) {
                bool active=enabled&&i<count;
                if(i>0)Monitors[i].Enabled=active;
                for(int n=0;n<4;n++)Areas[i,n].Enabled=active;
                SelectAreas[i].Enabled=active&&Monitors[i].SelectedIndex>=0;
            }
            try
            {
                var settings = Proposed();
                if (!enabled)
                {
                    WorkspaceEditorLayout.UpdateStatus(SavePlan, preview, Diagram, null,
                        Loc.T("Custom workspaces are off. Save the plan, then review Span displays and Mainhand (game)."), true);
                    return;
                }
                var plan = MonitorSelection.CreatePlan(settings, displays);
                double ratio = (double)plan.Bounds.Width * plan.Bounds.Height / ((long)plan.MainhandBounds.Width * plan.MainhandBounds.Height);
                string[] ready = { Loc.T("One workspace is ready."), Loc.T("Two workspaces are ready."), Loc.T("Three workspaces are ready.") };
                string summary = ready[Math.Max(0, Math.Min(ready.Length, plan.Workspaces.Length) - 1)];
                if (ratio >= 2)
                    summary += string.Format(Loc.T(" WoW renders {0:0.0}× the game area. This can affect performance."), ratio);
                WorkspaceEditorLayout.UpdateStatus(SavePlan, preview, Diagram, plan, summary, true);
                Diagram.AccessibleDescription = string.Format(Loc.T("{0} × {1} pixels across the game and workspace areas."), plan.Bounds.Width, plan.Bounds.Height);
            }
            catch (Exception ex)
            {
                // Keep the largest valid part of the current draft in view while
                // the user fixes a later workspace. Never save that partial preview.
                MonitorSelection.Plan partial = null; int partialCount = 0;
                for (int tryCount = count - 1; tryCount >= 1 && partial == null; tryCount--)
                {
                    try { partial = MonitorSelection.CreatePlan(Proposed(tryCount), displays); partialCount = tryCount; }
                    catch (InvalidOperationException) { }
                }
                string shown = partialCount == 2 ? Loc.T("Preview shows the game, Workspace 1 and Workspace 2.") : Loc.T("Preview shows the game and Workspace 1.");
                string message = WorkspaceEditorLayout.InvalidPlan + ex.Message;
                if (partial != null) message += "\r\n" + shown;
                WorkspaceEditorLayout.UpdateStatus(SavePlan, preview, Diagram, partial, message, false, showEmptyPreview: true);
                Diagram.AccessibleDescription = partial == null ? message : shown;
            }
        }
    }

    internal sealed class SecondaryAreaDialog : Form
    {
        internal Dictionary<string,string> Settings;
        private readonly ComboBox game=new ComboBox {DropDownStyle=ComboBoxStyle.DropDownList,Dock=DockStyle.Fill};
        private readonly ComboBox work=new ComboBox {DropDownStyle=ComboBoxStyle.DropDownList,Dock=DockStyle.Fill};
        private readonly NumericUpDown x=new NumericUpDown(), y=new NumericUpDown(), width=new NumericUpDown(), height=new NumericUpDown();
        private readonly CheckBox enabled=new CheckBox {Text=Loc.T("Use this layout"),Checked=true,AutoSize=true};
        internal readonly Button SavePlan=new Button{Text=Loc.T("Save plan"),AutoSize=true};
        internal SecondaryAreaDialog(IList<MonitorSelection.Display> displays, IDictionary<string,string> settings)
        {
            var layout = new WorkspaceEditorLayout(this, Loc.T("Two-monitor workspace"), new Size(640, 695), new Size(500, 430), 40, 60);
            layout.Heading(Loc.T("1. Choose two monitors"));
            layout.Guide(Loc.T("Custom area only: this uses a chosen rectangle on the second monitor. For two whole monitors, cancel and keep standard layout on the dashboard."));
            layout.ExplainReplacement(settings, WorkspaceEditorLayout.Secondary);
            for (int i = 0; i < displays.Count; i++)
            {
                string name = CompanionUi.DisplayName(displays[i], i);
                game.Items.Add(name);
                work.Items.Add(name);
            }
            for(int i=0;i<displays.Count;i++) {
                string id; if(settings.TryGetValue("MainhandIdentity",out id)&&MonitorSelection.FindDisplay(displays,id,null)==i)game.SelectedIndex=i;
                if(settings.TryGetValue("SecondaryAreaIdentity",out id)&&MonitorSelection.FindDisplay(displays,id,null)==i)work.SelectedIndex=i;
            }
            if(game.SelectedIndex<0&&displays.Count>0&&!settings.ContainsKey("MainhandIdentity"))game.SelectedIndex=0;
            if(work.SelectedIndex<0&&displays.Count>1&&!settings.ContainsKey("SecondaryAreaIdentity"))work.SelectedIndex=game.SelectedIndex==0?1:0;
            foreach(var n in new NumericUpDown[] {x,y,width,height}) {n.Minimum=0;n.Maximum=32768;n.Dock=DockStyle.Fill;}
            layout.Field(Loc.T("Layout"), enabled);
            layout.Field(Loc.T("Game monitor"), game);
            layout.Field(Loc.T("Workspace monitor"), work);
            layout.Heading(Loc.T("2. Set the workspace area"));
            layout.Guide(Loc.T("New plans use the full workspace monitor. Select a smaller area only if you want to leave desktop space free."));
            var visual = new Button { Text = WorkspaceEditorLayout.SelectArea, AutoSize = true, Dock = DockStyle.Fill, MaximumSize = new Size(0, 38) };
            layout.Field(Loc.T("Pick an area"), visual);
            layout.Field(Loc.T("Left offset (px)"), x);
            layout.Field(Loc.T("Top offset (px)"), y);
            layout.Field(Loc.T("Workspace width (px)"), width);
            layout.Field(Loc.T("Workspace height (px)"), height);
            var review = layout.Heading(Loc.T("3. Review the layout"));
            var diagram = new WorkspacePlanPreview { Displays = displays };
            layout.AddWide(diagram);
            var preview = new Label();
            Func<Dictionary<string,string>> proposed=()=> {
                var result=new Dictionary<string,string>(settings);result[WorkspaceLayoutSettings.EnabledKey]="False";result["SecondaryAreaEnabled"]=enabled.Checked.ToString();result["PartialSpanEnabled"]="False";result["WorkspaceRegionsEnabled"]="False";
                if(!enabled.Checked)return result;
                if(game.SelectedIndex<0||work.SelectedIndex<0||game.SelectedIndex==work.SelectedIndex)throw new InvalidOperationException(Loc.T("Choose two different connected monitors."));
                var g=displays[game.SelectedIndex];var w=displays[work.SelectedIndex];
                result["DisplayIdentityVersion"]="2";result["MonitorIdentities"]=g.StableId+"|"+w.StableId;result["MonitorDevices"]=g.DeviceName+"|"+w.DeviceName;result["Monitors"]=g.Index+","+w.Index;
                result["MainhandIdentity"]=g.StableId;result["MainhandDevice"]=g.DeviceName;result["SecondaryAreaIdentity"]=w.StableId;
                result["SecondaryMonitorWidth"]=w.Bounds.Width.ToString();result["SecondaryMonitorHeight"]=w.Bounds.Height.ToString();
                result["SecondaryAreaX"]=x.Value.ToString();result["SecondaryAreaY"]=y.Value.ToString();result["SecondaryAreaWidth"]=width.Value.ToString();result["SecondaryAreaHeight"]=height.Value.ToString();result["AutoSpan"]="False";result["SingleDisplaySplit"]="False";
                return result;
            };
            Action update = () =>
            {
                visual.Enabled = enabled.Checked && work.SelectedIndex >= 0;
                foreach (var field in new[] { x, y, width, height }) field.Enabled = enabled.Checked;
                try
                {
                    if (!enabled.Checked)
                    {
                        WorkspaceEditorLayout.UpdateStatus(SavePlan, preview, diagram, null,
                            Loc.T("The custom area is off. Save the plan, then review Span displays and Mainhand (game)."), true);
                        return;
                    }
                    var plan = MonitorSelection.CreatePlan(proposed(), displays);
                    string summary = string.Format(Loc.T("Workspace ready on Display {0} ({1:N0} × {2:N0} px)."),
                        work.SelectedIndex + 1, plan.WorkspaceBounds.Width, plan.WorkspaceBounds.Height);
                    WorkspaceEditorLayout.UpdateStatus(SavePlan, preview, diagram, plan, summary + "\r\n" + ForeverControllerAim.Preview(plan), true);
                }
                catch (Exception ex)
                {
                    WorkspaceEditorLayout.UpdateStatus(SavePlan, preview, diagram, null, WorkspaceEditorLayout.InvalidPlan + ex.Message, false);
                }
                finally { review.Visible = diagram.Plan != null; }
            };
            Action load=()=> {
                if(work.SelectedIndex<0||game.SelectedIndex<0)return;var w=displays[work.SelectedIndex];
                int dx=0,dy=0,dw=w.Bounds.Width,dh=w.Bounds.Height;
                string id;bool saved=settings.TryGetValue("SecondaryAreaIdentity",out id)&&MonitorSelection.FindDisplay(displays,id,null)==work.SelectedIndex;
                NumericUpDown[] controls={x,y,width,height};string[] keys={"SecondaryAreaX","SecondaryAreaY","SecondaryAreaWidth","SecondaryAreaHeight"};int[] values={dx,dy,dw,dh};
                for(int i=0;i<4;i++){int v;string value;controls[i].Value=saved&&settings.TryGetValue(keys[i],out value)&&int.TryParse(value,out v)?Math.Max(0,Math.Min(32768,v)):values[i];}update();
            };
            game.SelectedIndexChanged+=(s,e)=>load();work.SelectedIndexChanged+=(s,e)=>load();foreach(var n in new NumericUpDown[] {x,y,width,height})n.ValueChanged+=(s,e)=>update();enabled.CheckedChanged+=(s,e)=>update();
            visual.Click+=(s,e)=> {if(work.SelectedIndex<0)return;try {var m=displays[work.SelectedIndex].Bounds;var selection=new WorkspaceAreaSelection(m.Size,new Rectangle((int)x.Value,(int)y.Value,(int)width.Value,(int)height.Value));using(var overlay=new WorkspaceAreaOverlay(m,selection)){if(overlay.ShowDialog(this)!=DialogResult.OK)return;x.Value=selection.Area.X;y.Value=selection.Area.Y;width.Value=selection.Area.Width;height.Value=selection.Area.Height;}}catch(ArgumentException ex){MessageBox.Show(this,ex.Message,Text);}};
            SavePlan.Click += (s, e) =>
            {
                try
                {
                    var pending = proposed();
                    if (enabled.Checked) MonitorSelection.CreatePlan(pending, displays);
                    Settings = pending;
                    DialogResult = DialogResult.OK;
                    Close();
                }
                catch (Exception ex)
                {
                    MessageBox.Show(this, ex.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Information);
                }
            };
            layout.Finish(SavePlan, preview);
            load();
            update();
        }
    }

    // Editing this dialog changes only a pending settings copy. The owner saves
    // atomically on OK; native window changes remain an explicit Span action.
    internal sealed class PartialSpanDialog : Form
    {
        internal Dictionary<string, string> Settings;
        internal readonly ComboBox DisplaySelector = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill };
        internal readonly NumericUpDown OccupiedWidth = new NumericUpDown { Minimum = 1, Maximum = 32768, Dock = DockStyle.Fill };
        internal readonly NumericUpDown WorkspaceWidth = new NumericUpDown { Minimum = 1, Maximum = 32768, Dock = DockStyle.Fill };
        internal readonly Button SavePlan=new Button{Text=Loc.T("Save plan"),AutoSize=true};
        private readonly CheckBox enabled = new CheckBox { Text = Loc.T("Use this layout"), AutoSize = true };
        private readonly ComboBox edge = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill };
        private readonly ComboBox side = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill };
        private readonly Label preview = new Label();
        internal PartialSpanDialog(IList<MonitorSelection.Display> displays, IDictionary<string, string> settings)
        {
            var layout = new WorkspaceEditorLayout(this, Loc.T("One-monitor workspace"), new Size(640, 695), new Size(500, 430), 43, 57);
            layout.Heading(Loc.T("1. Choose a monitor"));
            layout.Guide(Loc.T("The game and workspace sit side by side at the full height of one monitor."));
            layout.ExplainReplacement(settings, WorkspaceEditorLayout.Single);
            layout.Field(Loc.T("Layout"), enabled);
            layout.Field(Loc.T("Monitor"), DisplaySelector);
            layout.Heading(Loc.T("2. Set the game and workspace widths"));
            layout.Guide(Loc.T("Use the monitor overlay or enter widths below. The combined width includes the game and workspace."));
            var visual = new Button { Text = WorkspaceEditorLayout.SelectArea, AutoSize = true, Dock = DockStyle.Fill, MaximumSize = new Size(0, 38) };
            layout.Field(Loc.T("Pick an area"), visual);
            layout.Field(Loc.T("Combined width (px)"), OccupiedWidth);
            layout.Field(Loc.T("Workspace width (px)"), WorkspaceWidth);
            layout.Field(Loc.T("Anchor combined area to"), edge);
            layout.Field(Loc.T("Game side within area"), side);
            var review = layout.Heading(Loc.T("3. Review the layout"));
            var diagram = new WorkspacePlanPreview { Displays = displays };
            layout.AddWide(diagram);
            visual.Click += (s,e) => {
                if (DisplaySelector.SelectedIndex < 0) return;
                var monitor = displays[DisplaySelector.SelectedIndex].Bounds;
                try {
                    var selection = new PartialRegionSelection(monitor.Width, (int)OccupiedWidth.Value,
                        (int)WorkspaceWidth.Value, edge.SelectedIndex == 1, side.SelectedIndex == 1);
                    using (var overlay = new PartialRegionOverlay(monitor, selection)) {
                        if (overlay.ShowDialog(this) != DialogResult.OK) return;
                        OccupiedWidth.Value = selection.Width; WorkspaceWidth.Value = selection.WorkspaceWidth;
                        edge.SelectedIndex = selection.OccupiedRight ? 1 : 0;
                        side.SelectedIndex = selection.GameLeft ? 1 : 0;
                        enabled.Checked = true;
                    }
                } catch (ArgumentException ex) { MessageBox.Show(this, ex.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Information); }
            };
            edge.Items.AddRange(new object[] { Loc.T("Left"), Loc.T("Right") }); side.Items.AddRange(new object[] { Loc.T("Right"), Loc.T("Left") });
            edge.SelectedIndex = settings.ContainsKey("PartialEdge") && settings["PartialEdge"] == "RIGHT" ? 1 : 0;
            side.SelectedIndex = settings.ContainsKey("PartialGameSide") && settings["PartialGameSide"] == "LEFT" ? 1 : 0;
            enabled.Checked = true;
            for (int i = 0; i < displays.Count; i++) {
                DisplaySelector.Items.Add(CompanionUi.DisplayName(displays[i], i));
                if (settings.ContainsKey("PartialDisplayIdentity") && MonitorSelection.FindDisplay(displays,settings["PartialDisplayIdentity"],null)==i) DisplaySelector.SelectedIndex = i;
            }
            if (DisplaySelector.SelectedIndex < 0 && displays.Count > 0 && !settings.ContainsKey("PartialDisplayIdentity")) DisplaySelector.SelectedIndex = 0;
            int value;
            int defaultWidth = DisplaySelector.SelectedIndex < 0 ? 1440
                : Math.Max(1440, Math.Min(4080, displays[DisplaySelector.SelectedIndex].Bounds.Width - 320));
            OccupiedWidth.Value = settings.ContainsKey("PartialWidth") && int.TryParse(settings["PartialWidth"], out value)
                ? Math.Max(1, Math.Min(32768, value)) : defaultWidth;
            WorkspaceWidth.Value = settings.ContainsKey("PartialWorkspaceWidth") && int.TryParse(settings["PartialWorkspaceWidth"], out value)
                ? Math.Max(1, Math.Min(32768, value)) : 640;
            Func<Dictionary<string,string>> proposed=()=>{
                var result=new Dictionary<string,string>(settings);
                result[WorkspaceLayoutSettings.EnabledKey]="False";result["PartialSpanEnabled"]=enabled.Checked.ToString();result["SecondaryAreaEnabled"]="False";result["WorkspaceRegionsEnabled"]="False";
                if(!enabled.Checked)return result;
                if(DisplaySelector.SelectedIndex<0)throw new InvalidOperationException(Loc.T("Choose a connected display."));
                var display=displays[DisplaySelector.SelectedIndex];
                result["PartialDisplayIdentity"]=display.StableId;result["PartialMonitorWidth"]=display.Bounds.Width.ToString();result["PartialMonitorHeight"]=display.Bounds.Height.ToString();
                result["PartialWidth"]=OccupiedWidth.Value.ToString();result["PartialWorkspaceWidth"]=WorkspaceWidth.Value.ToString();
                result["PartialEdge"]=edge.SelectedIndex==0?"LEFT":"RIGHT";result["PartialGameSide"]=side.SelectedIndex==0?"RIGHT":"LEFT";
                result["MonitorIdentities"]=display.StableId;result["MonitorDevices"]=display.DeviceName;result["Monitors"]=display.Index.ToString();
                result["MainhandIdentity"]=display.StableId;result["MainhandDevice"]=display.DeviceName;result["DisplayIdentityVersion"]="2";result["AutoSpan"]="False";
                return result;
            };
            Action update = () =>
            {
                foreach (Control field in new Control[] { OccupiedWidth, WorkspaceWidth, edge, side })
                    field.Enabled = enabled.Checked;
                visual.Enabled = enabled.Checked && DisplaySelector.SelectedIndex >= 0;
                try
                {
                    if (!enabled.Checked)
                    {
                        WorkspaceEditorLayout.UpdateStatus(SavePlan, preview, diagram, null,
                            Loc.T("This layout is off. Save the plan, then review Span displays and Mainhand (game)."), true);
                        return;
                    }
                    var plan = MonitorSelection.CreatePlan(proposed(), displays);
                    string summary = string.Format(Loc.T("Game {0:N0} px wide. Workspace {1:N0} px wide."),
                        plan.MainhandBounds.Width, plan.WorkspaceBounds.Width);
                    WorkspaceEditorLayout.UpdateStatus(SavePlan, preview, diagram, plan, summary, true);
                }
                catch (Exception ex)
                {
                    WorkspaceEditorLayout.UpdateStatus(SavePlan, preview, diagram, null, WorkspaceEditorLayout.InvalidPlan + ex.Message, false);
                }
                finally { review.Visible = diagram.Plan != null; }
            };
            DisplaySelector.SelectedIndexChanged += (s,e) => update();
            OccupiedWidth.ValueChanged += (s,e) => update();
            WorkspaceWidth.ValueChanged += (s,e) => update();
            enabled.CheckedChanged += (s,e) => update();
            edge.SelectedIndexChanged += (s,e) => update();
            side.SelectedIndexChanged += (s,e) => update();
            SavePlan.Click += (s,e) =>
            {
                try
                {
                    var pending = proposed();
                    if (enabled.Checked) MonitorSelection.CreatePlan(pending, displays);
                    Settings = pending;
                    DialogResult = DialogResult.OK;
                    Close();
                }
                catch (Exception ex)
                {
                    WorkspaceEditorLayout.UpdateStatus(SavePlan, preview, diagram, null, WorkspaceEditorLayout.InvalidPlan + ex.Message, false);
                }
            };
            layout.Finish(SavePlan, preview);
            update();
        }
    }

    internal static class WindowInteropDiagnostics
    {
        internal static string StyleFailure(string action, int error)
        {
            string detail = string.Format(Loc.T("{0} (Windows error {1})."), action, error);
            if (error == 5)
                return detail + Loc.T(" Windows blocked cross-process window control. Close both programs and launch WoW and Offhand Companion at the same privilege level; avoid Run as administrator unless both must use it.");
            return detail + Loc.T(" Confirm WoW is using standard Windowed mode, then restart WoW and the Companion and retry.");
        }

        internal static string SpanReadback(Rectangle expected, Rectangle? actual, int readError,
            ClassicGraphicsRecovery.Observation observation)
        {
            string outer = actual.HasValue ? actual.Value.ToString() : Loc.T("unavailable");
            if (!actual.HasValue && readError != 0) outer += Loc.T(" (Windows error ") + readError + ")";
            string details = observation == null ? ""
                : "; client=" + observation.Client + "; region=" + observation.Region
                    + "; style=" + observation.Style.ToString("X8");
            return "span readback: outer=" + outer + details + "; expected=" + expected + ".";
        }

        internal static string FailedSpan(DateTime capturedUtc, MonitorSelection.Plan plan, string readback,
            string rollbackFailure)
        {
            var text = new StringBuilder();
            text.AppendLine("Most recent span bounds failure in this Companion session (" + capturedUtc.ToString("u") + ")");
            text.AppendLine("Attempted layout: " + (plan.IsCustom ? "custom workspace" : "standard display selection"));
            text.AppendLine("Requested Mainhand: " + plan.MainhandBounds);
            Rectangle[] visible = MonitorSelection.VisibleRectangles(plan);
            for (int i = 1; i < visible.Length; i++) text.AppendLine("Requested workspace " + i + ": " + visible[i]);
            text.AppendLine(readback);
            text.Append("Span rollback: " + (rollbackFailure ?? "completed."));
            return text.ToString();
        }
    }

    internal static class SpanDpiRetry
    {
        internal static bool Matches(Rectangle requested, ClassicGraphicsRecovery.Observation actual,
            uint beforeDpi, uint afterDpi)
        {
            if (beforeDpi == 0 || afterDpi == 0 || afterDpi == beforeDpi || actual == null || !actual.Usable
                || actual.Bounds.Location != requested.Location || actual.Client != actual.Bounds.Size
                || actual.Region != new Rectangle(Point.Empty, requested.Size)
                || (actual.Style & (NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME)) != 0)
                return false;
            // Windows can round the suggested dimensions and cap width at its
            // tracking limit. Require the height to match the measured DPI ratio
            // and the width to move toward the scaled request without passing it:
            // larger when WoW lands on a higher scale, smaller on a lower one.
            double ratio = (double)afterDpi / beforeDpi;
            bool width = afterDpi > beforeDpi
                ? actual.Bounds.Width > requested.Width && actual.Bounds.Width <= Math.Ceiling(requested.Width * ratio)
                : actual.Bounds.Width < requested.Width && actual.Bounds.Width >= Math.Floor(requested.Width * ratio);
            return width && Math.Abs(actual.Bounds.Height - requested.Height * ratio) <= 1;
        }

        // Every kind of span gets the one exact retry: manual and automatic, standard and
        // custom, Remote Desktop and graphics recovery. Only the graphics-recovery test
        // candidate leaves it out, so its VSync measurements stay unchanged.
        internal static bool Allowed(bool graphicsRecoveryTestBuild)
        {
            return !graphicsRecoveryTestBuild;
        }

        // The retry only runs when the session and the displays are still the ones the span was
        // planned for. A local span needs the same local displays; a Remote Desktop span needs
        // the same confirmed connection and displays.
        internal static bool SameSession(bool remote, RemoteDesktop.State now, bool sameRemoteConnection, bool sameDisplays)
        {
            if (remote) return now == RemoteDesktop.State.Active && sameRemoteConnection && sameDisplays;
            return now == RemoteDesktop.State.Local && sameDisplays;
        }

        internal static bool IsExact(Rectangle requested, ClassicGraphicsRecovery.Observation actual, int style)
        {
            return actual != null && actual.Usable && actual.Bounds == requested
                && actual.Client == requested.Size && actual.Style == style
                && actual.Region == new Rectangle(Point.Empty, requested.Size);
        }
    }

    internal static class WindowedModeGuard
    {
        internal static string FullscreenWindowedError { get { return Loc.T("WoW appears to be in Windowed (Fullscreen) mode. Switch Display Mode to Windowed in WoW's Graphics settings, close Options, and try Span WoW Now again."); } }

        internal static bool ShouldBlockFullscreenWindowed(bool wrathWindow, bool alreadySpanned,
            bool splitSingle, Rectangle oldBounds, Size oldClientSize, int oldStyle,
            Rectangle plannedBounds, Rectangle monitorBounds)
        {
            if (alreadySpanned || splitSingle || wrathWindow) return false;
            if (oldBounds == plannedBounds) return false;
            bool borderless = (oldStyle & (NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME)) == 0;
            return borderless && oldClientSize == oldBounds.Size && oldBounds == monitorBounds;
        }
    }

    // Pure decision logic for the captured graphics-reset signature.
    // A Companion-applied span establishes ownership; ordinary resizes do not.
    internal sealed class ClassicGraphicsRecovery
    {
        internal sealed class Observation
        {
            internal IntPtr Handle;
            internal Rectangle Bounds, Region;
            internal Size Client;
            internal int Style;
            internal bool Usable;
        }
        private readonly IntPtr handle;
        internal readonly Rectangle Span;
        private readonly Rectangle expectedRegion;
        private readonly Size originalClient;
        internal readonly string PlanKey;
        internal readonly bool RestoreToMainhand;
        private string pending;
        private DateTime since;
        internal bool Spent;
        internal bool Confirmed;
        internal bool Rearming, InFlight;
        internal string StopReason;
        private DateTime cooldownUntil, verificationDeadline;
        private readonly Queue<DateTime> attempts = new Queue<DateTime>();
        internal const int CooldownSeconds = 10, StableSeconds = 4, AttemptLimit = 3, WindowSeconds = 300;
        internal bool Armed { get { return Confirmed && !Spent && !Rearming && !InFlight; } }
        internal ClassicGraphicsRecovery(IntPtr handle, Rectangle span, Size originalClient, string planKey,
            bool restoreToMainhand = false, Rectangle? clipBounds = null)
        { this.handle = handle; Span = span; expectedRegion = clipBounds ?? new Rectangle(Point.Empty, span.Size); this.originalClient = originalClient; PlanKey = planKey; RestoreToMainhand = restoreToMainhand; }
        internal static bool IsClassicClient(string wowDir)
        {
            if (string.IsNullOrEmpty(wowDir)) return false;
            string leaf = Path.GetFileName(wowDir.TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar));
            return string.Equals(leaf, "_anniversary_", StringComparison.OrdinalIgnoreCase)
                || string.Equals(leaf, "_classic_era_", StringComparison.OrdinalIgnoreCase);
        }
        internal static bool IsProductionClient(string wowDir)
        {
            // Prior live acceptance covers Anniversary and Retail only. Normal
            // spanning remains available for clients without recovery acceptance.
            if (string.IsNullOrEmpty(wowDir)) return false;
            string leaf = Path.GetFileName(wowDir.TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar));
            return string.Equals(leaf, "_anniversary_", StringComparison.OrdinalIgnoreCase)
                || string.Equals(leaf, "_retail_", StringComparison.OrdinalIgnoreCase);
        }
        internal enum ClientScope { Classic, Retail, Forever }
        internal static bool IsSupportedClient(string wowDir, bool retailTest)
        { return IsSupportedClient(wowDir, retailTest ? ClientScope.Retail : ClientScope.Classic); }
        internal static bool IsSupportedClient(string wowDir, ClientScope scope)
        {
            if (scope == ClientScope.Classic) return IsClassicClient(wowDir);
            if (string.IsNullOrEmpty(wowDir)) return false;
            string leaf = Path.GetFileName(wowDir.TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar));
            if (scope == ClientScope.Retail) return string.Equals(leaf, "_retail_", StringComparison.OrdinalIgnoreCase);
            if (scope == ClientScope.Forever) return string.Equals(leaf, "_forever_", StringComparison.OrdinalIgnoreCase);
            return false;
        }
        internal bool Owns(IntPtr currentHandle, string planKey)
        { return handle == currentHandle && string.Equals(PlanKey, planKey, StringComparison.Ordinal); }
        internal bool MatchesStrandedReset(Observation current)
        { return RestoreToMainhand && StandardRespanCheck.MatchesReset(current, handle, Span, originalClient, expectedRegion); }
        internal void CompleteAttempt(bool succeeded, DateTime now)
        {
            if (Spent || !InFlight) return;
            InFlight = false;
            pending = null;
            if (!succeeded) { Spent = true; StopReason = "recovery failed"; return; }
            Rearming = true;
            cooldownUntil = now.AddSeconds(CooldownSeconds);
            verificationDeadline = now.AddSeconds(20);
        }
        internal bool Observe(Observation current, string planKey, DateTime now, bool monitoring)
        {
            if (Spent) return false;
            if (!monitoring || current == null || !Owns(current.Handle, planKey))
            { Spent = true; StopReason = "ownership changed"; return false; }
            if (InFlight) return false;
            if (!current.Usable)
            {
                pending = null;
                if (Rearming && now >= verificationDeadline) { Spent = true; StopReason = "stability check failed"; }
                return false;
            }
            bool healthy = current.Bounds == Span && current.Client == Span.Size
                && current.Region == expectedRegion
                && (current.Style & (NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME)) == 0;
            if (Rearming)
            {
                if (now > verificationDeadline)
                { Spent = true; StopReason = "stability check failed"; return false; }
                // Recovery success must survive native asynchronous updates.
                // Never issue another resize during this verification/cooldown.
                if (!healthy) pending = null;
                else
                {
                    if (pending != "healthy") { pending = "healthy"; since = now; }
                    if ((now - since).TotalSeconds >= StableSeconds && now >= cooldownUntil)
                    { Rearming = false; pending = null; return false; }
                }
                if (now >= verificationDeadline) { Spent = true; StopReason = "stability check failed"; }
                return false;
            }
            if (healthy && Confirmed) { pending = null; return false; }
            string signature = current.Bounds.ToString() + current.Client.ToString() + current.Style
                + current.Region.ToString();
            if (pending != signature) { pending = signature; since = now; return false; }
            if ((now - since).TotalSeconds < 2) return false;
            if (!Confirmed)
            {
                if (healthy) { Confirmed = true; pending = null; }
                else { Spent = true; StopReason = "initial span unstable"; }
                return false;
            }
            bool reset = originalClient.Width > 0 && originalClient.Height > 0
                && originalClient != Span.Size
                && (current.Client == originalClient || current.Bounds.Size == originalClient)
                && (current.Style & NativeMethods.WS_THICKFRAME) != 0
                && current.Region == expectedRegion;
            if (!reset || (RestoreToMainhand && !MatchesStrandedReset(current)))
            { Spent = true; StopReason = "unrecognized window change"; return false; }
            while (attempts.Count > 0 && (now - attempts.Peek()).TotalSeconds >= WindowSeconds) attempts.Dequeue();
            if (attempts.Count >= AttemptLimit) { Spent = true; StopReason = "attempt limit"; return false; }
            attempts.Enqueue(now);
            InFlight = true;
            pending = null;
            return true;
        }
    }

    internal sealed class SpanStability
    {
        private long? since;
        internal bool Observe(long elapsed, bool visible, ClassicGraphicsRecovery.Observation window,
            Rectangle expected, bool clipMatches)
        {
            if (!visible || window == null || !window.Usable || window.Bounds != expected
                || window.Client != expected.Size || !clipMatches
                || (window.Style & (NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME)) != 0)
            {
                since = null;
                return false;
            }
            if (!since.HasValue) since = elapsed;
            return elapsed - since.Value >= 2000;
        }
    }

    internal static class StandardRespanCheck
    {
        internal const int SettleMilliseconds = 8000;

        internal static bool Waiting(bool exactReset, bool canRestore, long elapsedMilliseconds)
        {
            return (!exactReset || !canRestore) && elapsedMilliseconds < SettleMilliseconds;
        }

        internal static string SelectedColorModes(MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays)
        {
            string failure;
            var states = DisplayColor.Read(out failure);
            var modes = new List<string>();
            foreach (int index in plan.Indices)
            {
                var color = DisplayColor.Lookup(states, displays[index].DeviceName, failure);
                if (color.Active == DisplayColor.Mode.Unknown) return null;
                modes.Add(color.Active.ToString());
            }
            return string.Join(",", modes.ToArray());
        }

        internal static bool ShouldWatch(bool manual, bool remote, bool trial, bool forever,
            MonitorSelection.Plan plan, Size previousClient)
        {
            return manual && !remote && !trial && forever && !plan.IsCustom && !plan.SplitSingle
                && previousClient.Width > 0 && previousClient.Height > 0 && previousClient != plan.Bounds.Size;
        }

        internal static bool MatchesReset(ClassicGraphicsRecovery.Observation current, IntPtr handle,
            Rectangle span, Size restoredClient, Rectangle? clipBounds = null)
        {
            return current != null && current.Usable && current.Handle == handle
                && restoredClient.Width > 0 && restoredClient.Height > 0 && restoredClient != span.Size
                && current.Bounds.Location == span.Location
                && (current.Client == restoredClient || current.Bounds.Size == restoredClient)
                && (current.Style & NativeMethods.WS_THICKFRAME) != 0
                && current.Region == (clipBounds ?? new Rectangle(Point.Empty, span.Size));
        }
    }

    internal static class RenderResizeHandshake
    {
        internal static bool Allowed(bool classicGraphicsCandidate)
        {
#if GRAININESS_TEST
            return !classicGraphicsCandidate;
#else
            // The resize comparison has conflicting live evidence. Keep it
            // exclusive to the explicit graininess experiment until accepted.
            return false;
#endif
        }
        internal static Rectangle IntermediateBounds(Rectangle target)
        {
            // Keep the origin and width stable so mixed-width/negative-origin
            // monitor regions do not shift. A one-pixel height change is enough
            // to produce a second ordinary WM_SIZE through SetWindowPos after
            // the borderless style has settled. The exact target is restored
            // immediately afterward.
            if (target.Height > 1)
                return new Rectangle(target.X, target.Y, target.Width, target.Height - 1);
            if (target.Width > 1)
                return new Rectangle(target.X, target.Y, target.Width - 1, target.Height);
            return target;
        }
    }

    internal sealed class AddonInstallCheck
    {
        internal bool Installed;
        internal string AddonDir;
        internal string ExpectedAddonDir;
        internal string ReleaseTag;
        internal string Version;
        internal int? CompanionProtocol;
        internal string MinimumCompanionVersion;
        internal string Reason;
        internal string SetupHint;
    }

    internal static class AddonInstallation
    {
        internal const int SupportedCompanionProtocol = 1;
        internal const string LegacyCompanionVersion = "2.1.2";
        private static readonly string[] ManifestNames = new string[] {
            "Offhand.toc", "Offhand_Mainline.toc", "Offhand_Vanilla.toc",
            "Offhand_Classic.toc", "Offhand_Forever.toc", "Offhand_Wrath335a.toc"
        };

        private static string ChildDirectory(string parent, string wanted)
        {
            if (string.IsNullOrEmpty(parent) || !Directory.Exists(parent)) return null;
            string exact = Path.Combine(parent, wanted);
            if (Directory.Exists(exact)) return exact;
            try
            {
                foreach (string child in Directory.GetDirectories(parent))
                    if (string.Equals(Path.GetFileName(child), wanted, StringComparison.OrdinalIgnoreCase))
                        return child;
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            return null;
        }

        private static bool HasManifest(string addonDir)
        {
            if (string.IsNullOrEmpty(addonDir) || !Directory.Exists(addonDir)) return false;
            try
            {
                var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (string file in Directory.GetFiles(addonDir, "*.toc", SearchOption.TopDirectoryOnly))
                    names.Add(Path.GetFileName(file));
                foreach (string manifest in ManifestNames)
                    if (names.Contains(manifest)) return true;
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            return false;
        }

        private static string ReadManifestMetadata(string path, string key)
        {
            string prefix = "## " + key + ":";
            try
            {
                foreach (string line in File.ReadLines(path))
                {
                    if (line.StartsWith(prefix, StringComparison.OrdinalIgnoreCase))
                        return line.Substring(prefix.Length).Trim();
                }
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            return null;
        }

        private static string ReadMetadata(string addonDir, string key)
        {
            if (string.IsNullOrEmpty(addonDir)) return null;
            foreach (string manifest in ManifestNames)
            {
                string path = Path.Combine(addonDir, manifest);
                if (!File.Exists(path)) continue;
                string value = ReadManifestMetadata(path, key);
                if (value != null) return value;
            }
            return null;
        }

        private static CompanionReleaseVersion CurrentCompanionVersion()
        {
            var informational = (AssemblyInformationalVersionAttribute)Attribute.GetCustomAttribute(
                Assembly.GetExecutingAssembly(), typeof(AssemblyInformationalVersionAttribute));
            CompanionReleaseVersion version;
            return informational != null
                && CompanionReleaseVersion.TryParse(informational.InformationalVersion, out version)
                ? version : null;
        }

        internal static bool SupportsTopologySchema(string wowDir,int schema)
        {
            var install=Inspect(wowDir);
            if(!install.Installed)return false;
            if(schema==1)return true;
            string value=ReadMetadata(install.AddonDir,"X-Offhand-Topology-Schemas");
            foreach(string token in (value??"").Split(',')) {
                int supported;if(int.TryParse(token.Trim(),out supported)&&supported==schema)return true;
            }
            return false;
        }

        // Addons that predate four-monitor support declare nothing and accept
        // at most two workspace regions.
        internal static int SupportedWorkspaceCount(string wowDir)
        {
            var install = Inspect(wowDir);
            if (!install.Installed) return 0;
            // A partial addon update can leave different client manifests in
            // the same folder. Use the lowest declared capability.
            int supported = WorkspaceLayoutPlanner.MaximumWorkspaces;
            foreach (string manifest in ManifestNames)
            {
                string path = Path.Combine(install.AddonDir, manifest);
                if (!File.Exists(path)) continue;
                int count;
                string value = ReadManifestMetadata(path, "X-Offhand-Max-Workspaces");
                supported = Math.Min(supported, int.TryParse(value, out count) && count > 0 ? count : 2);
            }
            return supported;
        }

        private static string FindVersionedOffhandFolder(string addOnsDir)
        {
            if (string.IsNullOrEmpty(addOnsDir) || !Directory.Exists(addOnsDir)) return null;
            try
            {
                foreach (string child in Directory.GetDirectories(addOnsDir))
                {
                    string name = Path.GetFileName(child);
                    if (name.StartsWith("Offhand", StringComparison.OrdinalIgnoreCase)
                        && !name.Equals("Offhand", StringComparison.OrdinalIgnoreCase)
                        && HasManifest(child)) return child;
                }
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            return null;
        }

        private static string FindSiblingClientInstall(string wowDir)
        {
            DirectoryInfo current;
            try { current = new DirectoryInfo(wowDir); }
            catch { return null; }
            DirectoryInfo productRoot = current.Parent;
            if (productRoot == null || !productRoot.Exists) return null;
            try
            {
                foreach (DirectoryInfo sibling in productRoot.GetDirectories())
                {
                    if (sibling.FullName.Equals(current.FullName, StringComparison.OrdinalIgnoreCase)) continue;
                    string candidate = Path.Combine(sibling.FullName, "Interface", "AddOns", "Offhand");
                    if (HasManifest(candidate)) return candidate;
                }
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            return null;
        }

        internal static AddonInstallCheck Inspect(string wowDir)
        {
            var result = new AddonInstallCheck {
                Installed = false,
                Reason = Loc.T("The running WoW client's addon directory could not be determined."),
                SetupHint = Loc.T("Install Offhand for the running WoW client.")
            };
            string interfaceDir = ChildDirectory(wowDir, "Interface");
            string addOnsDir = ChildDirectory(interfaceDir, "AddOns");
            string addonDir = ChildDirectory(addOnsDir, "Offhand");
            result.AddonDir = addonDir;
            result.ExpectedAddonDir = string.IsNullOrEmpty(wowDir) ? null
                : Path.Combine(wowDir, "Interface", "AddOns", "Offhand");
            if (HasManifest(addonDir))
            {
                result.ReleaseTag = ReadMetadata(addonDir, "X-Offhand-Release");
                result.Version = ReadMetadata(addonDir, "Version");
                string protocolText = ReadMetadata(addonDir, "X-Offhand-Companion-Protocol");
                string legacyVersion = ReadMetadata(addonDir, "X-Offhand-Companion-Version");
                result.MinimumCompanionVersion = ReadMetadata(addonDir, "X-Offhand-Companion-Min-Version");
                int protocol;
                if (int.TryParse(protocolText, out protocol)) result.CompanionProtocol = protocol;
                else if (string.IsNullOrWhiteSpace(protocolText)
                    && string.Equals(legacyVersion, LegacyCompanionVersion, StringComparison.OrdinalIgnoreCase))
                    result.CompanionProtocol = SupportedCompanionProtocol;

                if (!result.CompanionProtocol.HasValue)
                {
                    result.SetupHint = Loc.T("Update the Offhand addon for this client.");
                    result.Reason = Loc.T("Offhand is installed at ") + addonDir
                        + Loc.T(", but it does not declare a supported Companion protocol.");
                    return result;
                }
                if (result.CompanionProtocol.Value != SupportedCompanionProtocol)
                {
                    result.SetupHint = Loc.T("Use a Companion version compatible with this Offhand addon.");
                    result.Reason = Loc.T("Offhand is installed at ") + addonDir + Loc.T(" and uses Companion protocol ")
                        + result.CompanionProtocol.Value + Loc.T(", but this Companion supports protocol ")
                        + SupportedCompanionProtocol + ".";
                    return result;
                }
                if (!string.IsNullOrWhiteSpace(result.MinimumCompanionVersion))
                {
                    CompanionReleaseVersion required;
                    CompanionReleaseVersion current = CurrentCompanionVersion();
                    if (!CompanionReleaseVersion.TryParse(result.MinimumCompanionVersion, out required))
                    {
                        result.SetupHint = Loc.T("Reinstall Offhand for this client and check again.");
                        result.Reason = Loc.T("Offhand is installed at ") + addonDir
                            + Loc.T(", but its minimum Companion version is malformed: ")
                            + result.MinimumCompanionVersion + ".";
                        return result;
                    }
                    if (current == null || current.CompareTo(required) < 0)
                    {
                        result.SetupHint = Loc.T("Update Companion to ") + required.Display + Loc.T(" or newer.");
                        result.Reason = "Offhand " + (result.ReleaseTag ?? Loc.T("addon"))
                            + Loc.T(" requires Companion ") + required.Display + Loc.T(" or newer.");
                        return result;
                    }
                }
                else if (!string.Equals(legacyVersion, LegacyCompanionVersion, StringComparison.OrdinalIgnoreCase))
                {
                    result.SetupHint = Loc.T("Update the Offhand addon for this client.");
                    result.Reason = Loc.T("Offhand is installed at ") + addonDir
                        + Loc.T(", but it does not declare a minimum or legacy-compatible Companion version.");
                    return result;
                }
                result.Installed = true;
                result.Reason = Loc.T("Verified ") + (result.ReleaseTag ?? "Offhand") + Loc.T(" at ") + addonDir
                    + Loc.T(" (Companion protocol ") + result.CompanionProtocol.Value + Loc.T("). Confirm it is enabled in WoW.");
                return result;
            }

            string nested = ChildDirectory(addonDir, "Offhand");
            if (HasManifest(nested))
            {
                result.SetupHint = Loc.T("Move the inner Offhand folder directly into Interface\\AddOns.");
                result.Reason = Loc.T("Nested install found: move the inner Offhand folder directly into Interface\\AddOns.");
                return result;
            }
            if (!string.IsNullOrEmpty(addonDir))
            {
                result.SetupHint = Loc.T("Reinstall Offhand. Its addon files belong directly inside the Offhand folder.");
                result.Reason = Loc.T("Offhand folder found, but no supported Offhand TOC is at its top level: ")
                    + addonDir;
                return result;
            }

            string versioned = FindVersionedOffhandFolder(addOnsDir);
            if (!string.IsNullOrEmpty(versioned))
            {
                result.SetupHint = Loc.T("Install the addon in Interface\\AddOns\\Offhand.");
                result.Reason = Loc.T("Offhand files were found in a differently named folder: ") + versioned
                    + Loc.T(". Install the addon as ") + result.ExpectedAddonDir + ".";
                return result;
            }

            string sibling = FindSiblingClientInstall(wowDir);
            if (!string.IsNullOrEmpty(sibling))
            {
                result.Reason = Loc.T("Offhand is installed for a different WoW client at ") + sibling
                    + Loc.T(". The running client expects: ") + result.ExpectedAddonDir;
                return result;
            }

            result.Reason = Loc.T("Offhand was not found for the running WoW client. Expected: ")
                + result.ExpectedAddonDir;
            return result;
        }
    }

    // This file is an observation for the next UI load. It never selects a layout.
    internal sealed class WindowCoverageBridge
    {
        internal const string Marker = "-- Offhand Companion window coverage (schema 1).";
        private const string Empty = Marker + "\r\nOffhandCompanionWindowCoverage = nil\r\n";
        private readonly string writer = Guid.NewGuid().ToString("N");
        private string previousPath, previousGeometry, previousRecord;
        private long previousTime;
        private bool stopped, testingSpan;

        internal static string Geometry(Rectangle client, IList<MonitorSelection.Display> displays)
        {
            if (client.Width <= 0 || client.Height <= 0 || displays == null || displays.Count == 0) return null;
            var result = new StringBuilder();
            result.AppendFormat(CultureInfo.InvariantCulture, "width={0},height={1},displays={{", client.Width, client.Height);
            foreach (var display in displays)
            {
                Rectangle monitor = display.Bounds;
                if (monitor.Width <= 0 || monitor.Height <= 0) return null;
                result.AppendFormat(CultureInfo.InvariantCulture, "{{x={0},y={1},width={2},height={3}}},",
                    monitor.Left - client.Left, client.Bottom - monitor.Bottom, monitor.Width, monitor.Height);
            }
            return result.Append("}").ToString();
        }

        internal static string ReadGeometry(IntPtr window, IList<MonitorSelection.Display> displays)
        {
            NativeMethods.RECT client;
            if (window == IntPtr.Zero || NativeMethods.IsIconic(window)
                || !NativeMethods.IsWindowVisible(window) || !NativeMethods.GetClientRect(window, out client)) return null;
            var origin = new Point(client.Left, client.Top);
            var end = new Point(client.Right, client.Bottom);
            if (!NativeMethods.ClientToScreen(window, ref origin) || !NativeMethods.ClientToScreen(window, ref end)
                || end.X - origin.X != client.Width || end.Y - origin.Y != client.Height) return null;
            return Geometry(Rectangle.FromLTRB(origin.X, origin.Y, end.X, end.Y), displays);
        }

        // Never create a file in an older addon. Its marked placeholder is the opt-in.
        private static bool Replace(string target, string contents, string expected = null)
        {
            if (!File.Exists(target)) return false;
            string temporary = target + "." + Guid.NewGuid().ToString("N") + ".tmp";
            try
            {
                File.WriteAllText(temporary, contents, new UTF8Encoding(false));
                using (var reader = File.OpenText(target))
                {
                    // A newer writer or an addon update owns any replacement file.
                    if (expected != null)
                    {
                        if (reader.ReadToEnd() != expected) return false;
                    }
                    else if (reader.ReadLine() != Marker) return false;
                }
                File.Replace(temporary, target, null);
                return true;
            }
            catch (IOException) { return false; }
            catch (UnauthorizedAccessException) { return false; }
            finally
            {
                try { if (File.Exists(temporary)) File.Delete(temporary); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
        }

        private void Withdraw()
        {
            if (previousRecord != null)
                Replace(previousPath, Empty, previousRecord);
        }

        internal void Stop()
        {
            stopped = true;
            // A shutdown path may run more than once. Keep the last record so a
            // transient sharing conflict on the first attempt can be retried.
            Withdraw();
        }

        internal bool BeginSpanTest()
        {
            if (stopped || testingSpan) return false;
            // The next UI load must not use the prior manual measurement while
            // the trial window is on screen. Withdraw only this writer's record.
            if (previousRecord != null && !Replace(previousPath, Empty, previousRecord))
            {
                try { if (File.ReadAllText(previousPath) == previousRecord) return false; }
                catch (FileNotFoundException) { }
                catch (DirectoryNotFoundException) { }
                catch (IOException) { return false; }
                catch (UnauthorizedAccessException) { return false; }
            }
            previousRecord = previousGeometry = null;
            previousTime = 0;
            testingSpan = true;
            return true;
        }

        internal void EndSpanTest()
        {
            // Normal polling remeasures the selected client after Keep or Undo;
            // the saved rectangle could be stale if displays changed mid-test.
            testingSpan = false;
        }

        internal void Update(string wowDir, string geometry, long observedAt)
        {
            if (stopped || testingSpan) return;
            string target = string.IsNullOrEmpty(wowDir) ? null :
                Path.Combine(wowDir, "Interface", "AddOns", "Offhand", "Core", "CompanionWindowCoverage.lua");
            if (!string.Equals(target, previousPath, StringComparison.OrdinalIgnoreCase))
            {
                Withdraw();
                previousPath = target;
                previousGeometry = null;
                previousRecord = null;
                previousTime = 0;
            }
            if (target == null) return;
            // A short heartbeat lets a fresh UI load distinguish a current measurement
            // from a file left behind by a stopped Companion or another game session.
            if (previousTime > 0 && observedAt >= previousTime && observedAt - previousTime < 15
                && string.Equals(previousGeometry, geometry, StringComparison.Ordinal)) return;
            if (geometry == null && previousRecord == null) return;
            string record = geometry == null ? Empty : Marker + "\r\nOffhandCompanionWindowCoverage = {schema=1,observedAt="
                + observedAt.ToString(CultureInfo.InvariantCulture) + "," + geometry + "}\r\n-- Writer " + writer + "\r\n";
            if (Replace(target, record, geometry == null ? previousRecord : null))
            {
                previousGeometry = geometry;
                previousTime = observedAt;
                previousRecord = geometry == null ? null : record;
            }
        }
    }

    internal sealed class CoAWindowPublisher
    {
        private string first, second, identity, token;
        private long serial;

        private readonly object gate = new object();
        private string armedToken;
        private IntPtr lastReadWindow;
        private bool lastReadRestored;
        private readonly Stopwatch lastRead = new Stopwatch();

        internal bool ReadBeforeReset(IntPtr window, bool restored)
        {
            lock (gate) return window == lastReadWindow && restored == lastReadRestored
                && lastRead.IsRunning && lastRead.Elapsed < TimeSpan.FromSeconds(45);
        }


        // Only opened on Offhand's own static TOC marker. Windows signals a file
        // lease break when the client reaches it, between the two Lua samples.
        [StructLayout(LayoutKind.Sequential)]
        private struct FileRequest
        {
            internal IntPtr status, bytes;
            internal uint offset, offsetHigh;
            internal IntPtr ready;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern Microsoft.Win32.SafeHandles.SafeFileHandle CreateFileW(
            string path, uint access, uint sharing, IntPtr security, uint disposition, uint flags, IntPtr template);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool DeviceIoControl(Microsoft.Win32.SafeHandles.SafeFileHandle file,
            uint code, IntPtr input, uint inputSize, IntPtr output, uint outputSize, out uint bytes, IntPtr request);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool CancelIoEx(Microsoft.Win32.SafeHandles.SafeFileHandle file, IntPtr request);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetOverlappedResult(Microsoft.Win32.SafeHandles.SafeFileHandle file,
            IntPtr request, out uint bytes, bool wait);

        private bool ReadNextMarker(string expected, string core, WoWClientWindow selected, string root, MonitorSelection.Plan plan, Rectangle? restoredBounds, bool graphicsOwner)
        {
            using (var file = CreateFileW(Path.Combine(core, "CoAWindowRequest.lua"),
                0x80000000, 7, IntPtr.Zero, 3, 0x40000000, IntPtr.Zero))
            using (var ready = new ManualResetEvent(false))
            {
                if (file.IsInvalid) return false;
                var request = new FileRequest { ready = ready.SafeWaitHandle.DangerousGetHandle() };
                IntPtr address = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(FileRequest)));
                bool pending = false;
                uint bytes;
                try
                {
                    Marshal.StructureToPtr(request, address, false);
                    // FSCTL_REQUEST_OPLOCK_LEVEL_1 is pending until another
                    // opener needs the marker. Closing this handle releases it.
                    if (DeviceIoControl(file, 0x00090000, IntPtr.Zero, 0, IntPtr.Zero, 0, out bytes, address)
                        || Marshal.GetLastWin32Error() != 997) return false;
                    pending = true;
                    while (!ready.WaitOne(200))
                        lock (gate) { if (token != expected) return false; }
                    if (!GetOverlappedResult(file, address, out bytes, false)) return false;
                    pending = false;
                    lock (gate)
                    {
                        if (token != expected) return false;
                        using (Process current = Process.GetProcessById(selected.Pid))
                            ObserveLocked(current, selected, root, plan, restoredBounds, graphicsOwner, true);
                        return token == expected;
                    }
                }
                finally
                {
                    if (pending)
                    {
                        CancelIoEx(file, address);
                        GetOverlappedResult(file, address, out bytes, true);
                    }
                    Marshal.FreeHGlobal(address);
                }
            }
        }

        private void WatchAddonRead(string expected, string core, WoWClientWindow selected, string root, MonitorSelection.Plan plan, Rectangle? restoredBounds, bool graphicsOwner)
        {
            try
            {
                // An indexer or another read by WoW can consume the lease before the
                // TOC reaches the marker. Re-arm after delivery without waiting for
                // the next dashboard poll. The released reader may still hold its
                // file open briefly, so retry acquisition for a bounded interval.
                int retries = 0;
                for (;;)
                {
                    lock (gate) { if (token != expected) return; }
                    if (ReadNextMarker(expected, core, selected, root, plan, restoredBounds, graphicsOwner))
                    {
                        retries = 0;
                        continue;
                    }
                    if (++retries >= 10) return;
                    Thread.Sleep(20);
                }
            }
            catch (ArgumentException) { } // Selected client exited.
            finally
            {
                lock (gate) { if (armedToken == expected) armedToken = null; }
            }
        }

        private static void Replace(string path, string text)
        {
            string temp = path + ".tmp";
            File.WriteAllText(temp, text, new UTF8Encoding(false));
            File.Replace(temp, path, null);
        }

        internal void Clear()
        {
            lock (gate) ClearLocked();
        }

        private void ClearLocked()
        {
            token = identity = null;
            if (second == null) return;
            try
            {
                if (File.Exists(second)) Replace(second, "OffhandCoAWindowConfirm = nil\r\n");
                if (File.Exists(first)) Replace(first, "OffhandCoAWindow = nil\r\n");
                first = second = null;
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }

        internal void Observe(Process process, WoWClientWindow selected, string root, MonitorSelection.Plan plan, Rectangle? restoredBounds = null, bool graphicsOwner = false)
        {
            lock (gate) ObserveLocked(process, selected, root, plan, restoredBounds, graphicsOwner, false);
        }

        // The two samples identify a reload only when a single client can read the marker.
        private static bool HasExclusiveWrathInstall(Process selected, string root)
        {
            foreach (string name in new[] { "Wow", "Ascension" })
            {
                Process[] candidates = Process.GetProcessesByName(name);
                try
                {
                    foreach (Process candidate in candidates)
                    {
                        if (candidate.Id == selected.Id) continue;
                        if (string.Equals(name, "Ascension", StringComparison.OrdinalIgnoreCase)
                            && string.Equals(selected.ProcessName, name, StringComparison.OrdinalIgnoreCase)) return false;
                        string path = ProcessPathResolver.Get(candidate);
                        if (string.IsNullOrEmpty(path) || string.Equals(Path.GetDirectoryName(path), root,
                            StringComparison.OrdinalIgnoreCase)) return false;
                    }
                }
                finally { foreach (Process candidate in candidates) candidate.Dispose(); }
            }
            return true;
        }

        private void ObserveLocked(Process process, WoWClientWindow selected, string root, MonitorSelection.Plan plan, Rectangle? restoredBounds, bool graphicsOwner, bool readRequest)
        {
            if (plan == null || plan.SplitSingle || selected == null || !selected.WrathWindow || selected.Handle == IntPtr.Zero)
            { ClearLocked(); return; }
            IntPtr handle = selected.Handle;
            try
            {
                if (selected.Pid != process.Id || selected.StartedUtcTicks != process.StartTime.ToUniversalTime().Ticks
                    || !HasExclusiveWrathInstall(process, root)) { ClearLocked(); return; }
                string addons = Path.Combine(root, "Interface", "AddOns");
                string core = Path.Combine(addons, "Offhand", "Core");
                string a = Path.Combine(core, "CoAWindow.lua");
                string b = Path.Combine(core, "CoAWindowConfirm.lua");
                if (!File.Exists(a) || !File.Exists(b)) { ClearLocked(); return; }
                NativeMethods.RECT outer, client;
                Rectangle expectedBounds = restoredBounds ?? plan.Bounds;
                uint owner;
                if (NativeMethods.GetWindowThreadProcessId(handle, out owner) == 0 || owner != process.Id
                    || NativeMethods.IsIconic(handle)
                    || !NativeMethods.GetWindowRect(handle, out outer) || !NativeMethods.GetClientRect(handle, out client)
                    || outer.Left != expectedBounds.Left || outer.Top != expectedBounds.Top
                    || outer.Width != expectedBounds.Width || outer.Height != expectedBounds.Height
                    || (!restoredBounds.HasValue && (client.Width != outer.Width || client.Height != outer.Height)))
                { ClearLocked(); return; }
                Match stamp = Regex.Match(File.ReadAllText(Path.Combine(core, "CompanionTopology.lua")),
                    "schema = " + plan.TopologySchema + ", generatedAt = \"([0-9T:.Z-]+)\"");
                if (!stamp.Success) { ClearLocked(); return; }
                string layout = stamp.Groups[1].Value;
                // A standard CoA span already matches the native canvas. Older QA9
                // addons treat "spanned" as a request to restart graphics. Keep
                // Restore available for settings still owned by a prior QA9 span.
                bool ascension = string.Equals(selected.ProcessName, "Ascension", StringComparison.OrdinalIgnoreCase);
                if (!ascension || (!restoredBounds.HasValue && CoACanvas.Applies(selected.WrathWindow, plan))) graphicsOwner = false;
                string key = a + "|" + process.Id + "|" + process.StartTime.ToUniversalTime().Ticks + "|" + handle + "|" + layout + "|" + restoredBounds + "|" + graphicsOwner;
                if (identity != key)
                {
                    ClearLocked();
                    identity = key;
                    token = Guid.NewGuid().ToString("N");
                    first = a; second = b; serial = 0;
                }
                bool responding = armedToken == token;
                if (responding && !readRequest) return;
                string mode = restoredBounds.HasValue ? (ascension ? "restored" : "window-restored")
                    : (graphicsOwner ? "spanned" : "observed");
                string sample = string.Format(CultureInfo.InvariantCulture,
                    "OffhandCoAWindow = {{ token = \"{0}\", serial = {1}, layout = \"{2}\", width = {3}, height = {4}, displayMode = \"{5}\" }}\r\n",
                    token, ++serial, layout, client.Width, client.Height, mode);
                // A stopped writer must always leave confirmation <= the first sample.
                Replace(first, sample);
                Replace(second, sample.Replace("OffhandCoAWindow =", "OffhandCoAWindowConfirm ="));
                if (readRequest && graphicsOwner)
                {
                    lastReadWindow = handle;
                    lastReadRestored = restoredBounds.HasValue;
                    lastRead.Restart();
                }
                if (!responding)
                {
                    string expected = armedToken = token;
                    ThreadPool.QueueUserWorkItem(delegate { WatchAddonRead(expected, core, selected, root, plan, restoredBounds, graphicsOwner); });
                }
            }
            catch (IOException) { ClearLocked(); }
            catch (UnauthorizedAccessException) { ClearLocked(); }
            catch (InvalidOperationException) { ClearLocked(); }
            catch (System.ComponentModel.Win32Exception) { ClearLocked(); }
        }
    }

    internal static class CompanionTopologyBridge
    {
        private static string LuaString(string value)
        {
            return "\"" + (value ?? "").Replace("\\", "\\\\").Replace("\"", "\\\"") + "\"";
        }

        private static string RectLua(Rectangle rect, Rectangle union)
        {
            int left = rect.Left - union.Left;
            int bottom = union.Bottom - rect.Bottom;
            return string.Format("{{ x = {0}, y = {1}, width = {2}, height = {3} }}", left, bottom, rect.Width, rect.Height);
        }

        private static string CurrentVersion()
        {
            return (Assembly.GetExecutingAssembly().GetCustomAttribute<AssemblyInformationalVersionAttribute>()
                ?? new AssemblyInformationalVersionAttribute(CompanionForm.BaseVersion))
                .InformationalVersion;
        }

        private static string ProfileFields(MonitorSelection.Plan plan)
        {
            return "workspaceProfileID = "+(plan.WorkspaceProfileID!=null?LuaString(plan.WorkspaceProfileID):"nil")
                +", workspaceProfileName = "+(plan.WorkspaceProfileID!=null?LuaString(plan.WorkspaceProfileName):"nil");
        }

        private static string WorkspaceFields(MonitorSelection.Plan plan,IList<MonitorSelection.Display> displays)
        {
            string primary="workspace = "+RectLua(plan.WorkspaceBounds,plan.Bounds);
            if(!plan.MultiRegion)return primary;
            var result=new StringBuilder(primary+",\r\n  primaryWorkspace = "+LuaString(plan.PrimaryWorkspaceId)+",\r\n  workspaces = {\r\n");
            foreach(var r in plan.Workspaces) {
                string rectangle=RectLua(r.Bounds,plan.Bounds);
                result.Append("    { id = "+LuaString(r.Id)+", device = "+LuaString(displays[r.DisplayIndex].DeviceName)+", "+rectangle.Substring(2)+",\r\n");
            }
            result.Append("  }");return result.ToString();
        }

        private static string DisplayFields(MonitorSelection.Plan plan,IList<MonitorSelection.Display> displays)
        {
            if(!plan.FlexibleLayout)return "";
            var result=new StringBuilder("coordinateSpace = \"BOTTOM_LEFT_PHYSICAL\",\r\n  displays = {\r\n");
            foreach(int index in plan.Indices) {
                string rectangle=RectLua(displays[index].Bounds,plan.Bounds);
                result.Append("    { device = "+LuaString(displays[index].DeviceName)+", "+rectangle.Substring(2)+",\r\n");
            }
            result.Append("  },\r\n  ");return result.ToString();
        }

        // Optional metadata for every workspace, including several regions on
        // one display. Test fixtures inject the reader; production uses Win32.
        internal static string PanelScaleFields(MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays)
        {
            return PanelScaleFields(plan, displays, DisplayScaling.Read);
        }

        internal static string PanelScaleFields(MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays,
            Func<MonitorSelection.Display, DisplayScaling.State> read)
        {
            if (plan == null || displays == null || read == null) return "";
            var cache = new Dictionary<int, string>();
            Func<int, string> record = index => {
                if (cache.ContainsKey(index)) return cache[index];
                var display = displays[index];
                var state = read(display);
                string value = "{ device = " + LuaString(display.DeviceName)
                    + ", identity = " + LuaString(string.IsNullOrEmpty(display.StableId) ? display.DeviceName : display.StableId);
                if (state != null && state.Percent.HasValue && state.Percent.Value >= 25 && state.Percent.Value <= 1000)
                    value += ", percent = " + state.Percent.Value;
                value += " }"; cache[index] = value; return value;
            };
            var result = new StringBuilder("panelScaleMetadata = { version = 1, game = "
                + record(plan.MainhandIndex) + ", workspaces = { ");
            if (plan.MultiRegion) {
                foreach (var region in plan.Workspaces)
                    result.Append("[" + LuaString(region.Id) + "] = " + record(region.DisplayIndex) + ", ");
            } else {
                result.Append("[\"workspace\"] = " + record(plan.SplitSingle ? plan.MainhandIndex : plan.WorkspaceIndex) + ", ");
            }
            result.Append("} }"); return result.ToString();
        }

        private static string ControllerAimField(MonitorSelection.Plan plan)
        {
            Rectangle padded;
            if (!ForeverControllerAim.TryBounds(plan, out padded)
                || padded == Rectangle.Union(plan.MainhandBounds, plan.WorkspaceBounds)) return "";
            return "  controllerAimActive = " + (plan.Bounds == padded ? "true" : "false") + ",\r\n";
        }

        private static string LayoutFields(MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays)
        {
            var selected = new StringBuilder();
            for (int i = 0; i < plan.Indices.Length; i++)
            {
                if (i > 0) selected.Append(", ");
                selected.Append(LuaString(displays[plan.Indices[i]].DeviceName));
            }
            return string.Join(",\r\n  ", new[] {
                "mode = " + LuaString(plan.MultiRegion ? "CUSTOM_REGIONS" : plan.SplitSingle ? "SPLIT_ULTRAWIDE" : "DUAL_DISPLAY"),
                "physicalWidth = " + plan.Bounds.Width + ", physicalHeight = " + plan.Bounds.Height,
                "mainhandDevice = " + LuaString(displays[plan.MainhandIndex].DeviceName),
                "selectedDevices = { " + selected + " }",
                "game = " + RectLua(plan.MainhandBounds, plan.Bounds),
                WorkspaceFields(plan,displays),
                DisplayFields(plan,displays) + ProfileFields(plan),
            });
        }

        internal static string LayoutKey(MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays)
        {
            var fields = new List<string> { plan.TopologySchema.ToString(), LayoutFields(plan, displays), plan.Bounds.Location.ToString() };
            foreach (int index in plan.Indices) fields.Add(displays[index].StableId);
            return string.Join("\n", fields);
        }

        internal enum BridgeMatch { DifferentLayout, NeedsRefresh, Current }

        internal static bool CanConfirmLayout(string appliedKey, string selectedKey, BridgeMatch bridge)
        {
            if (appliedKey == null) return bridge != BridgeMatch.DifferentLayout;
            return string.Equals(appliedKey, selectedKey, StringComparison.Ordinal);
        }

        internal static bool IsCurrent(string wowDir, MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays)
        {
            return Inspect(wowDir, plan, displays) == BridgeMatch.Current;
        }

        internal static BridgeMatch Inspect(string wowDir, MonitorSelection.Plan plan,
            IList<MonitorSelection.Display> displays)
        {
            if (string.IsNullOrEmpty(wowDir) || plan == null || displays == null) return BridgeMatch.DifferentLayout;
            if (plan.MultiRegion && plan.Workspaces.Length > 2
                && plan.Workspaces.Length > AddonInstallation.SupportedWorkspaceCount(wowDir)) return BridgeMatch.DifferentLayout;
            string target = Path.Combine(wowDir, "Interface", "AddOns", "Offhand", "Core", "CompanionTopology.lua");
            string content;
            try { content = File.ReadAllText(target); }
            catch (IOException) { return BridgeMatch.DifferentLayout; }
            catch (UnauthorizedAccessException) { return BridgeMatch.DifferentLayout; }
            if (!content.StartsWith("-- Generated by Offhand Companion.", StringComparison.Ordinal))
                return BridgeMatch.DifferentLayout;
            if (!content.Contains("\r\n  schema = " + plan.TopologySchema + ",")
                || !content.Contains("\r\n  " + LayoutFields(plan, displays) + ",\r\n"))
                return BridgeMatch.DifferentLayout;

            return content.Contains("companionVersion = " + LuaString(CurrentVersion()))
                && content.Contains(ControllerAimField(plan))
                && content.Contains("\r\n  " + PanelScaleFields(plan, displays) + ",\r\n")
                ? BridgeMatch.Current : BridgeMatch.NeedsRefresh;
        }

        internal static bool TryWrite(string wowDir, MonitorSelection.Plan plan,
            IList<MonitorSelection.Display> displays, out string message)
        {
            byte[] written;
            return TryWrite(wowDir, plan, displays, out message, out written);
        }

        internal static string ValidateTarget(string wowDir, MonitorSelection.Plan plan)
        {
            if (string.IsNullOrEmpty(wowDir) || plan == null) return Loc.T("No WoW installation or layout was selected.");
            if(plan.MultiRegion && !AddonInstallation.SupportsTopologySchema(wowDir,plan.TopologySchema)) {
                return plan.FlexibleLayout
                    ? Loc.T("The Offhand addon installed for this WoW client does not support Flexible Layout. ") + WorkspaceEditorLayout.FlexibleAddon
                    : Loc.T("The installed addon does not support this workspace topology schema. Update it before applying this plan.");
            }
            if (plan.MultiRegion && plan.Workspaces.Length > 2
                && plan.Workspaces.Length > AddonInstallation.SupportedWorkspaceCount(wowDir))
                return Loc.T("The installed addon does not support this many workspaces. Update Offhand before applying the plan.");
            string core = Path.Combine(wowDir, "Interface", "AddOns", "Offhand", "Core");
            return Directory.Exists(core) ? null : Loc.T("The Offhand Core directory is unavailable.");
        }

        internal static bool TryWrite(string wowDir, MonitorSelection.Plan plan,
            IList<MonitorSelection.Display> displays, out string message, out byte[] written)
        {
            written = null;
            message = ValidateTarget(wowDir, plan);
            if (message != null) return false;
            string target = Path.Combine(wowDir, "Interface", "AddOns", "Offhand", "Core", "CompanionTopology.lua");
            string temporary = target + ".tmp";
            string text =
                "-- Generated by Offhand Companion. Do not edit while the Companion is running.\r\n" +
                "OffhandCompanionTopology = {\r\n" +
                "  schema = "+plan.TopologySchema+", generatedAt = " + LuaString(DateTime.UtcNow.ToString("o")) + ",\r\n" +
                "  companionVersion = " + LuaString(CurrentVersion()) + ",\r\n" +
                "  " + LayoutFields(plan, displays) + ",\r\n" +
                ControllerAimField(plan) +
                "  " + PanelScaleFields(plan,displays) + ",\r\n" +
                "}\r\n";
            try
            {
                byte[] bytes = new UTF8Encoding(false).GetBytes(text);
                File.WriteAllBytes(temporary, bytes);
                if (File.Exists(target)) File.Replace(temporary, target, null);
                else File.Move(temporary, target);
                written = bytes;
                message = string.Format(Loc.T("Display topology updated: game {0}x{1}, workspace {2}x{3}."),
                    plan.MainhandBounds.Width, plan.MainhandBounds.Height,
                    plan.WorkspaceBounds.Width, plan.WorkspaceBounds.Height);
                return true;
            }
            catch (Exception ex)
            {
                try { if (File.Exists(temporary)) File.Delete(temporary); } catch { }
                message = Loc.T("Display topology update failed: ") + ex.Message;
                return false;
            }
        }
    }

    internal sealed class TopologySnapshot
    {
        private readonly string path;
        private readonly byte[] original;
        private byte[] written;

        internal TopologySnapshot(string path)
        {
            this.path = path;
            try { original = File.ReadAllBytes(path); }
            catch (FileNotFoundException) { }
        }

        internal void RecordWrite(byte[] bytes) { written = bytes; }

        internal void VerifyOriginal()
        {
            try
            {
                if (SpanRollback.SameBytes(original, File.ReadAllBytes(path))) return;
            }
            catch (FileNotFoundException) { if (original == null) return; }
            throw new IOException(Loc.T("The addon's display file changed during the span test. Review your displays before testing again."));
        }

        internal void Restore()
        {
            if (written == null) return;
            // An addon manager or another writer can supersede this snapshot.
            if (!File.Exists(path) || !SpanRollback.SameBytes(File.ReadAllBytes(path), written))
                throw new IOException(Loc.T("Topology changed externally. Previous bytes were not restored."));
            if (original == null) { File.Delete(path); return; }
            string temporary = path + ".rollback-" + Guid.NewGuid().ToString("N");
            try
            {
                File.WriteAllBytes(temporary, original);
                File.Replace(temporary, path, null);
            }
            finally { try { if (File.Exists(temporary)) File.Delete(temporary); } catch (IOException) { } }
        }
    }

    // One span operation owns this snapshot through its window verification.
    // Rollback failures are reported separately from the original failure.
    internal sealed class SpanRollback : IDisposable
    {
        internal readonly TopologySnapshot Topology;
        private readonly IntPtr handle;
        private readonly uint processId;
        private readonly int style;
        private readonly NativeMethods.RECT bounds;
        private NativeMethods.WINDOWPLACEMENT placement;
        private IntPtr region;
        internal bool WindowChanged;
        private bool completed;

        internal SpanRollback(string path, IntPtr handle)
        {
            this.handle = handle;
            if (path != null) Topology = new TopologySnapshot(path);
            NativeMethods.GetWindowThreadProcessId(handle, out processId);
            placement.length = Marshal.SizeOf(typeof(NativeMethods.WINDOWPLACEMENT));
            if (processId == 0 || !NativeMethods.GetWindowRect(handle, out bounds)
                || !NativeMethods.GetWindowPlacement(handle, ref placement))
                throw new IOException(Loc.T("Could not capture the previous window for rollback."));
            if (!NativeMethods.IsWindowVisible(handle)) placement.showCmd = 0;
            style = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE);
            region = NativeMethods.CreateRectRgn(0, 0, 0, 0);
            if (region == IntPtr.Zero) throw new IOException(Loc.T("Could not capture the pre-span clipping region."));
            NativeMethods.SetLastError(0);
            if (NativeMethods.GetWindowRgn(handle, region) == 0)
            {
                // ERROR also denotes an ordinary window with no explicit region.
                int error = Marshal.GetLastWin32Error();
                NativeMethods.DeleteObject(region); region = IntPtr.Zero;
                if (error != 0) throw new IOException(Loc.T("Could not read the pre-span clipping region (Windows error ") + error + ").");
            }
        }

        internal void TopologyWritten(byte[] bytes)
        {
            if (Topology == null) throw new InvalidOperationException(Loc.T("This snapshot owns only native window state."));
            Topology.RecordWrite(bytes);
        }

        internal string PrepareTopology(string wowDir, MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays, bool trial)
        {
            if (!trial) return PublishTopology(wowDir, plan, displays);
            string failure = CompanionTopologyBridge.ValidateTarget(wowDir, plan);
            if (failure != null) throw new IOException(failure);
            return null;
        }

        internal string PublishTopology(string wowDir, MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays)
        {
            Topology.VerifyOriginal();
            string message;
            byte[] written;
            if (!CompanionTopologyBridge.TryWrite(wowDir, plan, displays, out message, out written))
                throw new IOException(message + Loc.T(" Offhand could not receive the selected display geometry."));
            TopologyWritten(written);
            return message;
        }
        internal void Commit() { completed = true; }

        internal bool IsRestoredNormalWindow()
        {
            NativeMethods.RECT actual;
            uint currentPid;
            int borders = NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME;
            return NativeMethods.GetWindowThreadProcessId(handle, out currentPid) != 0 && currentPid == processId
                && NativeMethods.GetWindowRect(handle, out actual)
                && actual.Left == bounds.Left && actual.Top == bounds.Top
                && actual.Width == bounds.Width && actual.Height == bounds.Height
                && (NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE) & borders) == borders
                && WindowRestore.IsUnclippedNormalWindow(handle);
        }

        internal static bool SameBytes(byte[] left, byte[] right)
        {
            if (left == null || right == null || left.Length != right.Length) return false;
            for (int i = 0; i < left.Length; i++) if (left[i] != right[i]) return false;
            return true;
        }

        internal string Rollback()
        {
            if (completed) return null;
            completed = true;
            var failures = new List<string>();
            if (WindowChanged)
            {
                try
                {
                    uint currentPid;
                    NativeMethods.GetWindowThreadProcessId(handle, out currentPid);
                    if (currentPid != processId) throw new IOException(Loc.T("Window ownership changed; native rollback skipped."));
                    NativeMethods.SetLastError(0);
                    int previous = NativeMethods.SetWindowLong(handle, NativeMethods.GWL_STYLE, style);
                    if (previous == 0 && Marshal.GetLastWin32Error() != 0) failures.Add(Loc.T("window style"));
                    if (!NativeMethods.SetWindowPos(handle, IntPtr.Zero, bounds.Left, bounds.Top, bounds.Width, bounds.Height,
                        NativeMethods.SWP_NOZORDER | NativeMethods.SWP_NOACTIVATE | NativeMethods.SWP_FRAMECHANGED)) failures.Add(Loc.T("window bounds"));
                    if (!NativeMethods.SetWindowPlacement(handle, ref placement)) failures.Add(Loc.T("window placement"));
                    if (NativeMethods.SetWindowRgn(handle, region, true) == 0) failures.Add(Loc.T("window clipping"));
                    else region = IntPtr.Zero; // Ownership transferred to Windows.
                }
                catch (Exception ex) { failures.Add(ex.Message); }
            }
            if (Topology != null)
            {
                try { Topology.Restore(); }
                catch (Exception ex) { failures.Add("topology: " + ex.Message); }
            }
            return failures.Count == 0 ? null : Loc.T("Span rollback incomplete: ") + string.Join("; ", failures.ToArray());
        }

        public void Dispose()
        {
            if (region != IntPtr.Zero) { NativeMethods.DeleteObject(region); region = IntPtr.Zero; }
        }
    }

    internal static class WindowRestore
    {
        internal static void Apply(IntPtr handle, Rectangle target, int style)
        { Apply(handle, target, style, null); }

        // The callback is used only by failure-injection tests of this exact path.
        internal static void Apply(IntPtr handle, Rectangle target, int style, Action<string> afterStage)
        { Apply(handle, target, style, afterStage, null, null); }

        internal static bool Apply(IntPtr handle, Rectangle target, int style, Action<string> afterStage,
            Func<IntPtr, uint> readDpi, Func<bool> isCurrentWindow)
        {
            // Restore always requests normal placement, including when no
            // remembered pre-span style exists for an adopted/minimized window.
            style &= ~(NativeMethods.WS_MINIMIZE | NativeMethods.WS_MAXIMIZE);
            using (var rollback = new SpanRollback(null, handle))
            {
                try
                {
                    bool visible = NativeMethods.IsWindowVisible(handle);
                    rollback.WindowChanged = true;
                    if (NativeMethods.IsZoomed(handle) || NativeMethods.IsIconic(handle))
                        NativeMethods.ShowWindow(handle, NativeMethods.SW_RESTORE);
                    uint beforeDpi = readDpi == null ? 0 : readDpi(handle);
                    NativeMethods.SetLastError(0);
                    int previous = NativeMethods.SetWindowLong(handle, NativeMethods.GWL_STYLE, style);
                    int error = Marshal.GetLastWin32Error();
                    if (previous == 0 && error != 0)
                        throw new IOException(WindowInteropDiagnostics.StyleFailure(
                            Loc.T("Windows rejected restoring the WoW window borders"), error));
                    if (afterStage != null) afterStage("style");
                    if (NativeMethods.SetWindowRgn(handle, IntPtr.Zero, true) == 0)
                        throw new IOException(Loc.T("Windows rejected clearing the window clipping region."));
                    if (afterStage != null) afterStage("clipping");
                    uint flags = NativeMethods.SWP_NOZORDER | NativeMethods.SWP_NOACTIVATE | NativeMethods.SWP_FRAMECHANGED;
                    if (visible) flags |= NativeMethods.SWP_SHOWWINDOW;
                    if (!NativeMethods.SetWindowPos(handle, IntPtr.Zero, target.X, target.Y, target.Width, target.Height, flags))
                        throw new IOException(Loc.T("Windows rejected restoring the window bounds."));
                    if (afterStage != null) afterStage("bounds");
                    int borderMask = NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME;
                    Rectangle? actual = ReadBounds(handle);
                    bool matchingBorders = (NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE) & borderMask)
                        == (style & borderMask);
                    bool retried = false;
                    if (actual != target || !matchingBorders)
                    {
                        uint afterDpi = readDpi == null ? 0 : readDpi(handle);
                        string diagnostics = readDpi == null ? "" : Loc.T(" Expected ") + target
                            + Loc.T(". Observed ") + (actual.HasValue ? actual.Value.ToString() : Loc.T("unavailable"))
                            + Loc.T(". Window DPI before/after ") + beforeDpi + "/" + afterDpi + ".";
                        if (matchingBorders && actual.HasValue && MatchesDpiShrink(target, actual.Value, beforeDpi, afterDpi)
                            && isCurrentWindow != null && isCurrentWindow() && IsUnclippedNormalWindow(handle))
                        {
                            retried = true;
                            bool resized = NativeMethods.SetWindowPos(handle, IntPtr.Zero, target.X, target.Y,
                                target.Width, target.Height, flags);
                            if (afterStage != null) afterStage("dpi-retry");
                            Rectangle? afterRetry = ReadBounds(handle);
                            uint retryDpi = readDpi(handle);
                            if (!resized || afterRetry != target || retryDpi != afterDpi || !isCurrentWindow()
                                || (NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE) & borderMask) != (style & borderMask)
                                || !IsUnclippedNormalWindow(handle))
                                throw new IOException(Loc.T("WoW did not accept the restore. Select Windowed mode and retry.")
                                    + diagnostics + Loc.T(" DPI retry observed ")
                                    + (afterRetry.HasValue ? afterRetry.Value.ToString() : Loc.T("unavailable"))
                                    + Loc.T(". Window DPI after retry ") + retryDpi + ".");
                        }
                        else
                            throw new IOException(Loc.T("WoW did not accept the restore. Select Windowed mode and retry.") + diagnostics);
                    }
                    if (afterStage != null) afterStage("verification");
                    rollback.Commit();
                    return retried;
                }
                catch (Exception ex)
                {
                    string failure = rollback.Rollback();
                    if (failure != null) throw new IOException(ex.Message + Environment.NewLine + failure, ex);
                    throw;
                }
            }
        }

        private static Rectangle? ReadBounds(IntPtr handle)
        {
            NativeMethods.RECT bounds;
            if (!NativeMethods.GetWindowRect(handle, out bounds)) return null;
            return new Rectangle(bounds.Left, bounds.Top, bounds.Width, bounds.Height);
        }

        private static bool MatchesDpiShrink(Rectangle target, Rectangle actual, uint beforeDpi, uint afterDpi)
        {
            if (afterDpi == 0 || afterDpi >= beforeDpi || actual.Location != target.Location
                || actual.Width >= target.Width || actual.Height >= target.Height) return false;
            double ratio = (double)afterDpi / beforeDpi;
            return Math.Abs(actual.Width - target.Width * ratio) <= 1
                && Math.Abs(actual.Height - target.Height * ratio) <= 1;
        }

        internal static bool IsUnclippedNormalWindow(IntPtr handle)
        {
            if (NativeMethods.IsHungAppWindow(handle) || NativeMethods.IsIconic(handle) || NativeMethods.IsZoomed(handle))
                return false;
            IntPtr region = NativeMethods.CreateRectRgn(0, 0, 0, 0);
            if (region == IntPtr.Zero) return false;
            try
            {
                NativeMethods.SetLastError(0);
                return NativeMethods.GetWindowRgn(handle, region) == 0 && Marshal.GetLastWin32Error() == 0;
            }
            finally { NativeMethods.DeleteObject(region); }
        }
    }

    internal static class CustomRegionPreferences
    {
        internal static Dictionary<string,string> StandardLayout(IDictionary<string,string> current,
            IList<MonitorSelection.Display> displays, out int[] selected)
        {
            if (displays.Count == 0) throw new InvalidOperationException(Loc.T("Connect a display before choosing a standard layout."));
            string identity, device, saved;
            current.TryGetValue("MainhandIdentity", out identity);
            current.TryGetValue("MainhandDevice", out device);
            MonitorSelection.Plan activePlan = null;
            try { activePlan = MonitorSelection.CreatePlan(current, displays); }
            catch (InvalidOperationException) { }
            int game = activePlan == null ? MonitorSelection.FindDisplay(displays, identity, device) : activePlan.MainhandIndex;
            if (game < 0)
            {
                game = 0;
                for (int i = 0; i < displays.Count; i++)
                    if (displays[i].Primary) { game = i; break; }
            }

            int workspace = activePlan == null ? -1 : activePlan.WorkspaceIndex;
            if (workspace == game) workspace = -1;
            if (workspace < 0 && current.TryGetValue("MonitorIdentities", out saved))
            {
                foreach (string monitor in (saved ?? "").Split('|'))
                {
                    int index = MonitorSelection.FindDisplay(displays, monitor, null);
                    if (index >= 0 && index != game) { workspace = index; break; }
                }
            }
            if (workspace < 0 && displays.Count > 1)
                workspace = game == 0 ? 1 : 0;
            selected = workspace < 0 ? new[] { game } : new[] { game, workspace };

            var next = new Dictionary<string,string>(current);
            foreach (string key in new[] { WorkspaceLayoutSettings.EnabledKey, "WorkspaceRegionsEnabled",
                "SecondaryAreaEnabled", "PartialSpanEnabled", "SingleDisplaySplit", "AutoSpan" })
                next[key] = "False";
            foreach (string key in new[] { "WorkspaceProfileID", "WorkspaceProfileName",
                "DisplayIdentityVersion", "MonitorIdentities", "MainhandIdentity" })
                next.Remove(key);

            var devices = new List<string>();
            var indices = new List<string>();
            var identities = new List<string>();
            foreach (int index in selected)
            {
                devices.Add(displays[index].DeviceName);
                indices.Add(index.ToString());
                identities.Add(displays[index].StableId);
            }
            next["MonitorDevices"] = string.Join("|", devices);
            next["Monitors"] = string.Join(",", indices);
            next["MainhandDevice"] = displays[game].DeviceName;
            try
            {
                MonitorSelection.ValidatePhysicalIdentities(displays, selected);
                next["MonitorIdentities"] = string.Join("|", identities);
                next["MainhandIdentity"] = displays[game].StableId;
                next["DisplayIdentityVersion"] = "2";
            }
            catch (InvalidOperationException) { /* The standard selectors can still be reviewed. */ }
            return next;
        }

        // Editors hold a snapshot while open. Re-enumerate at publication so a
        // stale custom plan cannot replace the last saved preferences.
        internal static List<MonitorSelection.Display> Write(string path,
            IDictionary<string,string> settings, Func<List<MonitorSelection.Display>> readDisplays,
            IList<MonitorSelection.Display> confirmedDisplays = null, bool validateProfile = false)
        {
            List<MonitorSelection.Display> current = null;
            string identities;
            if (settings.TryGetValue("MonitorIdentities", out identities) && Array.Exists(identities.Split('|'), DisplayIdentity.IsMirror))
            {
                if (confirmedDisplays == null) confirmedDisplays = readDisplays();
                MonitorSelection.RememberMirrorTargets(settings, confirmedDisplays);
            }
            else MonitorSelection.RememberMirrorTargets(settings, null);
            PreferenceFile.Write(path, settings, temporary => {
                current = readDisplays();
                if (confirmedDisplays != null && !MonitorSelection.SameDisplays(confirmedDisplays, current))
                    throw new InvalidOperationException(Loc.T("The connected displays changed. Open Advanced > Workspace layout and review the standard layout again."));
                string value;
                bool custom = (settings.TryGetValue("PartialSpanEnabled", out value)
                        && string.Equals(value, "True", StringComparison.OrdinalIgnoreCase))
                    || (settings.TryGetValue("SecondaryAreaEnabled", out value)
                        && string.Equals(value, "True", StringComparison.OrdinalIgnoreCase))
                    || MonitorSelection.MultiEnabled(settings) || WorkspaceLayoutSettings.Enabled(settings);
                // Disabling custom mode remains available with a display missing.
                if (validateProfile && settings.ContainsKey("WorkspaceProfileID")) WorkspacePlanProfiles.ValidateSelected(settings, current);
                else if (custom) MonitorSelection.CreatePlan(settings, current);
            });
            return current;
        }
    }

    internal static class CompanionSettingsPath
    {
        internal static string Resolve(string localData, string packageFamily)
        {
            if (string.IsNullOrEmpty(packageFamily)) return Path.Combine(localData, "Offhand", "OffhandConfig.ini");
            if (packageFamily.IndexOfAny(new[] { '\\', '/', ':', '\r', '\n' }) >= 0 || packageFamily == "." || packageFamily == "..")
                throw new InvalidDataException(Loc.T("Invalid Microsoft Store package family."));
            // Use one physical package-data directory, not merged/redirected
            // AppData paths whose source and destination may resolve differently.
            return Path.Combine(localData, "Packages", packageFamily, "LocalState", "OffhandConfig.ini");
        }

        internal static string ReadSource(string current, string legacy, string portable)
        {
            if (File.Exists(current)) return current;
            // Read legacy through the package context so Windows can find its
            // existing redirected copy. Import only on the next explicit save.
            return File.Exists(legacy) ? legacy : portable;
        }
    }

    internal static class PreferenceFile
    {
        [DllImport("kernel32.dll", EntryPoint = "MoveFileExW", CharSet = CharSet.Unicode,
            ExactSpelling = true, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool MoveFileEx(string source, string destination, uint flags);

        internal static void ReplaceExisting(string temporary, string target, Action<string,string> replace = null)
        {
            try
            {
                if (replace != null) replace(temporary, target);
                else File.Replace(temporary, target, null);
            }
            catch (IOException ex)
            {
                // Only ERROR_INVALID_PARAMETER has this compatibility path.
                // Sharing/permission errors still fail without touching target.
                if (ex.HResult != unchecked((int)0x80070057)) throw;
                if (!string.Equals(Path.GetDirectoryName(Path.GetFullPath(temporary)),
                    Path.GetDirectoryName(Path.GetFullPath(target)), StringComparison.OrdinalIgnoreCase)) throw;
                // Immediate same-directory rename, no copy/delete or live-file
                // truncation fallback, and no cross-volume/reboot options.
                if (!MoveFileEx(temporary, target, 0x1 | 0x8))
                {
                    int error = Marshal.GetLastWin32Error();
                    throw new IOException(Loc.T("Cannot replace saved settings: ") +
                        new System.ComponentModel.Win32Exception(error).Message,
                        unchecked((int)(0x80070000U | (uint)error)));
                }
            }
        }

        internal static void Write(string path, IDictionary<string, string> settings)
        { Write(path, settings, null); }

        internal static void Write(string path, IDictionary<string, string> settings, Action<string> beforePublish)
        {
            var keys = new List<string>(settings.Keys);
            keys.Sort(StringComparer.Ordinal);
            var lines = new List<string>();
            foreach (string key in keys)
            {
                string value = settings[key] ?? string.Empty;
                if (string.IsNullOrWhiteSpace(key) || key != key.Trim()
                    || key.IndexOfAny(new char[] { '=', '\r', '\n' }) >= 0
                    || value.IndexOfAny(new char[] { '\r', '\n' }) >= 0)
                    throw new InvalidDataException(Loc.T("Settings contain an invalid key or multiline value."));
                lines.Add(key + "=" + value);
            }
            string target = Path.GetFullPath(path);
            string temporary = target + ".pending-" + Guid.NewGuid().ToString("N");
            string operation = Loc.T("creating the settings directory");
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(target));
                operation = Loc.T("writing the new settings file");
                byte[] bytes = new UTF8Encoding(false).GetBytes(string.Join(Environment.NewLine, lines.ToArray()) + Environment.NewLine);
                using (var stream = new FileStream(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                {
                    stream.Write(bytes, 0, bytes.Length);
                    operation = Loc.T("flushing the new settings file");
                    stream.Flush(true);
                }
                operation = Loc.T("validating the new settings");
                if (beforePublish != null) beforePublish(temporary);
                // Never fall back to truncating a live settings file if atomic
                // replacement is unavailable or rejected by the filesystem.
                operation = Loc.T("replacing saved settings");
                if (File.Exists(target)) ReplaceExisting(temporary, target);
                else File.Move(temporary, target);
            }
            catch (IOException ex)
            {
                throw new IOException(Loc.T("Settings were not saved while ") + operation + " (0x" +
                    ex.HResult.ToString("X8") + "): " + ex.Message, ex);
            }
            finally
            {
                // Cleanup must not hide the operation that actually failed.
                try { if (File.Exists(temporary)) File.Delete(temporary); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
        }

        internal static Dictionary<string, string> Read(string path)
        {
            var settings = new Dictionary<string, string>();
            if (!File.Exists(path)) return settings;
            foreach (var line in File.ReadAllLines(path))
            {
                var parts = line.Split(new char[] { '=' }, 2);
                if (parts.Length == 2 && parts[0].Trim().Length > 0)
                    settings[parts[0].Trim()] = parts[1].Trim();
            }
            return settings;
        }

        internal static decimal Delay(string value)
        {
            decimal delay;
            return decimal.TryParse(value, out delay) ? Math.Max(0, Math.Min(60, delay)) : 15;
        }
    }

    // A Windows PID and HWND may both be recycled. Never rebind a user's choice by title or by process name.
    internal sealed class WoWClientWindow
    {
        internal static readonly string[] ProcessNames = {
            "WowClassic", "Wow", "WowClassicEra", "WowForever", "WowT", "WowB", "WowClassicT", "WowClassicB",
            "Ascension"
        };
        internal readonly int Pid;
        internal readonly long StartedUtcTicks;
        internal readonly IntPtr Handle;
        internal readonly string Title, ProcessName;
        internal readonly bool? WrathWindowMatch;
        internal bool WrathWindow { get { return WrathWindowMatch == true; } }

        internal WoWClientWindow(int pid, long startedUtcTicks, IntPtr handle, string title, string processName, bool? wrathWindow = false)
        {
            Pid = pid;
            StartedUtcTicks = startedUtcTicks;
            Handle = handle;
            Title = title ?? "";
            ProcessName = processName;
            WrathWindowMatch = wrathWindow;
        }

        // A temporarily inaccessible executable can be identified on the next discovery pass.
        internal static bool? MatchWrathWindow(string processName, string executable)
        {
            if (string.Equals(processName, "Ascension", StringComparison.OrdinalIgnoreCase)) return true;
            if (!string.Equals(processName, "Wow", StringComparison.OrdinalIgnoreCase)) return false;
            if (string.IsNullOrEmpty(executable)) return null;
            if (!string.Equals(Path.GetFileName(executable), "Wow.exe", StringComparison.OrdinalIgnoreCase)) return false;
            try
            {
                var version = FileVersionInfo.GetVersionInfo(executable);
                return version.FileMajorPart == 3 && version.FileMinorPart == 3
                    && version.FileBuildPart == 5 && version.FilePrivatePart == 12340;
            }
            catch (IOException) { return null; }
            catch (UnauthorizedAccessException) { return null; }
            catch (System.ComponentModel.Win32Exception) { return null; }
        }

        internal bool SameProcess(WoWClientWindow other)
        {
            return other != null && other.Pid == Pid && other.StartedUtcTicks == StartedUtcTicks;
        }

        internal bool SameWindow(WoWClientWindow other)
        {
            return SameProcess(other) && other.Handle == Handle;
        }

        public override string ToString()
        {
            string label = WrathWindow && string.Equals(ProcessName, "Wow", StringComparison.OrdinalIgnoreCase)
                ? ProcessName + " (Wrath 3.3.5a)" : ProcessName;
            return "PID " + Pid + " · " + (Title.Length == 0 ? label : Title + " · " + label);
        }
    }

    // Record a gap only when the original window was destroyed while it
    // was the sole process, or when its process exited before the next launch.
    internal sealed class ForeverRelaunch
    {
        internal enum Decision { Wait, Cancel, Follow }
        internal readonly WoWClientWindow Owner;
        internal readonly string Path;
        private long windowGone;
        private WoWClientWindow candidate;

        internal ForeverRelaunch(WoWClientWindow owner, string path)
        {
            Owner = owner;
            Path = path;
        }

        internal Decision Observe(IList<WoWClientWindow> processes, long goneAt, long exitTime)
        {
            if (processes == null || processes.Count == 0 || processes.Count > 2) return Decision.Cancel;
            WoWClientWindow next = null;
            bool oldPresent = false;
            foreach (var client in processes)
            {
                if (Owner.SameProcess(client))
                {
                    oldPresent = true;
                    if (client.Handle != IntPtr.Zero)
                    {
                        if (processes.Count != 1 || !Owner.SameWindow(client) || windowGone != 0 || candidate != null)
                            return Decision.Cancel;
                        return Decision.Wait;
                    }
                }
                else if (next != null) return Decision.Cancel;
                else next = client;
            }
            if (next == null)
            {
                if (candidate != null) return Decision.Cancel;
                if (windowGone == 0 && goneAt > Owner.StartedUtcTicks) windowGone = goneAt;
                return Decision.Wait;
            }

            long cutoff = windowGone != 0 ? windowGone : exitTime;
            if (cutoff <= Owner.StartedUtcTicks || next.StartedUtcTicks <= cutoff ||
                next.Pid == Owner.Pid || next.Handle == Owner.Handle || next.WrathWindow ||
                !string.Equals(Owner.ProcessName, next.ProcessName, StringComparison.OrdinalIgnoreCase))
                return Decision.Cancel;
            if (candidate != null && (!candidate.SameProcess(next) ||
                (candidate.Handle != IntPtr.Zero && !candidate.SameWindow(next)))) return Decision.Cancel;
            candidate = next;
            if (oldPresent || exitTime == 0 || next.Handle == IntPtr.Zero) return Decision.Wait;
            return Decision.Follow;
        }
    }

    internal static class RelaunchProcess
    {
        // Keep the kernel object for this exact launch so exit time is available
        // after the window and the process have disappeared from discovery.
        internal static SafeProcessHandle Open(WoWClientWindow client, out string path)
        {
            path = null;
            SafeProcessHandle handle = NativeMethods.OpenProcess(
                NativeMethods.PROCESS_QUERY_LIMITED_INFORMATION | NativeMethods.SYNCHRONIZE, false, client.Pid);
            try
            {
                long creation, exit, kernel, user;
                uint owner;
                if (handle.IsInvalid
                    || !NativeMethods.GetProcessTimes(handle, out creation, out exit, out kernel, out user)
                    || DateTime.FromFileTimeUtc(creation).Ticks != client.StartedUtcTicks
                    || NativeMethods.GetWindowThreadProcessId(client.Handle, out owner) == 0
                    || owner != client.Pid) return null;
                using (var process = Process.GetProcessById(client.Pid))
                    if (NativeMethods.GameWindowHandle(process, client.WrathWindow) != client.Handle) return null;
                string diagnostic;
                string executable = ProcessPathResolver.Get(handle, out diagnostic);
                if (string.IsNullOrEmpty(executable)
                    || NativeMethods.WaitForSingleObject(handle, 0) != NativeMethods.WAIT_TIMEOUT) return null;
                path = executable;
                return handle;
            }
            catch (ArgumentException) { return null; } // Process exited during window validation.
            catch (InvalidOperationException) { return null; }
            catch (System.ComponentModel.Win32Exception) { return null; }
            finally
            {
                if (path == null) handle.Dispose();
            }
        }

        // Exit time is only defined once Windows signals the process handle.
        internal static bool TryGetExitTime(SafeProcessHandle handle, out long exitUtcTicks)
        {
            exitUtcTicks = 0;
            uint result = NativeMethods.WaitForSingleObject(handle, 0);
            if (result == NativeMethods.WAIT_TIMEOUT) return true;
            long creation, exit, kernel, user;
            if (result != NativeMethods.WAIT_OBJECT_0
                || !NativeMethods.GetProcessTimes(handle, out creation, out exit, out kernel, out user)
                || exit == 0) return false;
            exitUtcTicks = DateTime.FromFileTimeUtc(exit).Ticks;
            return true;
        }
    }

    internal sealed class WoWClientSelection
    {
        internal WoWClientWindow Current { get; private set; }
        private bool explicitChoice;
        private bool explicitDeselection;
        private bool waitForChoice;
        private bool pinned;
        private SafeProcessHandle restoredCoAProcess;
        private string restoredCoAPath;
        private SafeProcessHandle priorForever;
        private ForeverRelaunch restart;
        private bool pickerWatch;
        private WoWClientWindow pendingForever;

        internal void ForgetForeverRelaunch()
        {
            if (priorForever != null) priorForever.Dispose();
            priorForever = null;
            restart = null;
            pendingForever = null;
        }

        internal void OnWindowRestored(bool manualLocalRestore)
        {
            // A manual restore pauses this PID, not the next launch. Keep only
            // the existing single-client watch, never a pending auto-span.
            if (!manualLocalRestore || restart == null || !restart.Owner.SameWindow(Current))
                ForgetForeverRelaunch();
        }

        private void WatchForeverRelaunch(bool pickerOnly)
        {
            if ((!pickerOnly && !pinned) || Current == null || Current.WrathWindow) return;
            string path;
            var process = RelaunchProcess.Open(Current, out path);
            if (process == null) return;
            try
            {
                if (!ClassicGraphicsRecovery.IsSupportedClient(
                    Path.GetDirectoryName(path), ClassicGraphicsRecovery.ClientScope.Forever)) return;
                restart = new ForeverRelaunch(Current, path);
                pickerWatch = pickerOnly;
                priorForever = process;
            }
            catch (System.ComponentModel.Win32Exception) { }
            catch (InvalidOperationException) { }
            finally { if (priorForever != process) process.Dispose(); }
        }

        internal bool PendingForever { get { return pendingForever != null; } }
        internal bool WatchingForever { get { return restart != null; } }

        internal void CancelForeverRelaunch()
        {
            if (pendingForever != null && pendingForever.SameWindow(Current))
            {
                Current = null;
                waitForChoice = true;
            }
            ForgetForeverRelaunch();
        }

        // Resolve runs first. Discovery includes processes without a window.
        internal bool FollowForeverRelaunch(IList<WoWClientWindow> processes, bool enabled, bool spanned, bool pickerOnly = false)
        {
            // A manual selection may follow a verified restart, even before a
            // first span. Never turn that observation into a pending auto-span.
            if (!enabled || processes == null || processes.Count == 0 || explicitDeselection ||
                (restart != null && pickerWatch != pickerOnly) || (PendingForever && pickerOnly))
            {
                CancelForeverRelaunch();
                return false;
            }
            if (PendingForever)
            {
                if (!pendingForever.SameWindow(Current) || processes.Count != 1 ||
                    !pendingForever.SameWindow(processes[0])) CancelForeverRelaunch();
                return false;
            }
            if (restart == null)
            {
                if ((pickerOnly || spanned) && processes.Count == 1 && Current != null &&
                    Current.SameWindow(processes[0])) WatchForeverRelaunch(pickerOnly);
                return false;
            }
            try
            {
                long exit;
                if (!RelaunchProcess.TryGetExitTime(priorForever, out exit))
                {
                    ForgetForeverRelaunch();
                    return false;
                }
                uint owner;
                long gone = processes.Count == 1 && processes[0].Handle == IntPtr.Zero
                    && restart.Owner.SameProcess(processes[0])
                    && NativeMethods.GetWindowThreadProcessId(restart.Owner.Handle, out owner) == 0
                    ? DateTime.UtcNow.Ticks : 0;
                var decision = restart.Observe(processes, gone, exit);
                if (decision == ForeverRelaunch.Decision.Wait) return false;
                if (decision == ForeverRelaunch.Decision.Follow && Current == null)
                {
                    var next = processes[0];
                    string path;
                    using (var process = RelaunchProcess.Open(next, out path))
                    {
                        if (process != null && string.Equals(restart.Path, path,
                            StringComparison.OrdinalIgnoreCase))
                        {
                            ForgetForeverRelaunch();
                            Current = next;
                            if (!pickerOnly) pendingForever = next;
                            explicitChoice = pinned = waitForChoice = false;
                            return true;
                        }
                    }
                }
            }
            catch (System.ComponentModel.Win32Exception) { }
            catch (InvalidOperationException) { }
            ForgetForeverRelaunch();
            return false;
        }

        internal void ForgetCoARelaunch()
        {
            if (restoredCoAProcess != null) restoredCoAProcess.Dispose();
            restoredCoAProcess = null;
            restoredCoAPath = null;
        }

        internal void WatchCoARelaunch()
        {
            ForgetCoARelaunch();
            if (Current == null || !string.Equals(Current.ProcessName, "Ascension", StringComparison.OrdinalIgnoreCase)) return;
            string path;
            var process = RelaunchProcess.Open(Current, out path);
            if (process == null) return;
            restoredCoAProcess = process;
            restoredCoAPath = path;
            explicitChoice = true;
        }

        internal WoWClientWindow FollowCoARelaunch(IList<WoWClientWindow> choices, int processCount)
        {
            if (Current != null || restoredCoAProcess == null) return Current;
            try
            {
                long exit;
                if (!RelaunchProcess.TryGetExitTime(restoredCoAProcess, out exit))
                {
                    ForgetCoARelaunch();
                    return null;
                }
                if (exit == 0) return null;
                if (processCount > 1) { ForgetCoARelaunch(); return null; }
                if (choices.Count != 1) return null;
                var next = choices[0];
                if (!string.Equals(next.ProcessName, "Ascension", StringComparison.OrdinalIgnoreCase)
                    || next.StartedUtcTicks <= exit) return null;
                string path;
                using (var process = RelaunchProcess.Open(next, out path))
                {
                    if (process == null || !string.Equals(path, restoredCoAPath, StringComparison.OrdinalIgnoreCase)) return null;
                }
                Select(next);
                return Current;
            }
            catch (System.ComponentModel.Win32Exception) { return null; }
            catch (InvalidOperationException) { return null; }
        }

        internal void Select(WoWClientWindow choice)
        {
            ForgetForeverRelaunch();
            ForgetCoARelaunch();
            Current = choice;
            explicitChoice = choice != null;
            explicitDeselection = choice == null;
            waitForChoice = choice == null;
            pinned = false;
        }

        // Continue monitoring an already spanned window if another client is subsequently opened.
        internal void Pin() { ForgetForeverRelaunch(); ForgetCoARelaunch(); pinned = true; }

        internal WoWClientWindow Resolve(IList<WoWClientWindow> choices, bool anyRecognizedProcess)
        {
            if (!anyRecognizedProcess && !explicitDeselection && restoredCoAProcess == null)
            {
                Current = null;
                explicitChoice = false;
                waitForChoice = pinned = false;
            }
            if (Current != null)
            {
                foreach (var choice in choices)
                {
                    if (!Current.SameWindow(choice)) continue;
                    if (!explicitChoice && !pinned && choices.Count > 1) break;
                    return Current = choice;
                }
                Current = null;
                waitForChoice = true;
            }
            if (choices.Count > 1) waitForChoice = true;
            if (!waitForChoice && choices.Count == 1) Current = choices[0];
            return Current;
        }

        internal static WoWClientWindow NextShownClient(WoWClientWindow previous, WoWClientWindow selected, bool anyRecognizedProcess)
        {
            if (selected != null) return selected;
            return anyRecognizedProcess ? previous : null;
        }

        internal static string PickerPrompt(IList<WoWClientWindow> choices, WoWClientWindow selected, WoWClientWindow lastShownClient)
        {
            if (selected != null) return Loc.T("No client selected");
            bool lost = lastShownClient != null;
            bool replaced = false;
            if (lost && choices != null)
            {
                for (int i = 0; i < choices.Count; i++)
                {
                    if (choices[i].SameWindow(lastShownClient)) { lost = false; break; }
                    if (choices[i].SameProcess(lastShownClient)) replaced = true;
                }
            }
            int count = choices == null ? 0 : choices.Count;
            return replaced ? Loc.T("Window replaced · select PID ") + lastShownClient.Pid + Loc.T(" to span again")
                : lost ? "PID " + lastShownClient.Pid + Loc.T(" closed · choose a client")
                : count == 0 ? Loc.T("Waiting for a WoW window…")
                : Loc.T("Choose a WoW client (") + count + Loc.T(" available)");
        }
    }

    internal static class CompanionTiming
    {
        internal static decimal AutoSpanDelay(string processName, string savedDelay)
        {
            if (savedDelay != null) return PreferenceFile.Delay(savedDelay);
            // CoA reads the window observation during its first addon load.
            return string.Equals(processName, "Ascension", StringComparison.OrdinalIgnoreCase) ? 0 : 15;
        }
    }

    internal static class CompanionDefaults
    {
        // Automatic window movement is opt-in so a first launch cannot unexpectedly
        // rearrange a player's WoW window before the selected displays are reviewed.
        internal const bool AutoSpanOnLaunch = false;
    }

    internal static class SpanPreflight
    {
        internal const string Setting = "ConfirmBeforeSpan";
        internal enum Pressure { Unknown, Normal, Low, Critical }
        internal enum Readiness { Proceed, Confirm, WaitForUser }

        internal static bool Ask(Dictionary<string, string> settings)
        {
            string value;
            return !settings.TryGetValue(Setting, out value)
                || !string.Equals(value, "False", StringComparison.OrdinalIgnoreCase);
        }

        internal static Readiness BeforeSpan(Dictionary<string, string> settings, bool manual, bool recovery)
        {
            if (!Ask(settings) || (!manual && recovery)) return Readiness.Proceed;
            return manual ? Readiness.Confirm : Readiness.WaitForUser;
        }

        // Windows system commit, in pages. No process handle or per-app data.
        [StructLayout(LayoutKind.Sequential)]
        private struct PerformanceInfo
        {
            internal uint Size;
            internal UIntPtr CommitTotal, CommitLimit, CommitPeak, PhysicalTotal, PhysicalAvailable,
                SystemCache, KernelTotal, KernelPaged, KernelNonpaged, PageSize;
            internal uint HandleCount, ProcessCount, ThreadCount;
        }

        [DllImport("psapi.dll", ExactSpelling = true)]
        private static extern bool GetPerformanceInfo(out PerformanceInfo info, uint size);

        internal static Pressure Classify(ulong total, ulong limit, ulong pageSize)
        {
            if (limit == 0 || pageSize == 0) return Pressure.Unknown;
            if (total >= limit) return Pressure.Critical;
            // Provisional warning thresholds. Windows may grow its commit limit.
            ulong pages = limit - total;
            if (pages > ulong.MaxValue / pageSize) return Pressure.Unknown;
            ulong bytes = pages * pageSize;
            return bytes < (2UL << 30) ? Pressure.Critical : bytes < (4UL << 30) ? Pressure.Low : Pressure.Normal;
        }

        internal static Pressure Read()
        {
            try
            {
                PerformanceInfo info;
                if (GetPerformanceInfo(out info, (uint)Marshal.SizeOf(typeof(PerformanceInfo))))
                    return Classify(info.CommitTotal.ToUInt64(), info.CommitLimit.ToUInt64(), info.PageSize.ToUInt64());
            }
            catch (DllNotFoundException) { }
            catch (EntryPointNotFoundException) { }
            return Pressure.Unknown;
        }

        internal static bool Warn(Pressure pressure)
        {
            return pressure == Pressure.Critical || pressure == Pressure.Low;
        }

        internal static bool AllowMemory(bool manual, Func<Pressure> read, Func<Pressure, DialogResult> prompt)
        {
            Pressure pressure = read();
            if (!manual) return pressure != Pressure.Critical;
            if (!Warn(pressure)) return true;
            // Check again refreshes the warning. Only a deliberate confirmation proceeds.
            while (true)
            {
                DialogResult answer = prompt(pressure);
                if (answer != DialogResult.Retry) return answer == DialogResult.OK;
                pressure = read();
            }
        }

        internal static string LowMemoryAdvice { get { return Loc.T("Windows is low on memory. Save your work and close unused apps before trying again."); } }
    }

    internal static class AutoSpanAttemptPolicy
    {
        private const string TrialHoldPrefix = "UnconfirmedLayoutTrial.";
        internal static string TrialHoldKey(MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays)
        {
            return TrialHoldPrefix + CustomAutoSpan.Fingerprint(plan, displays);
        }

        internal static bool SaveManualConfirmation(string path, Dictionary<string, string> settings,
            MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays, string trialKey = null)
        {
            string fingerprint = CustomAutoSpan.Fingerprint(plan, displays);
            // CoA can pad the applied game window. The hold belongs to the desk
            // arrangement reviewed before padding, while auto-span uses the applied layout.
            string key = trialKey ?? TrialHoldPrefix + fingerprint;
            string previous;
            bool recordCustom = plan.IsCustom &&
                (!settings.TryGetValue(CustomAutoSpan.SettingKey, out previous) || previous != fingerprint);
            if (!settings.ContainsKey(key) && !recordCustom) return false;
            var confirmed = new Dictionary<string, string>(settings, settings.Comparer);
            confirmed.Remove(key);
            if (recordCustom) confirmed[CustomAutoSpan.SettingKey] = fingerprint;
            PreferenceFile.Write(path, confirmed);
            settings.Remove(key);
            if (recordCustom) settings[CustomAutoSpan.SettingKey] = fingerprint;
            return recordCustom;
        }

        internal static bool ShouldAttempt(bool monitoring, bool enabled, bool addonInstalled,
            bool displayPlanReady, bool alreadySpanned, bool explicitlyRestored, bool previousFailure)
        {
            return monitoring && enabled && addonInstalled && displayPlanReady
                && !alreadySpanned && !explicitlyRestored && !previousFailure;
        }
    }

    // Auto-span for custom layouts (a custom workspace, secondary area, workspace regions or a flexible layout).
    // These were manual-only. They may now span automatically, but only once that exact layout has been spanned
    // by hand on the same monitors: a manual Span WoW Now records the layout's fingerprint, and an automatic span
    // goes ahead only while the fingerprint still matches. Editing, loading or switching layouts, or a monitor
    // being moved, changed or disconnected, changes it, so the next launch waits for one manual span again.
    internal static class CustomAutoSpan
    {
        internal const string SettingKey = "CustomAutoSpanKey";

        internal static string Fingerprint(MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays)
        {
            if (plan == null || displays == null) return null;
            string layout = CompanionTopologyBridge.LayoutKey(plan, displays);
            var sizes = new List<string>();
            foreach (var display in displays) sizes.Add(display.StableId + "@" + display.Bounds.ToString());
            sizes.Sort(StringComparer.Ordinal);
            using (var sha = SHA256.Create())
            {
                byte[] hash = sha.ComputeHash(Encoding.UTF8.GetBytes(layout + "\n" + string.Join(";", sizes.ToArray())));
                return BitConverter.ToString(hash).Replace("-", "");
            }
        }

        // null: go ahead. Otherwise the reason the automatic span is skipped.
        internal static string Refusal(bool custom, bool manual, bool graphicsRecovery, string recorded, string current)
        {
            if (!custom || manual) return null;
            if (graphicsRecovery) return Loc.T("Custom regions are manual-only for graphics recovery. Click Span WoW Now.");
            if (string.IsNullOrEmpty(recorded) || !string.Equals(recorded, current, StringComparison.Ordinal))
                return Loc.T("Auto-span skipped: this custom layout has not been spanned by hand on the current monitors yet ")
                    + Loc.T("(or the layout or a monitor changed since). Click Span WoW Now once; later launches will auto-span it.");
            return null;
        }
    }

    internal static class ProcessPathResolver
    {
        internal static string Get(Process process)
        {
            string diagnostic;
            return Get(process, out diagnostic);
        }

        internal static string Get(Process process, out string diagnostic)
        {
            diagnostic = null;
            if (process == null) return null;
            try
            {
                using (var handle = NativeMethods.OpenProcess(
                    NativeMethods.PROCESS_QUERY_LIMITED_INFORMATION, false, process.Id))
                {
                    if (!handle.IsInvalid) return Get(handle, out diagnostic);
                    diagnostic = "OpenProcess failed with Windows error " + Marshal.GetLastWin32Error() + ".";
                }
            }
            catch (Exception ex)
            {
                diagnostic = ex.GetType().Name + ": " + ex.Message;
            }
            return null;
        }

        internal static string Get(SafeProcessHandle handle, out string diagnostic)
        {
            diagnostic = null;
            int size = 32768;
            var path = new StringBuilder(size);
            if (NativeMethods.QueryFullProcessImageName(handle, 0, path, ref size)) return path.ToString();
            diagnostic = "QueryFullProcessImageName failed with Windows error " + Marshal.GetLastWin32Error() + ".";
            return null;
        }
    }

    internal static class ForeverStateBridge
    {
        private const int MaxSavedVariablesBytes = 16 * 1024 * 1024;

        private static bool IsForeverInstallation(string wowDir)
        {
            bool found = false;
            try
            {
                foreach (string executable in Directory.GetFiles(wowDir, "*.exe"))
                {
                    string name = Path.GetFileName(executable);
                    if (!Array.Exists(WoWClientWindow.ProcessNames,
                        known => string.Equals(known + ".exe", name, StringComparison.OrdinalIgnoreCase))) continue;
                    if (string.Equals(name, "Ascension.exe", StringComparison.OrdinalIgnoreCase)) return false;
                    // Forever 1.60.1.70532 stores 160.1.7053.2 in the fixed
                    // resource. The FileVersion string contains the game version.
                    Version version;
                    if (!Version.TryParse(FileVersionInfo.GetVersionInfo(executable).FileVersion, out version)
                        || version.Major != 1 || version.Minor < 60 || version.Minor >= 70)
                        return false;
                    found = true;
                }
            }
            catch (IOException) { return false; }
            catch (UnauthorizedAccessException) { return false; }
            catch (System.ComponentModel.Win32Exception) { return false; }
            return found;
        }

        private static string ReadValidated(string path, string variable)
        {
            if (!File.Exists(path)) return null;
            var info = new FileInfo(path);
            if (info.Length <= 0 || info.Length > MaxSavedVariablesBytes) return null;
            string text = File.ReadAllText(path);
            if (text.IndexOf('\0') >= 0) return null;
            text = text.TrimStart('\uFEFF', '\r', '\n', ' ', '\t');
            if (!text.StartsWith(variable + " =", StringComparison.Ordinal)) return null;
            return text.TrimEnd() + Environment.NewLine;
        }

        private static string NewestValid(IEnumerable<string> paths, string variable)
        {
            string newest = null;
            DateTime newestWrite = DateTime.MinValue;
            foreach (string path in paths)
            {
                string valid;
                try { valid = ReadValidated(path, variable); }
                catch (IOException) { continue; }
                catch (UnauthorizedAccessException) { continue; }
                if (valid == null) continue;
                DateTime write = File.GetLastWriteTimeUtc(path);
                if (newest == null || write > newestWrite)
                {
                    newest = path;
                    newestWrite = write;
                }
            }
            return newest;
        }

        private static string Hash(string value)
        {
            using (var sha = SHA256.Create())
            {
                byte[] digest = sha.ComputeHash(Encoding.UTF8.GetBytes(value));
                var result = new StringBuilder(digest.Length * 2);
                foreach (byte b in digest) result.Append(b.ToString("x2"));
                return result.ToString();
            }
        }

        internal static bool TryRefresh(string wowDir, out string message)
        {
            message = Loc.T("Forever recovery bridge was not updated.");
            if (string.IsNullOrEmpty(wowDir) || !Directory.Exists(wowDir))
            {
                message = Loc.T("Forever recovery skipped: WoW directory unavailable.");
                return false;
            }

            if (!IsForeverInstallation(wowDir))
            {
                message = Loc.T("Forever recovery skipped: this installation could not be identified as Forever.");
                return false;
            }

            string accountRoot = Path.Combine(wowDir, "WTF", "Account");
            string addonCore = Path.Combine(wowDir, "Interface", "AddOns", "Offhand", "Core");
            if (!Directory.Exists(accountRoot) || !Directory.Exists(addonCore))
            {
                message = Loc.T("Forever recovery skipped: Offhand or WTF directory unavailable.");
                return false;
            }

            string[] all;
            try { all = Directory.GetFiles(accountRoot, "Offhand.lua", SearchOption.AllDirectories); }
            catch (IOException ex) { message = Loc.T("Forever recovery cannot scan SavedVariables: ") + ex.Message; return false; }
            catch (UnauthorizedAccessException ex) { message = Loc.T("Forever recovery cannot scan SavedVariables: ") + ex.Message; return false; }

            var accountFiles = new List<string>();
            foreach (string path in all)
            {
                var savedVariables = Directory.GetParent(path);
                var account = savedVariables == null ? null : savedVariables.Parent;
                if (savedVariables != null && account != null &&
                    savedVariables.Name.Equals("SavedVariables", StringComparison.OrdinalIgnoreCase) &&
                    account.Parent != null && account.Parent.FullName.Equals(accountRoot, StringComparison.OrdinalIgnoreCase))
                    accountFiles.Add(path);
            }

            string accountPath = NewestValid(accountFiles, "OffhandDB");
            if (accountPath == null)
            {
                message = Loc.T("Forever recovery skipped: no valid account Offhand.lua found.");
                return false;
            }

            DirectoryInfo accountDirectory = Directory.GetParent(accountPath).Parent;
            var characterFiles = new List<string>();
            foreach (string path in all)
            {
                if (!path.StartsWith(accountDirectory.FullName + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase)) continue;
                var savedVariables = Directory.GetParent(path);
                var character = savedVariables == null ? null : savedVariables.Parent;
                var realm = character == null ? null : character.Parent;
                if (savedVariables == null || !savedVariables.Name.Equals("SavedVariables", StringComparison.OrdinalIgnoreCase)
                    || realm == null || realm.Parent == null
                    || !realm.Parent.FullName.Equals(accountDirectory.FullName, StringComparison.OrdinalIgnoreCase)) continue;
                characterFiles.Add(path);
            }
            // Keep every character separate. The most recently played character
            // is not necessarily the next character the player will enter.
            characterFiles.Sort(StringComparer.OrdinalIgnoreCase);
            var records = new List<string>();
            foreach (string characterPath in characterFiles)
            {
                string characterText;
                try { characterText = ReadValidated(characterPath, "OffhandCharDB"); }
                catch (IOException) { continue; }
                catch (UnauthorizedAccessException) { continue; }
                if (characterText == null) continue;
                records.Add(characterText);
            }

            string accountText = ReadValidated(accountPath, "OffhandDB");
            if (accountText == null)
            {
                message = Loc.T("Forever recovery skipped: SavedVariables changed while being read.");
                return false;
            }

            int characterCount = records.Count;
            // Match Beta 7's content ID. Upgrading the writer alone must never
            // re-arm a recovery snapshot that the addon already consumed.
            var payload = new StringBuilder(accountText).Append("\n")
                .Append("OffhandForeverCharacterRecovery = { schema = 1, characters = {} }\r\n");
            foreach (string record in records)
                payload.Append("do\r\nlocal OffhandCharDB\r\n").Append(record)
                    .Append("table.insert(OffhandForeverCharacterRecovery.characters, OffhandCharDB)\r\nend\r\n");
            string version = Hash(payload.ToString());

            // Keep the schema 1 character array unchanged. Never add the library
            // to a character record, which can become live SavedVariables.
            payload.Clear().Append("OffhandForeverCharacterRecovery = { schema = 1, characters = {}, layouts = {} }\r\n")
                .Append("local recovery = OffhandForeverCharacterRecovery\r\n")
                .Append("local function addCharacter(character, library)\r\n")
                .Append("if type(character) ~= \"table\" then return end\r\n")
                .Append("table.insert(recovery.characters, character)\r\n")
                .Append("local id = character.characterGUID\r\n")
                .Append("if type(id) ~= \"string\" or id == \"\" then return end\r\n")
                .Append("if recovery.layouts[id] == nil and type(library) == \"table\" and library.guid == id then\r\n")
                .Append("recovery.layouts[id] = library\r\n")
                .Append("else recovery.layouts[id] = false end\r\n") // Missing or duplicate owner.
                .Append("end\r\n");
            foreach (string record in records)
                payload.Append("do\r\nlocal OffhandCharDB, OffhandLayoutDB\r\n").Append(record)
                    .Append("addCharacter(OffhandCharDB, OffhandLayoutDB)\r\nend\r\n");
            string generated =
                "-- Generated by Offhand Companion from Forever SavedVariables while WoW was closed.\r\n" +
                "local interfaceVersion = select(4, GetBuildInfo())\r\n" +
                "if interfaceVersion >= 16000 and interfaceVersion < 17000 then\r\n" +
                "OffhandForeverStateBridgeVersion = \"" + version + "\"\r\n" +
                "local recoveryCVar = \"offhandForeverRecoveryVersion\"\r\n" +
                "local register = RegisterCVar or (C_CVar and C_CVar.RegisterCVar)\r\n" +
                "local getter = GetCVar or (C_CVar and C_CVar.GetCVar)\r\n" +
                "if register then pcall(register, recoveryCVar, \"\") end\r\n" +
                "local consumed = getter and tostring(getter(recoveryCVar) or \"\") == OffhandForeverStateBridgeVersion\r\n" +
                "if not consumed then\r\n" +
                accountText + payload.ToString() +
                // Older addons can still recover a positively identified record.
                // If player identity is not yet available, leave disk data alone.
                "local guid = UnitGUID and UnitGUID(\"player\")\r\n" +
                "if type(guid) == \"string\" and guid ~= \"\" then\r\n" +
                "if OffhandCharDB == nil and OffhandLayoutDB == nil and recovery.layouts[guid] then\r\n" +
                "OffhandLayoutDB = recovery.layouts[guid]\r\nend\r\n" +
                "for _, character in ipairs(OffhandForeverCharacterRecovery.characters) do\r\n" +
                "if type(character) == \"table\" and character.characterGUID == guid then OffhandCharDB = character; break end\r\n" +
                "end\r\nend\r\nend\r\nend\r\n";
            string target = Path.Combine(addonCore, "ForeverState.lua");
            try
            {
                if (File.Exists(target) && File.ReadAllText(target) == generated)
                {
                    message = Loc.T("Forever recovery snapshot is current.");
                    return true;
                }
                string temporary = target + ".tmp." + Process.GetCurrentProcess().Id;
                File.WriteAllText(temporary, generated, new UTF8Encoding(false));
                try
                {
                    if (File.Exists(target))
                        File.Replace(temporary, target, target + ".bak", true);
                    else
                        File.Move(temporary, target);
                }
                finally
                {
                    if (File.Exists(temporary)) File.Delete(temporary);
                }
                message = Loc.T("Forever recovery snapshot updated from ") +
                    accountDirectory.Name + " (" + characterCount + Loc.T(" character records).");
                return true;
            }
            catch (IOException ex) { message = Loc.T("Forever recovery cannot update addon state: ") + ex.Message; return false; }
            catch (UnauthorizedAccessException ex) { message = Loc.T("Forever recovery cannot update addon state: ") + ex.Message; return false; }
        }
    }

    // Tell the Shell about the real WoW HWND rather than changing global
    // taskbar preferences, hiding Explorer windows, or making WoW topmost.
    // The Shell owns focus-dependent taskbar ordering and removes the marking
    // when the HWND is destroyed. It can outlive the Companion, like the span.
    internal static class TaskbarPresentation
    {
        [ComImport, Guid("602D4995-B13A-429B-A66E-1935E44F4317"),
            InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface ITaskbarList2
        {
            [PreserveSig] int HrInit();
            [PreserveSig] int AddTab(IntPtr window);
            [PreserveSig] int DeleteTab(IntPtr window);
            [PreserveSig] int ActivateTab(IntPtr window);
            [PreserveSig] int SetActiveAlt(IntPtr window);
            [PreserveSig] int MarkFullscreenWindow(IntPtr window, [MarshalAs(UnmanagedType.Bool)] bool fullscreen);
        }

        internal static bool TrySetFullscreen(IntPtr window, bool fullscreen, out string failure)
        {
            failure = null;
            uint owner;
            if (window == IntPtr.Zero || NativeMethods.GetWindowThreadProcessId(window, out owner) == 0)
            {
                failure = Loc.T("The target window is no longer available.");
                return false;
            }
            object instance = null;
            try
            {
                instance = Activator.CreateInstance(Type.GetTypeFromCLSID(
                    new Guid("56FDF344-FD6D-11D0-958A-006097C9A090"), true));
                var taskbar = (ITaskbarList2)instance;
                Marshal.ThrowExceptionForHR(taskbar.HrInit());
                Marshal.ThrowExceptionForHR(taskbar.MarkFullscreenWindow(window, fullscreen));
                return true;
            }
            catch (Exception ex)
            {
                // Unsupported shells (including some Wine environments) must
                // retain the existing span/Restore behavior without a modal.
                failure = ex.Message;
                return false;
            }
            finally
            {
                if (instance != null && Marshal.IsComObject(instance))
                    try { Marshal.FinalReleaseComObject(instance); } catch { }
            }
        }
    }

    public static class NativeMethods
    {
        public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

        [StructLayout(LayoutKind.Sequential)]
        public struct RECT
        {
            public int Left;
            public int Top;
            public int Right;
            public int Bottom;
            public int Width { get { return Right - Left; } }
            public int Height { get { return Bottom - Top; } }
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct WINDOWPLACEMENT
        {
            public int length, flags, showCmd;
            public Point ptMinPosition, ptMaxPosition;
            public RECT rcNormalPosition;
        }

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool GetWindowPlacement(IntPtr hWnd, ref WINDOWPLACEMENT placement);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool SetWindowPlacement(IntPtr hWnd, ref WINDOWPLACEMENT placement);

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct DISPLAY_DEVICE
        {
            public int cb;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
            public int StateFlags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
        }

        [DllImport("user32.dll")]
        public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

        [DllImport("user32.dll")]
        public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern int GetClassName(IntPtr hWnd, StringBuilder className, int capacity);

        [DllImport("user32.dll")]
        public static extern IntPtr GetForegroundWindow();

        [DllImport("user32.dll")]
        private static extern uint GetDpiForWindow(IntPtr hWnd);

        internal static uint ReadWindowDpi(IntPtr window)
        {
            try { return GetDpiForWindow(window); }
            catch (EntryPointNotFoundException) { return 0; }
        }

        [DllImport("user32.dll")]
        public static extern bool IsWindowVisible(IntPtr hWnd);

        [DllImport("user32.dll")]
        public static extern bool IsZoomed(IntPtr hWnd);

        [DllImport("user32.dll")]
        public static extern bool IsIconic(IntPtr hWnd);

        [DllImport("user32.dll")]
        public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

        [DllImport("user32.dll")]
        public static extern bool SetForegroundWindow(IntPtr hWnd);

        [DllImport("user32.dll")]
        public static extern int GetWindowLong(IntPtr hWnd, int nIndex);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);

        [DllImport("kernel32.dll")]
        public static extern void SetLastError(uint dwErrCode);

        [DllImport("kernel32.dll", SetLastError = true)]
        public static extern SafeProcessHandle OpenProcess(uint dwDesiredAccess, bool bInheritHandle, int dwProcessId);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        public static extern bool QueryFullProcessImageName(SafeProcessHandle hProcess, int dwFlags,
            StringBuilder lpExeName, ref int lpdwSize);

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        public static extern bool GetProcessTimes(SafeProcessHandle hProcess, out long creation, out long exit,
            out long kernel, out long user);

        [DllImport("kernel32.dll", SetLastError = true)]
        public static extern uint WaitForSingleObject(SafeProcessHandle hHandle, uint milliseconds);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

        [DllImport("user32.dll")]
        public static extern int SetWindowRgn(IntPtr hWnd, IntPtr hRgn, bool bRedraw);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern int GetWindowRgn(IntPtr hWnd, IntPtr hRgn);

        [DllImport("user32.dll")]
        public static extern bool GetClientRect(IntPtr hWnd, out RECT rect);

        [DllImport("user32.dll")]
        public static extern bool ClientToScreen(IntPtr hWnd, ref Point point);

        [DllImport("user32.dll")]
        public static extern bool IsHungAppWindow(IntPtr hWnd);

        [DllImport("gdi32.dll")]
        public static extern int GetRgnBox(IntPtr region, out RECT rect);

        [DllImport("gdi32.dll")]
        public static extern IntPtr CreateRectRgn(int nLeftRect, int nTopRect, int nRightRect, int nBottomRect);

        [DllImport("gdi32.dll")]
        public static extern int CombineRgn(IntPtr hrgnDest, IntPtr hrgnSrc1, IntPtr hrgnSrc2, int fnCombineMode);

        [DllImport("gdi32.dll")]
        public static extern bool DeleteObject(IntPtr hObject);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

        [DllImport("user32.dll")]
        public static extern int GetSystemMetrics(int nIndex);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern bool EnumDisplayDevices(string lpDevice, uint iDevNum,
            ref DISPLAY_DEVICE lpDisplayDevice, uint dwFlags);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr dpiContext);

        public const int GWL_STYLE = -16;
        public const int WS_CAPTION = 0x00C00000;
        public const int WS_POPUP = unchecked((int)0x80000000);
        public const int WS_THICKFRAME = 0x00040000;
        public const int WS_MINIMIZE = 0x20000000;
        public const int WS_MAXIMIZE = 0x01000000;
        public const uint SWP_NOZORDER = 0x0004;
        public const uint SWP_NOACTIVATE = 0x0010;
        public const uint SWP_FRAMECHANGED = 0x0020;
        public const uint SWP_SHOWWINDOW = 0x0040;
        public const int SW_RESTORE = 9;
        public const uint PROCESS_QUERY_LIMITED_INFORMATION = 0x1000;
        public const uint SYNCHRONIZE = 0x00100000;
        public const uint WAIT_OBJECT_0 = 0;
        public const uint WAIT_TIMEOUT = 0x102;

        internal static bool IsWrathGameWindowClass(string name)
        {
            return string.Equals(name, "GxWindowClass", StringComparison.OrdinalIgnoreCase)
                || string.Equals(name, "GxWindowClassD3d", StringComparison.OrdinalIgnoreCase)
                || string.Equals(name, "GxWindowClassD3d9Ex", StringComparison.OrdinalIgnoreCase)
                || string.Equals(name, "GxWindowClassOpenGl", StringComparison.OrdinalIgnoreCase);
        }

        internal static IntPtr GameWindowHandle(Process process, bool wrathWindow)
        {
            if (!wrathWindow) return process.MainWindowHandle;

            // Windows can report an input overlay as the process's main window.
            // Require one visible game-class window belonging to this client.
            int processId = process.Id;
            IntPtr found = IntPtr.Zero;
            var windowClass = new StringBuilder(256);
            bool completed = EnumWindows(delegate (IntPtr h, IntPtr p)
            {
                uint id;
                GetWindowThreadProcessId(h, out id);
                if (id == processId && IsWindowVisible(h)
                    && GetClassName(h, windowClass, windowClass.Capacity) > 0)
                {
                    if (!IsWrathGameWindowClass(windowClass.ToString())) return true;
                    if (found != IntPtr.Zero) return false;
                    found = h;
                }
                return true;
            }, IntPtr.Zero);
            return completed ? found : IntPtr.Zero;
        }
    }

    public class AddonStatus
    {
        public bool Installed;
        public string WowDir;
        public string Reason;
        internal string ReleaseTag;
        internal string Version;
        internal string SetupHint;
    }

    internal static class RemoteDesktop
    {
        internal enum State { Local, Unavailable, Active }

        internal const int SessionChange = 0x02B1;
        private const int CurrentSession = -1;
        private const int ConnectionState = 8;
        private const int ClientProtocolType = 16;
        private const short RdpProtocol = 2;
        private const int ActiveConnection = 0;

        [DllImport("wtsapi32.dll", ExactSpelling = true)]
        private static extern bool WTSQuerySessionInformationW(IntPtr server, int session, int infoClass,
            out IntPtr buffer, out uint bytes);

        [DllImport("wtsapi32.dll", ExactSpelling = true)]
        private static extern void WTSFreeMemory(IntPtr buffer);

        [DllImport("wtsapi32.dll", ExactSpelling = true)]
        private static extern bool WTSRegisterSessionNotification(IntPtr window, uint flags);

        [DllImport("wtsapi32.dll", ExactSpelling = true)]
        private static extern bool WTSUnRegisterSessionNotification(IntPtr window);

        private static int? ReadSessionValue(int infoClass, bool wide)
        {
            IntPtr buffer = IntPtr.Zero;
            try
            {
                uint bytes;
                if (!WTSQuerySessionInformationW(IntPtr.Zero, CurrentSession, infoClass, out buffer, out bytes)
                    || buffer == IntPtr.Zero || bytes < (wide ? 4 : 2)) return null;
                return wide ? Marshal.ReadInt32(buffer) : Marshal.ReadInt16(buffer);
            }
            catch (DllNotFoundException) { return null; }
            catch (EntryPointNotFoundException) { return null; }
            finally { if (buffer != IntPtr.Zero) WTSFreeMemory(buffer); }
        }

        internal static State Read()
        {
            int? protocol = ReadSessionValue(ClientProtocolType, false);
            if (protocol == RdpProtocol)
                return ReadSessionValue(ConnectionState, true) == ActiveConnection ? State.Active : State.Unavailable;
            return (protocol.HasValue && protocol != 0) || SystemInformation.TerminalServerSession
                ? State.Unavailable : State.Local;
        }

        internal static bool Register(IntPtr window)
        {
            try { return WTSRegisterSessionNotification(window, 0); } // NOTIFY_FOR_THIS_SESSION
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        internal static void Unregister(IntPtr window) { WTSUnRegisterSessionNotification(window); }

        internal static bool ConnectionChanged(int reason)
        {
            // Console/remote connect and disconnect, or session logoff.
            return (reason >= 1 && reason <= 4) || reason == 6;
        }

        internal static bool SameConnection(State state, bool registered, int confirmedGeneration, int currentGeneration,
            IList<MonitorSelection.Display> confirmed, IList<MonitorSelection.Display> current)
        {
            return state == State.Active && registered && confirmedGeneration == currentGeneration
                && MonitorSelection.SameDisplays(confirmed, current);
        }

        internal static MonitorSelection.Plan CreatePlan(IList<MonitorSelection.Display> displays, int mainhand, int workspace)
        {
            if (mainhand < 0 || workspace < 0 || mainhand == workspace
                || mainhand >= displays.Count || workspace >= displays.Count)
                throw new InvalidOperationException(Loc.T("Choose two different Remote Desktop displays."));
            string game = displays[mainhand].DeviceName;
            string other = displays[workspace].DeviceName;
            if (string.IsNullOrWhiteSpace(game) || string.IsNullOrWhiteSpace(other)
                || MonitorSelection.FindDisplay(displays, null, game) != mainhand
                || MonitorSelection.FindDisplay(displays, null, other) != workspace)
                throw new InvalidOperationException(Loc.T("Windows could not distinguish the selected Remote Desktop displays."));
            Rectangle gameBounds = displays[mainhand].Bounds;
            Rectangle workspaceBounds = displays[workspace].Bounds;
            if (gameBounds.Width <= 0 || gameBounds.Height <= 0 || workspaceBounds.Width <= 0
                || workspaceBounds.Height <= 0 || gameBounds.IntersectsWith(workspaceBounds))
                throw new InvalidOperationException(Loc.T("Choose two extended Remote Desktop displays with separate screen areas."));
            return MonitorSelection.CreatePlan(null, game + "|" + other, null, null, game, false, false, displays);
        }
    }

    // The dashboard handle can be recreated when it moves into or out of the
    // tray. Keep listening on a separate hidden window across those changes.
    internal sealed class RemoteDesktopWatcher : NativeWindow, IDisposable
    {
        private const int DisplayChange = 0x007E;
        private readonly Action changed;
        internal readonly bool Registered;

        internal RemoteDesktopWatcher(Action changed)
        {
            this.changed = changed;
            CreateHandle(new CreateParams());
            Registered = RemoteDesktop.Register(Handle);
        }

        protected override void WndProc(ref Message message)
        {
            if (message.Msg == DisplayChange || (message.Msg == RemoteDesktop.SessionChange
                && RemoteDesktop.ConnectionChanged(message.WParam.ToInt32())))
                changed();
            base.WndProc(ref message);
        }

        public void Dispose()
        {
            if (Handle == IntPtr.Zero) return;
            if (Registered) RemoteDesktop.Unregister(Handle);
            DestroyHandle();
        }
    }

    internal abstract class SpanTestPrompt : Form
    {
        private readonly TableLayoutPanel body;
        private readonly Font headingFont;
        private readonly Font emphasisFont;

        protected SpanTestPrompt(string title, string heading, string instruction)
        {
            Text = title;
            Icon = CompanionUi.AppIcon;
            StartPosition = FormStartPosition.CenterParent;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            AutoScaleDimensions = new SizeF(96, 96);
            AutoScaleMode = AutoScaleMode.Dpi;
            AutoSize = true;
            AutoSizeMode = AutoSizeMode.GrowAndShrink;
            MaximizeBox = MinimizeBox = false;
            ShowInTaskbar = false;
            Font = SystemFonts.MessageBoxFont;
            BackColor = SystemInformation.HighContrast ? SystemColors.Window : CompanionUi.Surface;
            ForeColor = SystemInformation.HighContrast ? SystemColors.WindowText : CompanionUi.Text;
            headingFont = new Font(Font.FontFamily, Font.SizeInPoints + 6, FontStyle.Bold);
            emphasisFont = new Font(Font, FontStyle.Bold);
            AccessibleDescription = instruction;

            body = new TableLayoutPanel { AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink,
                Dock = DockStyle.Fill, ColumnCount = 1, Padding = new Padding(24, 19, 24, 18) };
            Controls.Add(body);
            AddText(heading, headingFont, 6);
            AddText(instruction, Font, 16);
        }

        protected Label AddDetail(string text)
        {
            return AddText(text, emphasisFont, 16);
        }

        protected Label AddText(string text, Font font, int bottomMargin)
        {
            var label = new Label { Text = text, AutoSize = true, UseMnemonic = false,
                Font = font, MaximumSize = new Size(385, 0), Margin = new Padding(0, 0, 0, bottomMargin) };
            body.Controls.Add(label);
            return label;
        }

        protected void AddOption(CheckBox option)
        {
            option.AutoSize = true;
            option.Margin = new Padding(0, 0, 0, 16);
            body.Controls.Add(option);
        }

        protected void AddActions(string dismissText, string dismissDescription, string proceedText,
            string proceedDescription, Action proceed, bool allowRetry = false)
        {
            var actions = new FlowLayoutPanel { AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink,
                Anchor = AnchorStyles.Right, WrapContents = false, Margin = Padding.Empty };
            var dismiss = new Button { Text = dismissText, AutoSize = true, TabIndex = 0,
                AccessibleDescription = dismissDescription, DialogResult = DialogResult.Cancel, Margin = Padding.Empty };
            var accept = new Button { Text = proceedText, AutoSize = true, TabIndex = 1,
                AccessibleDescription = proceedDescription, Margin = new Padding(8, 0, 0, 0) };
            var buttons = new List<Button> { dismiss };
            if (allowRetry)
            {
                buttons.Add(new Button { Text = Loc.T("Check again"), AutoSize = true, TabIndex = 1,
                    DialogResult = DialogResult.Retry, Margin = new Padding(8, 0, 0, 0) });
                accept.TabIndex = 2;
            }
            buttons.Add(accept);
            foreach (Button button in buttons)
            {
                button.MinimumSize = new Size(96, 34);
                if (!SystemInformation.HighContrast) CompanionUi.StyleButton(button, button == accept);
                actions.Controls.Add(button);
            }
            accept.Click += (s, e) => proceed();
            body.Controls.Add(actions);
            CancelButton = dismiss;
            AcceptButton = dismiss;
            ActiveControl = dismiss;
        }

        protected override void Dispose(bool disposing)
        {
            base.Dispose(disposing);
            if (disposing) { headingFont.Dispose(); emphasisFont.Dispose(); }
        }
    }

    internal sealed class SpanReadyDialog : SpanTestPrompt
    {
        private readonly CheckBox skip = new CheckBox { Text = Loc.T("Don't ask again") };
        internal bool SkipNextTime { get { return DialogResult == DialogResult.OK && skip.Checked; } }

        internal SpanReadyDialog(WoWClientWindow client, bool trial)
            : base("Offhand Companion", Loc.T("Are you in-game and ready to span?"),
                Loc.T("Log in to a character with Offhand enabled and select Windowed in WoW's Graphics settings. ") +
                Loc.T("For first-time setup, type /offhand guide, choose Use Companion and wait for the guide to ask you to span."))
        {
            AddDetail(client.ToString());
            AddText(Loc.T("Cancel to leave WoW as it is. Auto-span waits for you unless you turn off this reminder. ") +
                Loc.T("You can turn it back on in the tray menu."), Font, 12);
            AddOption(skip);
            AddActions(Loc.T("Cancel"), Loc.T("Leave WoW unchanged."), trial ? Loc.T("Continue to test") : Loc.T("Confirm span"),
                Loc.T("I am in game and ready to continue."), () => DialogResult = DialogResult.OK);
        }
    }

    internal sealed class SpanMemoryDialog : SpanTestPrompt
    {
        internal SpanMemoryDialog(SpanPreflight.Pressure pressure)
            : base("Offhand Companion", SpanPreflight.Warn(pressure) ? Loc.T("Windows is low on memory")
                : pressure == SpanPreflight.Pressure.Normal ? Loc.T("Memory warning cleared") : Loc.T("Memory check unavailable"),
                SpanPreflight.Warn(pressure)
                    ? Loc.T("WoW may lose the span or reset its graphics. Save your work, close unused apps and check again.")
                    : Loc.T("You can continue with the span or cancel to leave WoW unchanged."))
        {
            AddDetail(pressure == SpanPreflight.Pressure.Critical ? Loc.T("Less than 2 GiB of Windows commit capacity remains.")
                : pressure == SpanPreflight.Pressure.Low ? Loc.T("Less than 4 GiB of Windows commit capacity remains.")
                : Loc.T("Companion checks system totals only."));
            AddActions(Loc.T("Cancel"), Loc.T("Leave WoW unchanged."), pressure == SpanPreflight.Pressure.Normal ? Loc.T("Continue") : Loc.T("Span anyway"),
                Loc.T("Proceed with this span."), () => DialogResult = DialogResult.OK, true);
        }
    }

    internal sealed class LayoutTrialReviewDialog : SpanTestPrompt
    {
        internal LayoutTrialReviewDialog(MonitorSelection.Plan plan, Size current, bool previewAim = false)
            : base(Loc.T("Test WoW Span"), Loc.T("Try this layout for ") + LayoutTrialDialog.DurationSeconds + Loc.T(" seconds"),
                Loc.T("WoW will return to its previous window unless you choose Keep span."))
        {
            AddDetail(DescribeLayout(plan, current));
            if (previewAim) AddDetail(ForeverControllerAim.Preview(plan));
            AddActions(Loc.T("&Cancel"), Loc.T("Leave the WoW window where it is."), Loc.T("&Start test"),
                Loc.T("Move WoW to the selected layout and start the countdown."), () => DialogResult = DialogResult.OK);
        }

        internal static string DescribeLayout(MonitorSelection.Plan plan, Size current)
        {
            var workspaceDisplays = new SortedSet<int>();
            if (plan.MultiRegion)
                foreach (var region in plan.Workspaces) workspaceDisplays.Add(region.DisplayIndex + 1);
            else workspaceDisplays.Add(plan.WorkspaceIndex + 1);
            string game = Loc.T("Mainhand (game) on display ") + (plan.MainhandIndex + 1);
            string panels = Loc.T("Offhand (panels) on ") + (workspaceDisplays.Count == 1 ? Loc.T("display ") : Loc.T("displays "))
                + string.Join(", ", workspaceDisplays);
            if (plan.SplitSingle && !plan.MultiRegion)
            {
                game += plan.GameOnLeft ? Loc.T(", left side") : Loc.T(", right side");
                panels += plan.GameOnLeft ? Loc.T(", right side") : Loc.T(", left side");
            }
            string size = string.Format("{0} × {1}", plan.Bounds.Width, plan.Bounds.Height);
            string dimensions = current.Width > 0 && current.Height > 0 && current != plan.Bounds.Size
                ? string.Format(Loc.T("WoW window   {0} × {1} now, {2} during the test"), current.Width, current.Height, size)
                : Loc.T("WoW window   ") + size;
            return game + "\r\n" + panels + "\r\n\r\n" + dimensions;
        }
    }

    internal sealed class LayoutTrialDialog : SpanTestPrompt
    {
        internal const int DurationSeconds = 20;
        private readonly Func<bool> layoutCurrent;
        private readonly Func<TimeSpan> elapsed;
        private readonly Action<string> restore;
        private readonly Timer timer = new Timer { Interval = 1000 };
        private readonly Label countdown;
        private string endReason;
        private bool settled;

        internal LayoutTrialDialog(Func<bool> layoutCurrent, Func<TimeSpan> elapsed, Action<string> restore)
            : base(Loc.T("Test WoW Span"), Loc.T("Does the WoW window fit?"),
                Loc.T("Choose Keep span to use this layout. If it's new, type /reload in WoW afterward."))
        {
            this.layoutCurrent = layoutCurrent;
            this.elapsed = elapsed;
            this.restore = restore;
            countdown = AddDetail(CountdownText(DurationSeconds));
            AddActions(Loc.T("&Undo"), Loc.T("Return WoW to its previous window now."), Loc.T("&Keep span"),
                Loc.T("Use this window layout for WoW and send it to the addon."), () => CheckLayout(true));
            Shown += (s, e) => { CheckLayout(false); if (DialogResult == DialogResult.None) timer.Start(); };
            timer.Tick += (s, e) => CheckLayout(false);
        }

        internal void CheckLayout(bool keep)
        {
            if (DialogResult != DialogResult.None) return;
            try
            {
                if (!layoutCurrent()) endReason = Loc.T("The display connection or selected WoW window changed.");
            }
            catch (Exception ex) { endReason = Loc.T("Could not verify the layout: ") + ex.Message; }
            int remaining = (int)Math.Ceiling(DurationSeconds - elapsed().TotalSeconds);
            if (remaining <= 0) endReason = Loc.T("The span test timed out.");
            if (endReason != null) Undo();
            else if (keep) DialogResult = DialogResult.OK;
            else countdown.Text = CountdownText(remaining);
        }

        private static string CountdownText(int remaining)
        {
            return string.Format(Loc.T("Returning to your previous window in {0} {1}."),
                remaining, remaining == 1 ? Loc.T("second") : Loc.T("seconds"));
        }

        internal bool Confirm(IWin32Window owner)
        {
            try
            {
                if (ShowDialog(owner) != DialogResult.OK || settled) return false;
                settled = true;
                return true;
            }
            finally { if (!settled) Undo(); }
        }

        internal void Undo()
        {
            if (settled) return;
            settled = true;
            if (!IsDisposed) DialogResult = DialogResult.Cancel;
            restore(endReason);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing) { timer.Dispose(); Undo(); }
            base.Dispose(disposing);
        }
    }

    internal sealed class RemoteDisplayDialog : Form
    {
        private readonly ComboBox mainhand = new ComboBox();
        private readonly ComboBox workspace = new ComboBox();

        internal int Mainhand { get { return mainhand.SelectedIndex; } }
        internal int Workspace { get { return workspace.SelectedIndex; } }

        internal RemoteDisplayDialog(IList<MonitorSelection.Display> displays)
        {
            Text = Loc.T("Confirm Remote Desktop displays");
            Icon = CompanionUi.AppIcon;
            StartPosition = FormStartPosition.CenterParent;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            AutoScaleMode = AutoScaleMode.Dpi;
            AutoSize = true;
            AutoSizeMode = AutoSizeMode.GrowAndShrink;
            ShowInTaskbar = false;
            MaximizeBox = false;
            MinimizeBox = false;

            var layout = new TableLayoutPanel { Dock = DockStyle.Fill, AutoSize = true, ColumnCount = 1, Padding = new Padding(12) };
            layout.Controls.Add(new Label { Text = Loc.T("Choose two screens for this Remote Desktop connection."),
                AutoSize = true });
            AddChoice(layout, mainhand, Loc.T("Mainhand (game)"), displays);
            AddChoice(layout, workspace, Loc.T("Offhand (workspace)"), displays);

            var actions = new FlowLayoutPanel { AutoSize = true, FlowDirection = FlowDirection.RightToLeft, Dock = DockStyle.Fill };
            var cancel = new Button { Text = Loc.T("Cancel"), AutoSize = true, DialogResult = DialogResult.Cancel };
            var span = new Button { Text = Loc.T("Span WoW"), AutoSize = true, Enabled = false, DialogResult = DialogResult.OK };
            actions.Controls.Add(cancel);
            actions.Controls.Add(span);
            layout.Controls.Add(actions);
            Controls.Add(layout);
            AcceptButton = span;
            CancelButton = cancel;
            mainhand.SelectedIndexChanged += (s, e) =>
            {
                if (displays.Count == 2 && Mainhand >= 0) workspace.SelectedIndex = 1 - Mainhand;
                span.Enabled = Mainhand >= 0 && Workspace >= 0 && Mainhand != Workspace;
            };
            workspace.SelectedIndexChanged += (s, e) => { span.Enabled = Mainhand >= 0 && Workspace >= 0 && Mainhand != Workspace; };
        }

        private static void AddChoice(TableLayoutPanel layout, ComboBox combo, string label,
            IList<MonitorSelection.Display> displays)
        {
            layout.Controls.Add(new Label { Text = label, AutoSize = true, Margin = new Padding(3, 8, 3, 0) });
            combo.AccessibleName = label;
            combo.DropDownStyle = ComboBoxStyle.DropDownList;
            combo.Width = 300;
            for (int i = 0; i < displays.Count; i++)
                combo.Items.Add(string.Format(Loc.T("Display {0}: {1}x{2}{3}"), i + 1,
                    displays[i].Bounds.Width, displays[i].Bounds.Height, displays[i].Primary ? Loc.T(" (Primary)") : ""));
            layout.Controls.Add(combo);
        }
    }

    // A small picture of the monitors, to scale: each display with its number and resolution, the game area
    // (Mainhand) in gold, the Offhand workspace(s) in teal, and a dashed outline round the whole span. Read
    // only: it draws the current selection and plan, and changes nothing.
    internal sealed class DisplayPreview : Control
    {
        internal static readonly Color GameFill = Color.FromArgb(68, 53, 29);
        internal static readonly Color WorkspaceFill = Color.FromArgb(17, 65, 68);
        internal static readonly Color DisplayFill = Color.FromArgb(28, 28, 34);
        internal static readonly Color Edge = Color.FromArgb(65, 52, 28);
        internal static readonly Color Gold = Color.FromArgb(145, 115, 55);
        internal static readonly Color Ink = Color.FromArgb(235, 230, 215);

        internal static readonly Color GameEdge = Color.FromArgb(235, 196, 115);
        internal static readonly Color WorkspaceEdge = Color.FromArgb(82, 201, 199);
        private static readonly Bitmap tour = LoadTour();
        internal static bool HasTour { get { return tour != null; } }

        private static Bitmap LoadTour()
        {
            using (Stream stream = typeof(DisplayPreview).Assembly.GetManifestResourceStream("Offhand.Companion.Resources.setup-tour.png"))
            {
                // Historical standalone builders have no artwork. Keep labelled roles usable.
                if (stream == null) return null;
                using (var atlas = new Bitmap(stream)) return new Bitmap(atlas);
            }
        }

        // Only a real proposal change gets a brief highlight. Display polling,
        // diagnostics and an unchanged preview do no animation work.
        internal Func<bool> AllowMotion;
        private Timer highlight;
        private const int TransitionMs = 290;
        private bool spanCue;
        private RectangleF fromGame, toGame;
        private readonly Stopwatch clock = new Stopwatch();
        private void StopHighlight()
        {
            if (highlight != null) highlight.Stop();
            clock.Reset();
        }

        private void HighlightChange(bool spanning, RectangleF before, RectangleF after)
        {
            StopHighlight();
            if (!Visible || AllowMotion == null || !AllowMotion()) return;
            spanCue = spanning;
            fromGame = before;
            toGame = after;
            if (highlight == null)
            {
                highlight = new Timer { Interval = 32 };
                highlight.Tick += (s, e) => {
                    if (clock.ElapsedMilliseconds >= TransitionMs || !Visible || AllowMotion == null || !AllowMotion()) StopHighlight();
                    Invalidate();
                };
            }
            clock.Restart();
            highlight.Start();
        }

        protected override void OnVisibleChanged(EventArgs e)
        {
            if (!Visible) StopHighlight();
            base.OnVisibleChanged(e);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing && highlight != null)
            {
                StopHighlight();
                highlight.Dispose();
                highlight = null;
            }
            base.Dispose(disposing);
        }

        internal sealed class Shape
        {
            internal RectangleF Area;
            internal string[] Titles;      // longest first; the first that fits is drawn
            internal string Detail;
            internal Color Fill;           // Color.Empty: a label only (a monitor's free desktop part)
            internal string Badge;         // a monitor's number, in its corner
            internal string Title { get { return Titles == null || Titles.Length == 0 ? "" : Titles[0]; } }
            internal bool SameDrawing(Shape other)
            {
                return Area == other.Area && Fill == other.Fill && Badge == other.Badge && Detail == other.Detail
                    && (Titles == other.Titles || Titles != null && other.Titles != null
                        && System.Linq.Enumerable.SequenceEqual(Titles, other.Titles));
            }
        }

        private List<MonitorSelection.Display> displays = new List<MonitorSelection.Display>();
        private MonitorSelection.Plan plan;
        private List<Shape> drawnShapes;
        private RectangleF drawnSpan;
        private Size drawingSize;

        internal DisplayPreview()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer
                | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            BackColor = Color.FromArgb(14, 14, 17);
        }

        internal void SetLayout(List<MonitorSelection.Display> current, MonitorSelection.Plan currentPlan)
        {
            displays = current ?? new List<MonitorSelection.Display>();
            bool changing = plan != null && currentPlan != null && drawnShapes != null && drawingSize == ClientSize;
            var oldGame = Role(drawnShapes, GameFill);
            var oldWorkspace = Role(drawnShapes, WorkspaceFill);
            plan = currentPlan;
            if (UpdateDrawing())
            {
                var game = Role(drawnShapes, GameFill);
                // Show travel only for a real role exchange, never for a resize or a new display.
                bool swapped = game == oldWorkspace && oldGame == Role(drawnShapes, WorkspaceFill);
                if (changing) HighlightChange(false, swapped ? oldGame : game, game);
                else StopHighlight();
                Invalidate();
            }
        }

        private static RectangleF Role(List<Shape> shapes, Color fill)
        {
            if (shapes != null)
                foreach (var shape in shapes) if (shape.Fill == fill) return shape.Area;
            return RectangleF.Empty;
        }

        // The outline is the proposed span. Previewing it never touches the WoW window.
        internal void PreviewSpan()
        {
            var game = Role(drawnShapes, GameFill);
            if (game.Width > 0 && drawnSpan.Width > 0 && game != drawnSpan)
                HighlightChange(true, game, game);
        }

        private bool UpdateDrawing()
        {
            RectangleF span;
            var shapes = Shapes(displays, plan, ClientSize, out span);
            bool same = drawnShapes != null && drawnSpan == span && drawnShapes.Count == shapes.Count;
            for (int i = 0; same && i < shapes.Count; i++)
                same = drawnShapes[i].SameDrawing(shapes[i]);
            drawingSize = ClientSize;
            drawnSpan = span;
            drawnShapes = shapes;
            return !same;
        }

        // The scale and offset that fit every display (and the span) in a box, with a margin.
        internal static float Fit(IList<Rectangle> rects, Size box, int margin, out PointF origin)
        {
            origin = PointF.Empty;
            if (rects == null || rects.Count == 0 || box.Width <= 2 * margin || box.Height <= 2 * margin) return 0;
            Rectangle all = rects[0];
            foreach (var r in rects) all = Rectangle.Union(all, r);
            if (all.Width <= 0 || all.Height <= 0) return 0;
            float k = Math.Min((box.Width - 2f * margin) / all.Width, (box.Height - 2f * margin) / all.Height);
            origin = new PointF((box.Width - all.Width * k) / 2f - all.X * k, (box.Height - all.Height * k) / 2f - all.Y * k);
            return k;
        }

        internal static RectangleF Place(Rectangle r, float k, PointF origin)
        {
            return new RectangleF(origin.X + r.X * k, origin.Y + r.Y * k, r.Width * k, r.Height * k);
        }

        private static string Dims(Rectangle r) { return r.Width + "\u00d7" + r.Height; }

        // The widest part of a display left of or right of the areas on it (its free desktop), if any.
        internal static Rectangle FreePart(Rectangle display, List<Rectangle> areas)
        {
            int left = display.Right, right = display.Left;
            foreach (var a in areas)
            {
                Rectangle on = Rectangle.Intersect(display, a);
                if (on.Width <= 0 || on.Height <= 0) continue;
                left = Math.Min(left, on.Left);
                right = Math.Max(right, on.Right);
            }
            if (left >= right) return Rectangle.Empty;   // nothing on it
            int before = left - display.Left, after = display.Right - right;
            if (Math.Max(before, after) < display.Width / 8) return Rectangle.Empty;
            return before >= after ? new Rectangle(display.Left, display.Top, before, display.Height)
                : new Rectangle(right, display.Top, after, display.Height);
        }

        // What's drawn, in drawing order: the displays, the game and workspace areas over them, then labels
        // for the desktop parts left free.
        internal static List<Shape> Shapes(List<MonitorSelection.Display> displays, MonitorSelection.Plan plan, Size box,
            out RectangleF span)
        {
            span = RectangleF.Empty;
            var shapes = new List<Shape>();
            var rects = new List<Rectangle>();
            foreach (var d in displays) rects.Add(d.Bounds);
            if (plan != null && plan.Bounds.Width > 0) rects.Add(plan.Bounds);
            PointF origin;
            float k = Fit(rects, box, 6, out origin);
            if (k <= 0) return shapes;
            var areas = new List<Rectangle>();
            var areaShapes = new List<Shape>();
            if (plan != null)
            {
                if (plan.MainhandBounds.Width > 0)
                {
                    areas.Add(plan.MainhandBounds);
                    areaShapes.Add(new Shape { Area = Place(plan.MainhandBounds, k, origin), Titles = new[] { Loc.T("Mainhand (game)"), Loc.T("Game") },
                        Detail = Dims(plan.MainhandBounds), Fill = GameFill });
                }
                if (plan.MultiRegion)
                {
                    foreach (var w in plan.Workspaces)
                        if (w != null && w.Bounds.Width > 0)
                        {
                            areas.Add(w.Bounds);
                            areaShapes.Add(new Shape { Area = Place(w.Bounds, k, origin), Titles = new[] { Loc.T("Workspace ") + w.Id, w.Id },
                                Detail = Dims(w.Bounds), Fill = WorkspaceFill });
                        }
                }
                else if (plan.WorkspaceBounds.Width > 0)
                {
                    areas.Add(plan.WorkspaceBounds);
                    areaShapes.Add(new Shape { Area = Place(plan.WorkspaceBounds, k, origin), Titles = new[] { Loc.T("Offhand workspace"), Loc.T("Workspace"), "Offhand" },
                        Detail = Dims(plan.WorkspaceBounds), Fill = WorkspaceFill });
                }
                if (plan.Bounds.Width > 0) span = Place(plan.Bounds, k, origin);
            }
            var free = new List<Shape>();
            foreach (var d in displays)
            {
                string n = (d.Index + 1).ToString();
                bool covered = false;
                foreach (var a in areas)
                {
                    Rectangle on = Rectangle.Intersect(d.Bounds, a);
                    if (on.Width > 0 && on.Height > 0) covered = true;   // touching along an edge isn't on it
                }
                // a display with nothing on it: its own name and size; with areas on it: just its number badge
                shapes.Add(new Shape { Area = Place(d.Bounds, k, origin), Fill = DisplayFill, Badge = covered ? n : null,
                    Titles = covered ? null : new[] { Loc.T("Display ") + n, n }, Detail = covered ? null : Dims(d.Bounds) });
                if (covered)
                {
                    Rectangle part = FreePart(d.Bounds, areas);
                    if (part.Width > 0)
                        free.Add(new Shape { Area = Place(part, k, origin), Titles = new[] { Loc.T("Desktop"), "" }, Detail = Dims(part),
                            Fill = Color.Empty });
                }
            }
            shapes.AddRange(areaShapes);
            shapes.AddRange(free);
            return shapes;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            if (drawnShapes == null || drawingSize != ClientSize) { StopHighlight(); UpdateDrawing(); }
            float emphasis = clock.IsRunning ? Math.Max(0f, 1f - clock.ElapsedMilliseconds / (float)TransitionMs) : 0f;
            DrawShapes(e.Graphics, ClientRectangle, Font, drawnShapes, drawnSpan, emphasis);
            if (emphasis > 0) DrawCue(e.Graphics, fromGame, toGame, drawnSpan, spanCue, 1f - emphasis);
        }

        internal static void DrawCue(Graphics g, RectangleF from, RectangleF to, RectangleF span, bool spanning, float t)
        {
            if (t <= 0 || t >= 1 || span.Width < 16 || span.Height < 12 || from.Width <= 0 || to.Width <= 0) return;
            var k = t*t*(3 - 2*t);
            var alpha = (int)(255 * Math.Min(1, (1 - t)*4));
            if (spanning)
            {
                // Trace the outer border from the game area towards the proposed edges.
                float left = from.Left + (span.Left - from.Left)*k;
                float right = from.Right + (span.Right - from.Right)*k;
                float top = from.Top + (span.Top - from.Top)*k;
                float bottom = from.Bottom + (span.Bottom - from.Bottom)*k;
                using (var pen = new Pen(Color.FromArgb(alpha, GameEdge), 2))
                {
                    g.DrawLine(pen, left, span.Top, right, span.Top);
                    g.DrawLine(pen, left, span.Bottom, right, span.Bottom);
                    g.DrawLine(pen, span.Left, top, span.Left, bottom);
                    g.DrawLine(pen, span.Right, top, span.Right, bottom);
                }
            }
            else if (from != to)
            {
                // Travel along separate outside edges to keep text and number badges readable.
                float x = from.Left + from.Width/2, y = from.Top + from.Height/2;
                float dx = to.Left + to.Width/2 - x, dy = to.Top + to.Height/2 - y;
                using (var gold = new SolidBrush(Color.FromArgb(alpha, GameEdge)))
                using (var teal = new SolidBrush(Color.FromArgb(alpha, WorkspaceEdge)))
                {
                    if (Math.Abs(dx) >= Math.Abs(dy))
                    {
                        g.FillEllipse(gold, x + dx*k - 3, span.Top - 3, 6, 6);
                        g.FillEllipse(teal, x + dx*(1-k) - 3, span.Bottom - 3, 6, 6);
                    }
                    else
                    {
                        g.FillEllipse(gold, span.Left - 3, y + dy*k - 3, 6, 6);
                        g.FillEllipse(teal, span.Right - 3, y + dy*(1-k) - 3, 6, 6);
                    }
                }
            }
        }

        private static void Label(Graphics g, Shape shape, Rectangle box, Font title, Font detail, Color colour)
        {
            if (shape.Titles == null) return;
            string text = null;
            Size t = Size.Empty;
            foreach (var option in shape.Titles)
            {
                if (string.IsNullOrEmpty(option)) continue;
                Size measured = TextRenderer.MeasureText(option, title);
                if (measured.Width <= box.Width - 4 && measured.Height <= box.Height) { text = option; t = measured; break; }
            }
            if (text == null) return;
            Size dsz = string.IsNullOrEmpty(shape.Detail) ? Size.Empty : TextRenderer.MeasureText(shape.Detail, detail);
            bool both = dsz.Height > 0 && t.Height + dsz.Height <= box.Height - 2 && dsz.Width <= box.Width - 4;
            int top = box.Y + (box.Height - (both ? t.Height + dsz.Height : t.Height)) / 2;
            TextRenderer.DrawText(g, text, title, new Rectangle(box.X, top, box.Width, t.Height), colour,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.NoPrefix);
            if (both)
                TextRenderer.DrawText(g, shape.Detail, detail, new Rectangle(box.X, top + t.Height, box.Width, dsz.Height), colour,
                    TextFormatFlags.HorizontalCenter | TextFormatFlags.NoPrefix);
        }

        // The drawing itself (a separate step, so it can be drawn onto a picture too)
        internal static void Draw(Graphics g, Rectangle client, Font font, List<MonitorSelection.Display> displays,
            MonitorSelection.Plan plan)
        {
            RectangleF span;
            var shapes = Shapes(displays, plan, client.Size, out span);
            DrawShapes(g, client, font, shapes, span);
        }

        private static void DrawShapes(Graphics g, Rectangle client, Font font, List<Shape> shapes, RectangleF span, float emphasis = 0f)
        {
            g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            if (shapes.Count == 0)
            {
                TextRenderer.DrawText(g, Loc.T("No displays found."), font, client, Color.FromArgb(155, 145, 130),
                    TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
                return;
            }
            float unit = g.DpiX / 96f;
            var muted = Color.FromArgb(155, 145, 130);
            using (var title = new Font(font.FontFamily, 8.5f, FontStyle.Bold))
            using (var detail = new Font(font.FontFamily, 7.5f))
            using (var badgeFont = new Font(font.FontFamily, 7f, FontStyle.Bold))
            using (var edge = new Pen(Edge, 1))
            {
                foreach (var shape in shapes)
                {
                    RectangleF a = shape.Fill.IsEmpty ? shape.Area : RectangleF.Inflate(shape.Area, -1.5f * unit, -1.5f * unit);
                    if (a.Width < 2 || a.Height < 2) continue;
                    if (!shape.Fill.IsEmpty)
                    {
                        using (var fill = new SolidBrush(shape.Fill)) g.FillRectangle(fill, a);
                        bool game = shape.Fill == GameFill;
                        bool role = game || shape.Fill == WorkspaceFill;
                        if (role && tour != null && !SystemInformation.HighContrast && a.Width >= 24 && a.Height >= 18)
                        {
                            g.DrawImage(tour, a, new RectangleF(257, game ? 1 : 129, 254, 126), GraphicsUnit.Pixel);
                            using (var shade = new SolidBrush(Color.FromArgb(150, shape.Fill))) g.FillRectangle(shade, a);
                        }
                        if (role)
                        {
                            using (var rolePen = new Pen(game ? GameEdge : WorkspaceEdge, (1.5f + emphasis) * unit))
                                g.DrawRectangle(rolePen, a.X, a.Y, a.Width, a.Height);
                        }
                        else g.DrawRectangle(edge, a.X, a.Y, a.Width, a.Height);
                    }
                    Label(g, shape, Rectangle.Round(a), title, detail, shape.Fill.IsEmpty ? muted : Ink);
                }
                if (span.Width > 0)
                    using (var outline = new Pen(Gold, 1.5f * unit) { DashStyle = System.Drawing.Drawing2D.DashStyle.Dash })
                        g.DrawRectangle(outline, span.X + 0.5f, span.Y + 0.5f, span.Width - 1, span.Height - 1);
                // each monitor's number in its corner, over everything
                foreach (var shape in shapes)
                {
                    if (shape.Badge == null) continue;
                    Size b = TextRenderer.MeasureText(shape.Badge, badgeFont);
                    var spot = new RectangleF(shape.Area.X + 4 * unit, shape.Area.Y + 4 * unit, b.Width + 4 * unit, b.Height);
                    // only where there's room above the centred labels, so it never sits on top of one
                    if (spot.Right > shape.Area.Right || shape.Area.Height < 64 * unit) continue;
                    using (var back = new SolidBrush(Color.FromArgb(200, 12, 12, 14))) g.FillRectangle(back, spot);
                    using (var line = new Pen(Gold, 1)) g.DrawRectangle(line, spot.X, spot.Y, spot.Width, spot.Height);
                    TextRenderer.DrawText(g, shape.Badge, badgeFont, Rectangle.Round(spot), Ink,
                        TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix);
                }
            }
        }
    }

    public class CompanionForm : Form
    {
#if HDR_DPI_DIAGNOSTICS_TEST || GRAININESS_TEST || FOREVER_GRAPHICS_RECOVERY_TEST || RETAIL_GRAPHICS_RECOVERY_TEST || CLASSIC_GRAPHICS_RECOVERY_TEST
        internal const string BaseVersion = "2.1.2";
#elif RDP_TEST
        internal const string BaseVersion = "2.1.3";
#else
        internal const string BaseVersion = "2.1.9-beta.11";
#endif
#if UI_PREVIEW
        internal const string ReleaseLabel = "UI Preview 5";
        internal static readonly bool GraphicsRecoveryEnabled = false;
        internal static readonly bool RetailGraphicsRecoveryEnabled = false;
        internal static readonly bool ForeverGraphicsRecoveryEnabled = false;
#elif RDP_TEST
        internal const string ReleaseLabel = "Beta 6 RDP Test 1";
        internal static readonly bool GraphicsRecoveryEnabled = true;
        internal static readonly bool RetailGraphicsRecoveryEnabled = false;
        internal static readonly bool ForeverGraphicsRecoveryEnabled = false;
#elif HDR_DPI_DIAGNOSTICS_TEST
        internal const string ReleaseLabel = "Beta 20 HDR / DPI DIAGNOSTICS TEST 3";
        internal static readonly bool GraphicsRecoveryEnabled = false;
        internal static readonly bool RetailGraphicsRecoveryEnabled = false;
        internal static readonly bool ForeverGraphicsRecoveryEnabled = false;
#elif FOREVER_GRAPHICS_RECOVERY_TEST
        internal const string ReleaseLabel = "Beta 20 FOREVER GRAPHICS TEST 5";
        internal static readonly bool GraphicsRecoveryEnabled = true;
        internal static readonly bool RetailGraphicsRecoveryEnabled = false;
        internal static readonly bool ForeverGraphicsRecoveryEnabled = true;
#elif RETAIL_GRAPHICS_RECOVERY_TEST
        internal const string ReleaseLabel = "Beta 20 RETAIL GRAPHICS TEST 4";
        internal static readonly bool GraphicsRecoveryEnabled = true;
        internal static readonly bool RetailGraphicsRecoveryEnabled = true;
        internal static readonly bool ForeverGraphicsRecoveryEnabled = false;
#elif CLASSIC_GRAPHICS_RECOVERY_TEST
        internal const string ReleaseLabel = "Beta 20 CLASSIC GRAPHICS TEST 3";
        internal static readonly bool GraphicsRecoveryEnabled = true;
        internal static readonly bool RetailGraphicsRecoveryEnabled = false;
        internal static readonly bool ForeverGraphicsRecoveryEnabled = false;
#elif GRAININESS_TEST
        internal const string ReleaseLabel = "Beta 20";
        internal static readonly bool GraphicsRecoveryEnabled = false;
        internal static readonly bool RetailGraphicsRecoveryEnabled = false;
        internal static readonly bool ForeverGraphicsRecoveryEnabled = false;
#else
#if WARMANE_STEP4_TEST
        internal const string ReleaseLabel = "Warmane Step 4 Test 2";
#else
        internal const string ReleaseLabel = "";
#endif
        internal static readonly bool GraphicsRecoveryEnabled = true;
        internal static readonly bool RetailGraphicsRecoveryEnabled = false;
        internal static readonly bool ForeverGraphicsRecoveryEnabled = false;
#endif
        internal static readonly bool GraphicsRecoveryTestBuild =
#if FOREVER_GRAPHICS_RECOVERY_TEST || RETAIL_GRAPHICS_RECOVERY_TEST || CLASSIC_GRAPHICS_RECOVERY_TEST
            true;
#else
            false;
#endif
        internal static bool IsRecoveryClient(string wowDir, bool wrathWindow = false)
        {
            return !wrathWindow && GraphicsRecoveryEnabled && (GraphicsRecoveryTestBuild
                ? ClassicGraphicsRecovery.IsSupportedClient(wowDir, RecoveryClientScope)
                : ClassicGraphicsRecovery.IsProductionClient(wowDir));
        }
        internal static bool CanArmRecovery(string wowDir, bool monitoring, bool recoveryOperation,
            IntPtr handle, Size originalClient, Size target)
        {
            return IsRecoveryClient(wowDir) && monitoring && !recoveryOperation
                && handle != IntPtr.Zero && originalClient.Width > 0 && originalClient.Height > 0
                && target.Width > 0 && target.Height > 0 && originalClient != target;
        }
        private static string RecoveryScope { get { return !GraphicsRecoveryTestBuild ? "Graphics" : ForeverGraphicsRecoveryEnabled ? "Forever" : RetailGraphicsRecoveryEnabled ? "Retail" : "Classic"; } }
        private static ClassicGraphicsRecovery.ClientScope RecoveryClientScope { get {
            return ForeverGraphicsRecoveryEnabled ? ClassicGraphicsRecovery.ClientScope.Forever :
                RetailGraphicsRecoveryEnabled ? ClassicGraphicsRecovery.ClientScope.Retail : ClassicGraphicsRecovery.ClientScope.Classic;
        } }
        internal const string FullVersion = ReleaseLabel == "" ? BaseVersion : BaseVersion + " " + ReleaseLabel;
        internal static string LayoutApplyInstruction { get { return Loc.T("After changing Mainhand or layout, click Span WoW Now, then type /reload in WoW."); } }
        private static string FirstSetupSpanInstruction { get { return Loc.T("In the WoW setup guide, click Reload UI. Check Mainhand and confirm your layout."); } }
        internal static string ReloadLayoutInstruction { get { return FirstSetupSpanInstruction +
            Loc.T(" Later, use /reload only for a new, changed or unloaded layout."); } }

        // Warcraft Dark Interface Palette (Black / Dark Grey / Burnished Gold)
        private readonly Color cBg = Color.FromArgb(12, 12, 14);                // Obsidian black canvas (#0c0c0e)
        private readonly Color cCard = Color.FromArgb(20, 20, 24);              // Dark forged iron card (#141418)
        private readonly Color cBorder = Color.FromArgb(145, 115, 55);          // Burnished gold outer border (#917337)
        private readonly Color cBorderDim = Color.FromArgb(65, 52, 28);         // Antique bronze divider (#41341c)
        private readonly Color cText = Color.FromArgb(235, 230, 215);           // Warm parchment white (#ebe6d7)
        private readonly Color cMuted = Color.FromArgb(155, 145, 130);          // Weathered silver-grey (#9b9182)
        private readonly Color cGold = Color.FromArgb(240, 184, 54);            // Iconic Warcraft Gold (#f0b836)
        private readonly Color cGoldBright = Color.FromArgb(255, 215, 80);      // Luminous gold highlight (#ffd750)
        private readonly Color cBrass = Color.FromArgb(185, 145, 60);           // Warm brass trim (#b9913c)
        private readonly Color cGreen = Color.FromArgb(72, 204, 120);           // Active emerald green (#48cc78)
        private readonly Color cYellow = Color.FromArgb(240, 185, 55);          // Warning amber (#f0b937)
        private readonly Color cBtnBg = Color.FromArgb(28, 28, 34);             // Dark iron button (#1c1c22)
        private readonly Color cBtnPrimaryBg = Color.FromArgb(36, 30, 20);      // Dark bronze primary button (#241e14)
        private readonly Color cBtnDanger = Color.FromArgb(44, 16, 16);          // Dark ruby danger button (#2c1010)
        private readonly Color cLogBg = Color.FromArgb(8, 8, 10);               // Deepest obsidian log (#08080a)
        private readonly Color cLogText = Color.FromArgb(195, 190, 175);        // Parchment log text (#c3beaf)

        // UI Controls
        private ComboBox cmbWowClient;
        private WoWClientWindow lastShownClient;
        private Label lblWowStatus;
        private Label lblAddonStatus;
        private Label lblDisplayInfo;
        private Label lblColorModes;
        private DisplayPreview displayPreview, setupPreview;
        private Label setupPrompt;
        private Button swapDisplays, checkAddon;
        private Label lblColorWarning;
        private Label lblScaleInfo;
        private Label lblDisplayAlignment;
        private Label lblStatusSummary;
        private Label lblHeaderVersion;
        private Label lblHeaderTitle, lblHeaderTagline, lblHeaderSubtitle;
        private Panel spanGuidance, layoutNotice;
        private Label spanExpectation;
        private Label lblLayoutNotice, lblLayoutNoticeHeading;
        private Button btnDismissLayoutNotice;
        private int layoutNoticeProcessId;
        private bool layoutNoticeIsFailure;
        private Panel advancedPanel;
        private Button btnUseStandardLayout;
        private Panel statusPanel;
        private bool statusAutoExpandedForWarning;
        private Panel configurationPanel, diagnosticsPanel, activityPanel;
        private TableLayoutPanel dashboardNavigation;
        private Button setupTab, advancedTab;
        private bool advancedPage;
        private TutorialOverlay tutorialOverlay;
        private List<TutorialStep> tutorialSteps;
        private int tutorialIndex;
        private bool tutorialRendering, tutorialPreviousPage;
        private Point tutorialPreviousScroll;
        private Control tutorialPreviousFocus;
        private IButtonControl tutorialPreviousAccept;
        private Dictionary<Panel, bool> tutorialSections;
        private Panel tutorialCard;
        private Label tutorialProgress, tutorialTitle, tutorialBody;
        private Button tutorialBack, tutorialNext, tutorialSkip;
        private sealed class TutorialStep
        {
            internal string Title, Body;
            internal Control Target;
            internal TutorialStep(string title, string body, Control target)
            { Title = title; Body = body; Target = target; }
        }
        private sealed class TutorialOverlay : Panel
        {
            internal Bitmap Snapshot;
            internal Rectangle Highlight;
            internal float UiScale = 1;
            internal TutorialOverlay()
            {
                DoubleBuffered = true;
                BackColor = Color.FromArgb(12, 12, 15);
                AccessibleName = Loc.T("Companion tutorial");
            }
            protected override void OnPaint(PaintEventArgs e)
            {
                if (Snapshot != null) e.Graphics.DrawImageUnscaled(Snapshot, Point.Empty);
                using (var shade = new SolidBrush(Color.FromArgb(190, 0, 0, 0))) {
                    if (Highlight.IsEmpty) e.Graphics.FillRectangle(shade, ClientRectangle);
                    else {
                        var r = Highlight;
                        e.Graphics.FillRectangle(shade, 0, 0, Width, Math.Max(0,r.Top));
                        e.Graphics.FillRectangle(shade, 0, r.Bottom, Width, Math.Max(0,Height-r.Bottom));
                        e.Graphics.FillRectangle(shade, 0, r.Top, Math.Max(0,r.Left), r.Height);
                        e.Graphics.FillRectangle(shade, r.Right, r.Top, Math.Max(0,Width-r.Right), r.Height);
                    }
                }
                if (!Highlight.IsEmpty)
                    using (var pen = new Pen(Color.FromArgb(255, 189, 10), Math.Max(2,2*UiScale)))
                        e.Graphics.DrawRectangle(pen, Highlight.X, Highlight.Y, Math.Max(1,Highlight.Width-1), Math.Max(1,Highlight.Height-1));
                base.OnPaint(e);
            }
            protected override void Dispose(bool disposing)
            {
                if (disposing && Snapshot != null) { Snapshot.Dispose(); Snapshot = null; }
                base.Dispose(disposing);
            }
        }
        private const int DashboardActionHeight = 44;
        private sealed class DashboardSection
        {
            internal Panel Panel;
            internal Label Heading;
            internal Button Toggle;
            internal string Key;
            internal bool Expanded = true;
            internal bool CanCollapse = true;
        }
        private readonly Dictionary<Panel, DashboardSection> dashboardSections = new Dictionary<Panel, DashboardSection>();
        private TableLayoutPanel dashboardStack;
        private Panel dashboardScroll;
        private bool dashboardFitQueued;
        private TableLayoutPanel dashboardFooter;
        private Panel dashboardHeader;
        private bool layingOutDashboard;
        private string colorDiagnostics = Loc.T("Select a valid display plan to inspect color modes.");
        private string lastSpanBoundsFailure;
        private string lastColorDiagnostic;
        private Label lblAddonReason;
        private string lastAddonDiagnostic;
        private CheckBox chkAutoSpan;
        private NumericUpDown numDelaySpan;
        private bool refreshingSpanDelay;
        private decimal displayedDefaultSpanDelay = 15;
        private Label lblDelay;
        private CheckedListBox clbMonitors;
        private ComboBox cmbMainhand;
        private CheckBox chkSingleSplit;
        private ComboBox cmbSingleSide;
        private Button btnPartialSpan;
        private Button btnWorkspaceProfiles;
        private List<MonitorSelection.Display> uiDisplays;
        private bool refreshingDisplayControls;
        private int displaySelectionGeneration;

        private sealed class DisplayChoice
        {
            internal int Index;
            internal string DeviceName;
            internal string StableId;
            internal string Label;
            internal string DropDownLabel;
            public override string ToString() { return Label; }
        }

        private sealed class DisplayIdentifierForm : Form
        {
            internal DisplayIdentifierForm(MonitorSelection.Display display, string role,
                Color background, Color border, Color heading, Color text)
            {
                Text = Loc.T("Offhand Display Identifier");
                StartPosition = FormStartPosition.Manual;
                Bounds = display.Bounds;
                FormBorderStyle = FormBorderStyle.None;
                ShowInTaskbar = false;
                TopMost = true;
                BackColor = background;
                Opacity = 0.92;
                KeyPreview = true;
                Cursor = Cursors.Hand;

                var content = new TableLayoutPanel
                {
                    Dock = DockStyle.Fill,
                    BackColor = background,
                    ColumnCount = 1,
                    RowCount = 4,
                    Padding = new Padding(24)
                };
                content.RowStyles.Add(new RowStyle(SizeType.Percent, 28));
                content.RowStyles.Add(new RowStyle(SizeType.Percent, 30));
                content.RowStyles.Add(new RowStyle(SizeType.Percent, 24));
                content.RowStyles.Add(new RowStyle(SizeType.Percent, 18));

                var title = new Label
                {
                    Text = Loc.T("DISPLAY ") + (display.Index + 1),
                    Dock = DockStyle.Fill,
                    TextAlign = ContentAlignment.BottomCenter,
                    Font = new Font("Georgia", 48, FontStyle.Bold),
                    ForeColor = heading,
                    BackColor = background
                };
                var roleLabel = new Label
                {
                    Text = role,
                    Dock = DockStyle.Fill,
                    TextAlign = ContentAlignment.MiddleCenter,
                    Font = new Font("Segoe UI", 22, FontStyle.Bold),
                    ForeColor = text,
                    BackColor = background
                };
                string friendly = string.IsNullOrWhiteSpace(display.FriendlyName) ? "" : display.FriendlyName.Trim() + "  •  ";
                var details = new Label
                {
                    Text = string.Format(Loc.T("{0}{1} x {2}{3}"), friendly, display.Bounds.Width, display.Bounds.Height,
                        display.Primary ? Loc.T("  •  Windows primary display") : ""),
                    Dock = DockStyle.Fill,
                    TextAlign = ContentAlignment.TopCenter,
                    Font = new Font("Segoe UI", 14),
                    ForeColor = text,
                    BackColor = background
                };
                var hint = new Label
                {
                    Text = Loc.T("Closes automatically • Click to close now"),
                    Dock = DockStyle.Fill,
                    TextAlign = ContentAlignment.MiddleCenter,
                    Font = new Font("Segoe UI", 10),
                    ForeColor = border,
                    BackColor = background
                };

                content.Controls.Add(title, 0, 0);
                content.Controls.Add(roleLabel, 0, 1);
                content.Controls.Add(details, 0, 2);
                content.Controls.Add(hint, 0, 3);
                content.Paint += (s, e) =>
                {
                    using (var pen = new Pen(border, 8))
                        e.Graphics.DrawRectangle(pen, 4, 4,
                            content.ClientSize.Width - 9, content.ClientSize.Height - 9);
                };
                Controls.Add(content);

                Action close = () => { if (!IsDisposed) Close(); };
                Click += (s, e) => close();
                content.Click += (s, e) => close();
                foreach (Control child in content.Controls) child.Click += (s, e) => close();
                KeyDown += (s, e) => { if (e.KeyCode == Keys.Escape) close(); };

            }

            protected override bool ShowWithoutActivation
            {
                get { return true; }
            }

            protected override CreateParams CreateParams
            {
                get
                {
                    const int WS_EX_NOACTIVATE = 0x08000000;
                    CreateParams parameters = base.CreateParams;
                    parameters.ExStyle |= WS_EX_NOACTIVATE;
                    return parameters;
                }
            }
        }

        private static List<MonitorSelection.Display> ReadDisplays()
        {
            var result = new List<MonitorSelection.Display>();
            var screens = Screen.AllScreens;
            var devices = new List<string>();
            foreach (var screen in screens) devices.Add(screen.DeviceName);
            var identities = DisplayIdentity.Read(devices);
            for (int i = 0; i < screens.Length; i++)
                result.Add(new MonitorSelection.Display { Index = i, DeviceName = screens[i].DeviceName,
                    StableId = identities[screens[i].DeviceName].Identity,
                    LegacyStableId = identities[screens[i].DeviceName].LegacyIdentity,
                    FriendlyName = identities[screens[i].DeviceName].FriendlyName,
                    IdentityDetail = identities[screens[i].DeviceName].Detail,
                    Targets = identities[screens[i].DeviceName].Targets,
                    Bounds = screens[i].Bounds, WorkArea = screens[i].WorkingArea, Primary = screens[i].Primary });
            return MonitorSelection.SortDisplays(result);
        }

        private List<MonitorSelection.Display> TryReadRestoreDisplays()
        {
            try { return ReadDisplays(); }
            catch (Exception ex)
            {
                // Display enumeration is only needed to authorize a DPI retry.
                // A normal restore still works when this snapshot is unavailable.
                AddLog(Loc.T("Could not verify displays for a restore retry: ") + ex.Message);
                return null;
            }
        }

        private static bool HasStableIdentitySettings()
        {
            return MonitorSelection.HasStableIdentitySettings(appSettings);
        }

        private bool IsCustomSelection()
        {
            return WorkspaceLayoutSettings.Enabled(appSettings)||MonitorSelection.MultiEnabled(appSettings)
                || (appSettings.ContainsKey("PartialSpanEnabled")&&appSettings["PartialSpanEnabled"]=="True")
                || (appSettings.ContainsKey("SecondaryAreaEnabled")&&appSettings["SecondaryAreaEnabled"]=="True");
        }

        private static bool HasSelectedIdentity(HashSet<string> identities,IList<MonitorSelection.Display> displays,int index)
        {
            foreach(string identity in identities)if(MonitorSelection.FindDisplay(displays,identity,null)==index)return true;
            return false;
        }

        private static string MonitorListHelpTooltip { get { return Loc.T("Choose two displays here. For up to four, use Advanced > Workspace layout > Multiple workspaces. A disconnected saved display stops the span."); } }
        private int hoveredMonitorIndex = -2;

        internal static string FormatMonitorCheckLabel(MonitorSelection.Display display, int index)
        {
            Rectangle b = display.Bounds;
            return string.Format(Loc.T("Display {0}: {1}x{2}{3}"), index + 1, b.Width, b.Height,
                (display.Primary ? Loc.T(" (Primary)") : "") + (DisplayIdentity.IsMirror(display.StableId) ? Loc.T(" (mirrored)") : ""));
        }

        internal static string FormatMainhandLabel(MonitorSelection.Display display, int index)
        {
            Rectangle b = display.Bounds;
            return string.Format(Loc.T("Display {0} — {1}x{2}{3}"), index + 1, b.Width, b.Height,
                display.Primary ? Loc.T(" (Primary)") : "");
        }

        internal static string FormatMainhandDropDownLabel(MonitorSelection.Display display, int index)
        {
            Rectangle b = display.Bounds;
            string friendly = string.IsNullOrWhiteSpace(display.FriendlyName) ? null : display.FriendlyName.Trim();
            if (friendly != null)
                return string.Format(Loc.T("Display {0}{1} — {2} ({3}x{4})"), index + 1,
                    display.Primary ? Loc.T(" (Primary)") : "", friendly, b.Width, b.Height);
            return FormatMainhandLabel(display, index);
        }

        internal static string FormatDisplayTooltip(MonitorSelection.Display display, int index)
        {
            Rectangle b = display.Bounds;
            string friendly = string.IsNullOrWhiteSpace(display.FriendlyName) ? null : display.FriendlyName.Trim();
            string device = string.IsNullOrWhiteSpace(display.DeviceName) ? "" : ", " + display.DeviceName.Trim();
            if (friendly != null)
                return string.Format(Loc.T("Display {0}{1} — {2} ({3} × {4}{5})"), index + 1,
                    display.Primary ? Loc.T(" (Primary)") : "", friendly, b.Width, b.Height, device);
            return string.Format(Loc.T("Display {0}{1} ({2} × {3}{4})"), index + 1,
                display.Primary ? Loc.T(" (Primary)") : "", b.Width, b.Height, device);
        }

        private void UpdateMainhandDropDownWidth()
        {
            if (cmbMainhand == null) return;
            int width = cmbMainhand.Width;
            foreach (object item in cmbMainhand.Items)
            {
                var choice = item as DisplayChoice;
                string text = choice != null && !string.IsNullOrEmpty(choice.DropDownLabel)
                    ? choice.DropDownLabel : cmbMainhand.GetItemText(item);
                if (string.IsNullOrEmpty(text)) continue;
                int measured = TextRenderer.MeasureText(text, cmbMainhand.Font, new Size(int.MaxValue, int.MaxValue),
                    TextFormatFlags.NoPrefix | TextFormatFlags.SingleLine).Width + 32;
                if (measured > width) width = measured;
            }
            cmbMainhand.DropDownWidth = Math.Min(560, width);
        }

        private void UpdateMainhandTooltip()
        {
            if (uiToolTips == null || cmbMainhand == null) return;
            string baseTip = Loc.T("The display that contains the 3D game view and Blizzard combat UI. The other selected display becomes the Offhand workspace.\r\n\r\n")
                + LayoutApplyInstruction;
            var choice = cmbMainhand.SelectedItem as DisplayChoice;
            if (choice != null && uiDisplays != null && choice.Index >= 0 && choice.Index < uiDisplays.Count)
                uiToolTips.SetToolTip(cmbMainhand, FormatDisplayTooltip(uiDisplays[choice.Index], choice.Index) + "\r\n\r\n" + baseTip);
            else
                uiToolTips.SetToolTip(cmbMainhand, baseTip);
        }

        private void UpdateMonitorListTooltip(int index)
        {
            if (uiToolTips == null || clbMonitors == null || hoveredMonitorIndex == index) return;
            hoveredMonitorIndex = index;
            if (uiDisplays != null && index >= 0 && index < uiDisplays.Count)
                uiToolTips.SetToolTip(clbMonitors, FormatDisplayTooltip(uiDisplays[index], index) + "\r\n\r\n" + MonitorListHelpTooltip);
            else
                uiToolTips.SetToolTip(clbMonitors, MonitorListHelpTooltip);
        }

        private static bool DefaultMonitorSelected(IList<MonitorSelection.Display> displays, int index)
        {
            if (displays == null || displays.Count <= 2) return true;
            int primary = 0;
            for (int i = 0; i < displays.Count; i++)
            {
                if (displays[i].Primary) { primary = i; break; }
            }
            int secondary = primary == 0 ? 1 : 0;
            return index == primary || index == secondary;
        }

        private void RefreshDisplayControls(List<MonitorSelection.Display> displays, bool force = false)
        {
            if (clbMonitors == null || cmbMainhand == null || displays == null
                || (!force && MonitorSelection.SameDisplays(uiDisplays, displays))) return;

            string savedDevices, savedIdentities;
            appSettings.TryGetValue("MonitorDevices", out savedDevices);
            appSettings.TryGetValue("MonitorIdentities", out savedIdentities);
            bool useStableIdentities = MonitorSelection.HasSavedIdentitySettings(appSettings);
            string wantedValues = useStableIdentities ? savedIdentities : savedDevices;
            bool hasSavedSelection = useStableIdentities
                ? appSettings.ContainsKey("MonitorIdentities")
                : appSettings.ContainsKey("MonitorDevices");
            var wanted = new HashSet<string>((wantedValues ?? "").Split(
                new char[] { '|' }, StringSplitOptions.RemoveEmptyEntries), StringComparer.OrdinalIgnoreCase);
            string savedMainhandIdentity;
            appSettings.TryGetValue("MainhandIdentity", out savedMainhandIdentity);
            string savedMainhand;
            appSettings.TryGetValue("MainhandDevice", out savedMainhand);

            refreshingDisplayControls = true;
            displaySelectionEdited=false;
            clbMonitors.BeginUpdate();
            cmbMainhand.BeginUpdate();
            try
            {
                uiDisplays = displays;
                clbMonitors.Items.Clear();
                cmbMainhand.Items.Clear();
                for (int i = 0; i < uiDisplays.Count; i++)
                {
                    string selectionKey = useStableIdentities ? uiDisplays[i].StableId : uiDisplays[i].DeviceName;
                    bool selected = !hasSavedSelection ? DefaultMonitorSelected(uiDisplays, i) : (useStableIdentities
                        ? wanted.Count>0 && HasSelectedIdentity(wanted,uiDisplays,i) : wanted.Contains(selectionKey ?? ""));
                    clbMonitors.Items.Add(FormatMonitorCheckLabel(uiDisplays[i], i), selected);
                    cmbMainhand.Items.Add(new DisplayChoice { Index = i, DeviceName = uiDisplays[i].DeviceName,
                        StableId = uiDisplays[i].StableId,
                        Label = FormatMainhandLabel(uiDisplays[i], i),
                        DropDownLabel = FormatMainhandDropDownLabel(uiDisplays[i], i) });
                }
                hoveredMonitorIndex = -2;
                UpdateMainhandDropDownWidth();
                for (int i = 0; i < cmbMainhand.Items.Count; i++)
                {
                    var choice = (DisplayChoice)cmbMainhand.Items[i];
                    if ((useStableIdentities && MonitorSelection.FindDisplay(uiDisplays,savedMainhandIdentity,null)==i)
                        || (!useStableIdentities && string.Equals(choice.DeviceName,savedMainhand,StringComparison.OrdinalIgnoreCase)))
                    {
                        cmbMainhand.SelectedIndex = i;
                        break;
                    }
                }
                if (cmbMainhand.SelectedIndex < 0 && cmbMainhand.Items.Count > 0
                    && string.IsNullOrWhiteSpace(savedMainhand) && string.IsNullOrWhiteSpace(savedMainhandIdentity))
                {
                    for (int i = 0; i < uiDisplays.Count; i++)
                        if (uiDisplays[i].Primary) { cmbMainhand.SelectedIndex = i; break; }
                    if (cmbMainhand.SelectedIndex < 0) cmbMainhand.SelectedIndex = 0;
                }
                string side;
                chkSingleSplit.Checked = appSettings.TryGetValue("SingleDisplaySplit", out side) && side == "True";
                cmbSingleSide.SelectedIndex = appSettings.TryGetValue("SingleGameSide", out side)
                    && string.Equals(side, "LEFT", StringComparison.OrdinalIgnoreCase) ? 1 : 0;
                UpdateMainhandTooltip();
            }
            finally
            {
                cmbMainhand.EndUpdate();
                clbMonitors.EndUpdate();
                refreshingDisplayControls = false;
                displaySelectionGeneration++;
            }
            AddLog(Loc.T("Windows display topology changed; refreshed the display controls."));
            QueueDashboardFit();
        }

        private MonitorSelection.Plan GetMonitorPlan(List<MonitorSelection.Display> displays)
        {
            var savedState = MonitorSelection.InspectSavedDisplays(appSettings, displays);
            if (savedState == MonitorSelection.SavedDisplayState.ReviewMirror)
                throw new InvalidOperationException(IsCustomSelection() ? MonitorSelection.ReviewCustomMirrorMessage : MonitorSelection.ReviewMirrorMessage);
            if (savedState == MonitorSelection.SavedDisplayState.Inconclusive)
                throw new InvalidOperationException(Loc.T("Companion could not verify all selected monitor identities. Check Display Diagnostics and review the displays before spanning."));
            if (requiresDisplayIdentityConfirmation || !HasStableIdentitySettings())
                throw new InvalidOperationException(DisplaySelectionPrompt(appSettings, IsCustomSelection(), requiresDisplayIdentityConfirmation));
            return MonitorSelection.CreatePlan(appSettings, displays);
        }

        internal static string DisplaySelectionPrompt(IDictionary<string, string> settings, bool custom, bool confirmSaved)
        {
            string version;
            if (settings.TryGetValue("DisplayIdentityVersion", out version) && version != "1" && version != "2")
                return Loc.T("Open this display layout with the Companion version that saved it.");
            if (confirmSaved || version == "1")
                return Loc.T("Confirm your saved displays\r\nWith WoW open, click Span WoW Now. Check the game and workspace screens in the dialog. Companion remembers your choice when you click OK.")
                    + (custom ? Loc.T("\r\nTo change the layout, open Advanced > Workspace layout.") : "");
            return custom
                ? Loc.T("Open Advanced > Workspace layout to review and save the layout before spanning.")
                : Loc.T("Select the displays to span and choose the Mainhand game display.");
        }

        private void UpdatePartialControls()
        {
            bool partial = IsCustomSelection();
            bool local = remoteState == RemoteDesktop.State.Local;
            if (btnPartialSpan != null)
            {
                string caption = partial ? Loc.T("Workspace layout (custom)…") : Loc.T("Workspace layout (standard)…");
                btnPartialSpan.Text = caption;
                btnPartialSpan.AccessibleName = caption;
                btnPartialSpan.Enabled = local;
            }
            if (btnWorkspaceProfiles != null) btnWorkspaceProfiles.Enabled = local;
            if (btnUseStandardLayout != null) btnUseStandardLayout.Enabled = local && partial;
            DashboardSection advanced;
            if (advancedPanel != null && dashboardSections.TryGetValue(advancedPanel, out advanced)) {
                advanced.Heading.Text = Loc.T("WORKSPACE AND STARTUP");
                advanced.Toggle.AccessibleName = (advanced.Expanded ? Loc.T("Collapse ") : Loc.T("Expand ")) + advanced.Heading.Text;
            }
            UpdateDashboardNavigation();
            clbMonitors.Enabled = local && !partial;
            cmbMainhand.Enabled = local && !partial;
            chkSingleSplit.Enabled = local && !partial;
            cmbSingleSide.Enabled = local && !partial && chkSingleSplit.Checked;
            numDelaySpan.Enabled = local;
#if UI_PREVIEW
            chkAutoSpan.Enabled = false;
#else
            chkAutoSpan.Enabled = local && !GraphicsRecoveryTestBuild;
#endif
            if (itemAuto != null) itemAuto.Enabled = chkAutoSpan.Enabled;
        }

        private void EditWorkspaceProfiles()
        {
            if (RemoteDesktop.Read() != RemoteDesktop.State.Local) return;
            SuspendUiPolling();
            try {
                using(var dialog=new WorkspaceProfilesDialog(appSettings,ReadDisplays)) {
                    if(dialog.ShowDialog(this)!=DialogResult.OK || RemoteDesktop.Read()!=RemoteDesktop.State.Local)return;
                    if (dialog.PlanStaged)
                    {
                        CustomRegionPreferences.Write(configPath, dialog.Settings, ReadDisplays, validateProfile: true);
                        if (!layoutNoticeIsFailure) SetLayoutNotice(0, "");
                    }
                    else PreferenceFile.Write(configPath,dialog.Settings);
                    appSettings=dialog.Settings;
                    requiresDisplayIdentityConfirmation=!HasStableIdentitySettings();
                }
                classicRecovery.Clear();displaySelectionGeneration++;
                RefreshDisplayControls(ReadDisplays(),true);
                chkAutoSpan.Checked=appSettings.ContainsKey("AutoSpan")&&appSettings["AutoSpan"]=="True";
                UpdatePartialControls();RefreshSelectedColorStatus();
                AddLog(Loc.T("Workspace profiles saved. Click Span WoW Now to apply the selected display plan, then type /reload in WoW."));
            } catch(Exception ex) {AddLog(Loc.T("Workspace profiles were not saved: ")+ex.Message);MessageBox.Show(this,ex.Message,Loc.T("Workspace profiles"),MessageBoxButtons.OK,MessageBoxIcon.Information);}
            finally {ResumeUiPolling();}
        }

        private void EditPartialSpan() { EditWorkspaceLayout(false); }

        private void EditWorkspaceLayout(bool useStandard, int[] draft = null)
        {
            if (RemoteDesktop.Read() != RemoteDesktop.State.Local) return;
            SuspendUiPolling();
            try
            {
                Dictionary<string,string> proposed;
                List<MonitorSelection.Display> confirmedDisplays = null;
                int[] standardSelection = null;
                using (var choice = new CustomRegionModeDialog(appSettings))
                {
                    if (draft != null)
                    {
                        confirmedDisplays = ReadDisplays();
                        if (!MonitorSelection.SameDisplays(uiDisplays, confirmedDisplays)) {
                            RefreshDisplayControls(confirmedDisplays, true);
                            return;
                        }
                    }
                    else if (!useStandard && choice.ShowDialog(this) != DialogResult.OK) return;
                    if (draft == null && (useStandard || choice.UseStandard))
                    {
                        // Keeping an already-standard layout is a no-op. Opening this
                        // chooser must not rewrite preferences or monitor selection.
                        if (WorkspaceEditorLayout.CurrentMode(appSettings) == WorkspaceEditorLayout.Standard) return;
                        confirmedDisplays = ReadDisplays();
                        proposed = CustomRegionPreferences.StandardLayout(appSettings, confirmedDisplays, out standardSelection);
                        if (!ConfirmStandardLayout(confirmedDisplays, standardSelection)) return;
                    }
                    else if (draft == null && choice.Flexible) {
                        using(var dialog=new FlexibleWorkspaceEditor(ReadDisplays(),appSettings)) {
                            if(dialog.ShowDialog(this)!=DialogResult.OK)return;
                            proposed=dialog.Settings;
                        }
                    } else if (draft != null || choice.Multiple) {
                        using(var dialog=new WorkspaceRegionsDialog(confirmedDisplays ?? ReadDisplays(), appSettings, draft)) {
                            if(dialog.ShowDialog(this)!=DialogResult.OK)return;
                            proposed=dialog.Settings;
                        }
                    } else if (choice.Secondary) {
                        using (var dialog = new SecondaryAreaDialog(ReadDisplays(), appSettings)) {
                            if (dialog.ShowDialog(this) != DialogResult.OK) return;
                            proposed = dialog.Settings;
                        }
                    } else {
                        using (var dialog = new PartialSpanDialog(ReadDisplays(), appSettings)) {
                            if (dialog.ShowDialog(this) != DialogResult.OK) return;
                            proposed = dialog.Settings;
                        }
                    }
                }
                if (RemoteDesktop.Read() != RemoteDesktop.State.Local) return;
                // Publish the complete validated copy before adopting it.
                var currentDisplays = CustomRegionPreferences.Write(configPath, proposed, ReadDisplays, confirmedDisplays);
                appSettings = proposed;
                requiresDisplayIdentityConfirmation=!HasStableIdentitySettings();
                classicRecovery.Clear(); displaySelectionGeneration++;
                RefreshDisplayControls(currentDisplays, true);
                chkAutoSpan.Checked = appSettings.ContainsKey("AutoSpan") && appSettings["AutoSpan"] == "True";
                UpdatePartialControls(); RefreshSelectedColorStatus();
                if (standardSelection == null)
                {
                    if (!layoutNoticeIsFailure) SetLayoutNotice(0, "");
                    AddLog(Loc.T("Custom region plan saved. Click Span WoW Now, then type /reload in WoW."));
                }
                else
                {
                    string next = StandardLayoutNextStep(standardSelection.Length);
                    AddLog(Loc.T("Standard layout saved. ") + next);
                    if (!layoutNoticeIsFailure)
                    {
                        using (Process proc = GetWoWProcess())
                            SetLayoutNotice(proc == null ? 0 : proc.Id,
                                proc == null ? "" : Loc.T("Standard layout saved. WoW still has its previous layout. ") + next);
                    }
                }
            }
            catch (Exception ex) { AddLog(Loc.T("Workspace layout was not saved: ") + ex.Message); MessageBox.Show(this, ex.Message, Loc.T("Workspace layout"), MessageBoxButtons.OK, MessageBoxIcon.Information); }
            finally { ResumeUiPolling(); }
        }

        internal static string StandardLayoutNextStep(int displayCount)
        {
            return displayCount == 1
                ? Loc.T("Click Restore Window for normal play. To split this display, enable Single-display 32:9 split in Setup, click Span WoW Now, then type /reload in WoW.")
                : Loc.T("Click Span WoW Now, then type /reload in WoW.");
        }

        private bool ConfirmStandardLayout(IList<MonitorSelection.Display> displays, int[] selected)
        {
            string review = DescribeDisplayRole(Loc.T("Mainhand (game)"), selected[0], displays);
            if (selected.Length == 2)
                review += "\r\n" + DescribeDisplayRole(Loc.T("Offhand workspace"), selected[1], displays);
            return MessageBox.Show(this, review + Loc.T("\r\n\r\nClick OK to save Standard. Any running WoW session keeps its current layout for now.\r\n\r\n")
                + StandardLayoutNextStep(selected.Length),
                Loc.T("Use standard display layout"), MessageBoxButtons.OKCancel, MessageBoxIcon.Question, MessageBoxDefaultButton.Button2) == DialogResult.OK;
        }

        private void SaveDisplaySettingsFromControls(bool persist = true)
        {
            if (refreshingDisplayControls || clbMonitors == null || uiDisplays == null
                || remoteState != RemoteDesktop.State.Local || RemoteDesktop.Read() != RemoteDesktop.State.Local) return;
            if(IsCustomSelection())return;
            string identityVersion;
            if(appSettings.TryGetValue("DisplayIdentityVersion",out identityVersion)&&identityVersion!="1"&&identityVersion!="2") {
                AddLog(Loc.T("Unsupported display identity settings were retained. Review or restore compatible preferences before changing displays."));return;
            }
            // A user's display edit cancels ownership immediately, even if the
            // selection is changed back before the next monitoring poll.
            classicRecovery.Clear();
            var devices = new List<string>();
            var identities = new List<string>();
            var legacy = new List<string>();
            for (int i = 0; i < clbMonitors.Items.Count; i++)
            {
                if (!clbMonitors.GetItemChecked(i)) continue;
                devices.Add(uiDisplays[i].DeviceName);
                if (!string.IsNullOrWhiteSpace(uiDisplays[i].StableId)) identities.Add(uiDisplays[i].StableId);
                legacy.Add(i.ToString());
            }
            string oldSelection;
            appSettings.TryGetValue("MonitorIdentities", out oldSelection);
            var previous = new HashSet<string>((oldSelection ?? "").Split('|'), StringComparer.OrdinalIgnoreCase);
            var choice = cmbMainhand == null ? null : cmbMainhand.SelectedItem as DisplayChoice;
            string oldMainhand;
            appSettings.TryGetValue("MainhandIdentity", out oldMainhand);
            bool changed = !previous.SetEquals(identities) || choice == null
                || !string.Equals(oldMainhand, choice.StableId, StringComparison.OrdinalIgnoreCase);
            var savedState = MonitorSelection.InspectSavedDisplays(appSettings, uiDisplays);
            if (savedState == MonitorSelection.SavedDisplayState.ReviewMirror
                || ((changed || savedState == MonitorSelection.SavedDisplayState.Inconclusive)
                    && (new List<string>(previous).Exists(DisplayIdentity.IsMirror) || identities.Exists(DisplayIdentity.IsMirror))))
            {
                // Keep the confirmed settings on disk while the player chooses roles.
                // Only the manual Span action can publish the draft after its review.
                requiresDisplayIdentityConfirmation = true;
                if (persist) return;
            }
            // No valid span uses zero displays. Preserve the last known-good
            // selection while controls are rebuilt or identities temporarily
            // disappear instead of turning an empty transient state into the
            // next launch's implicit "select every display" default.
            if (devices.Count == 0) {appSettings.Remove("DisplayIdentityVersion");if(persist)SaveConfig();return;}
            appSettings["MonitorDevices"] = string.Join("|", devices.ToArray());
            if (identities.Count == devices.Count)
                appSettings["MonitorIdentities"] = string.Join("|", identities.ToArray());
            else appSettings.Remove("MonitorIdentities");
            appSettings["Monitors"] = string.Join(",", legacy.ToArray());
            if (choice != null)
            {
                appSettings["MainhandDevice"] = choice.DeviceName;
                if (!string.IsNullOrWhiteSpace(choice.StableId)) appSettings["MainhandIdentity"] = choice.StableId;
                else appSettings.Remove("MainhandIdentity");
            }
            else appSettings.Remove("MainhandIdentity");
            appSettings.Remove("DisplayIdentityVersion");
            if (chkSingleSplit != null) appSettings["SingleDisplaySplit"] = chkSingleSplit.Checked.ToString();
            if (cmbSingleSide != null && cmbSingleSide.SelectedItem != null)
                appSettings["SingleGameSide"] = cmbSingleSide.SelectedItem.ToString().ToUpperInvariant();
            if(identities.Count==devices.Count && identities.Count>0 && choice!=null && !string.IsNullOrWhiteSpace(choice.StableId)) {
                try {
                    MonitorSelection.CreatePlan(appSettings["MonitorIdentities"],null,null,choice.StableId,null,
                        chkSingleSplit!=null&&chkSingleSplit.Checked,false,uiDisplays);
                    if(!requiresDisplayIdentityConfirmation)appSettings["DisplayIdentityVersion"]="2";
                }catch(InvalidOperationException){}
            }
            MonitorSelection.RememberMirrorTargets(appSettings, uiDisplays);
            if(persist)SaveConfig();
            if (persist && lblColorModes != null) RefreshSelectedColorStatus();
        }

        private bool ConfirmStableDisplayIdentity(bool manual)
        {
            if (HasStableIdentitySettings()) return false;
            string identityVersion;
            if(appSettings.TryGetValue("DisplayIdentityVersion",out identityVersion)&&identityVersion!="1"&&identityVersion!="2")
                throw new InvalidOperationException(Loc.T("Unsupported display identity settings were retained. Use a compatible Companion before changing this plan."));
            if (!manual)
                throw new InvalidOperationException(Loc.T("Display selection must be confirmed once before automatic spanning can resume."));
            // Work on a copy. Cancellation and incomplete/missing bindings leave
            // the active plan, profile store and fallback snapshots intact.
            var proposed=new Dictionary<string,string>(appSettings);
            if(!IsCustomSelection()) {
                if(!proposed.ContainsKey("MonitorIdentities")||!proposed.ContainsKey("MainhandIdentity"))
                {
                    var feedback = ReadDisplaySelectionFeedback();
                    string message = feedback.Code == "IDENTITY_BINDINGS_PRESENT"
                        ? Loc.T("The display selection has not been fully saved. Review the checked displays and Mainhand, then try again. If this continues, click Copy Display Diagnostics.")
                        : feedback.Message;
                    throw new InvalidOperationException(message + Loc.T(" No span was applied."));
                }
                proposed["DisplayIdentityVersion"]="1";
            }
            var reviewedDisplays = uiDisplays;
            proposed=MonitorSelection.UpgradeIdentitySettings(proposed,reviewedDisplays);
            MonitorSelection.RememberMirrorTargets(proposed, reviewedDisplays);
            var reviewed=MonitorSelection.CreatePlan(proposed,uiDisplays);
            var screens = new List<string> { DescribeDisplayRole(Loc.T("Mainhand (game)"), reviewed.MainhandIndex, uiDisplays) };
            if (reviewed.MultiRegion)
            {
                for (int i = 0; i < reviewed.Workspaces.Length; i++)
                    screens.Add(DescribeDisplayRole(WorkspaceRegionsDialog.WorkspaceName(i), reviewed.Workspaces[i].DisplayIndex, uiDisplays));
            }
            else
            {
                screens.Add(DescribeDisplayRole(Loc.T("Offhand workspace"), reviewed.WorkspaceIndex, uiDisplays));
            }
            DialogResult answer = MessageBox.Show(this,
                string.Join("\r\n", screens) + Loc.T("\r\n\r\nClick OK to save these screens and span WoW. Click Cancel to review the layout."),
                Loc.T("Confirm your saved displays"), MessageBoxButtons.OKCancel, MessageBoxIcon.Question, MessageBoxDefaultButton.Button2);
            if (answer != DialogResult.OK)
                throw new OperationCanceledException(Loc.T("Span cancelled at display confirmation."));
            if (RemoteDesktop.Read() != RemoteDesktop.State.Local)
                throw new InvalidOperationException(Loc.T("The Windows session changed. Review the displays and click Span WoW Now again."));
            // A failed preference write must block Apply, not merely log and
            // continue with a migration that would be lost on restart.
            PublishConfirmedDisplays(configPath, proposed, reviewedDisplays, ReadDisplays);
            appSettings=proposed;requiresDisplayIdentityConfirmation=false;
            if (!HasStableIdentitySettings())
                throw new InvalidOperationException(Loc.T("The physical display selection could not be saved."));
            AddLog(Loc.T("Confirmed physical display identities; future Windows DISPLAY renumbering will not swap Mainhand and workspace."));
            return true;
        }

        internal static void PublishConfirmedDisplays(string path, IDictionary<string,string> proposed,
            IList<MonitorSelection.Display> reviewed, Func<List<MonitorSelection.Display>> readDisplays)
        {
            PreferenceFile.Write(path, proposed, temporary => {
                if (RemoteDesktop.Read() != RemoteDesktop.State.Local || !MonitorSelection.SameDisplays(reviewed, readDisplays()))
                    throw new InvalidOperationException(Loc.T("Windows changed the displays during confirmation. Review the current arrangement and try again."));
            });
        }

        private static string DescribeDisplayRole(string role, int displayIndex, IList<MonitorSelection.Display> displays)
        {
            Rectangle bounds = displays[displayIndex].Bounds;
            string friendly = string.IsNullOrWhiteSpace(displays[displayIndex].FriendlyName)
                ? "" : ", " + displays[displayIndex].FriendlyName.Trim();
            string mirror = DisplayIdentity.IsMirror(displays[displayIndex].StableId) ? Loc.T(", mirrored outputs share this area") : "";
            return string.Format(Loc.T("{0} on Display {1} ({2} × {3}{4}{5})"), role, displayIndex + 1, bounds.Width, bounds.Height, friendly, mirror);
        }

        private static Dictionary<string, string> appSettings = new Dictionary<string, string>();
        private static readonly string publicConfigPath = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "Offhand", "OffhandConfig.ini");
#if UI_PREVIEW
        private static readonly string configPath = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "DashboardPreviewConfig.ini");
#elif RDP_TEST
        private static readonly string configPath = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "RdpTestConfig.ini");
#elif HDR_DPI_DIAGNOSTICS_TEST
        private static readonly string configPath = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "DiagnosticsTestConfig.ini");
#elif GRAININESS_TEST
        private static readonly string configPath = SpanPresentationTest.ConfigPath;
#else
        private static readonly string configPath = GraphicsRecoveryTestBuild
            ? Path.Combine(AppDomain.CurrentDomain.BaseDirectory, RecoveryScope + "TestConfig.ini")
            : CompanionSettingsPath.Resolve(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                CompanionDistribution.PackageFamilyName());
#endif
        private string configWarning;
        private bool requiresDisplayIdentityConfirmation;
        private bool displaySelectionEdited;

        internal static void LoadLanguageForDuplicateLaunch()
        {
            string selection = null;
            try { PreferenceFile.Read(configPath).TryGetValue(Loc.Setting, out selection); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            Loc.Load(selection, CultureInfo.CurrentUICulture.Name);
        }

        private void LoadConfig()
        {
            try
            {
                // Import portable settings once; future launches are independent of CWD.
#if UI_PREVIEW
                string source = configPath;
#elif RDP_TEST || HDR_DPI_DIAGNOSTICS_TEST
                string source = File.Exists(configPath) ? configPath : publicConfigPath;
#else
                string source = CompanionSettingsPath.ReadSource(configPath, publicConfigPath,
                    Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "OffhandConfig.ini"));
#endif
                appSettings = PreferenceFile.Read(source);
                requiresDisplayIdentityConfirmation=!HasStableIdentitySettings()
                    &&(appSettings.ContainsKey("MonitorIdentities")||appSettings.ContainsKey("MonitorDevices")||appSettings.ContainsKey("Monitors"));
            }
            catch (IOException ex) { configWarning = ex.Message; }
            catch (UnauthorizedAccessException ex) { configWarning = ex.Message; }
        }

        private bool SaveConfig()
        {
            try
            {
                PreferenceFile.Write(configPath, appSettings);
                return true;
            }
            catch (IOException ex) { AddLog(Loc.T("Cannot save settings: ") + ex.Message); }
            catch (UnauthorizedAccessException ex) { AddLog(Loc.T("Cannot save settings: ") + ex.Message); }
            return false;
        }

        private Button btnSpanNow;
        private Button btnRestoreNow;
        private Button btnTrial;
        private Button btnHelp;
        private Button languageButton;
        private CheckBox chkControllerAim;
        private Label lblControllerAimStatus;
        private ToolStripMenuItem itemMonitor;
        private Button btnCheckUpdates;
        private bool updateAvailable;
        private Timer updatePulse;
        private readonly Stopwatch updatePulseClock = new Stopwatch();
        private RichTextBox logBox;
        private readonly List<string> activityLogEntries = new List<string>();
        private NotifyIcon trayIcon;
        private ToolStripMenuItem itemAuto;
        private ToolStripMenuItem itemRestoreSpanPrompt;
        private Timer monitorTimer;
        private ToolTip uiToolTips;

        // State
        private bool isMonitoring = true;
        private readonly MonitorSelection.DisconnectObservation missingMonitor = new MonitorSelection.DisconnectObservation();
        private bool isExplicitExit = false;
        private bool updateCheckInProgress = false;
        private Timer storeUpdateTimer;
        private readonly CancellationTokenSource storeUpdateLifetime = new CancellationTokenSource();
        private bool storeUpdateStopped;
        private StoreUpdateCache storeUpdateCache;
        private Label lblStoreUpdateInfo;
        private bool startupIntroductionScheduled;
        private ToolStripMenuItem itemCheckUpdates;
        private Func<IntPtr, CancellationToken, Task<StoreUpdateState>> storeUpdateQuery = StoreUpdateRuntime.QueryAsync;
        private readonly bool isStorePackage = CompanionDistribution.IsStorePackage();
        private readonly HashSet<int> spannedPids = new HashSet<int>();
#if GRAININESS_TEST
        private int spanTestGeneration;
#endif
        private readonly HashSet<int> restoredPids = new HashSet<int>();
        private Timer spanVerificationTimer;
        private SpanRollback pendingSpanRollback;
        private bool spanInProgress;
        private Action cancelLayoutTrial;
        private readonly HashSet<int> failedAutoSpanPids = new HashSet<int>();
        private readonly CoAWindowPublisher coaWindow = new CoAWindowPublisher();
        private sealed class AppliedTopology
        {
            internal IntPtr Handle;
            internal string LayoutKey;
        }
        private readonly Dictionary<int, AppliedTopology> appliedTopologies = new Dictionary<int, AppliedTopology>();
        private sealed class WindowSnapshot
        {
            internal IntPtr Handle;
            internal Rectangle Bounds;
            internal int Style;
            internal Size ClientSize;
            internal bool IsBorderlessOn(Screen screen)
            {
                return (Style & (NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME)) == 0
                    && ClientSize == Bounds.Size && screen.Bounds == Bounds;
            }
        }
        private sealed class CoADisplayAction
        {
            internal WoWClientWindow Owner;
            internal WindowSnapshot Original;
            internal List<MonitorSelection.Display> Displays;
            internal int Generation;
            internal string Root;
            internal MonitorSelection.Plan Plan;
            internal Rectangle? RestoredBounds;
            internal bool Consumed;
        }
        private CoADisplayAction coaDisplayAction;
        private bool recoveringCoADisplay;

        private void TrackCoASpan(string root, MonitorSelection.Plan plan, List<MonitorSelection.Display> displays, WindowSnapshot original)
        {
            var owner = clientSelection.Current;
            if (recoveringCoADisplay) return;
            coaDisplayAction = null;
            if (owner == null || owner.Handle != original.Handle || original.Bounds == plan.Bounds
                || !owner.WrathWindow
                || (plan.TopologySchema != 1 && !CoACanvas.Applies(owner.WrathWindow, plan)) || plan.SplitSingle
                || !File.Exists(Path.Combine(root, "Interface", "AddOns", "Offhand", "Core", "CoADisplay.lua"))) return;
            coaDisplayAction = new CoADisplayAction { Owner = owner, Original = original, Root = root,
                Plan = plan, Displays = displays, Generation = displaySelectionGeneration };
        }

        private WoWClientWindow RecoverCoASelection(List<WoWClientWindow> clients, WoWClientWindow selected)
        {
            var action = coaDisplayAction;
            if (action == null || action.Consumed || action.Owner.SameWindow(selected)
                || (selected != null && selected.Pid != action.Owner.Pid)
                || action.Generation != displaySelectionGeneration
                || !coaWindow.ReadBeforeReset(action.Owner.Handle, action.RestoredBounds.HasValue)) return selected;
            var matches = clients.FindAll(c => string.Equals(c.ProcessName, "Ascension", StringComparison.OrdinalIgnoreCase));
            if (matches.Count != 1) return selected;
            var next = matches[0];
            uint owner;
            if (next.Pid != action.Owner.Pid || next.StartedUtcTicks != action.Owner.StartedUtcTicks
                || next.Handle == action.Owner.Handle || NativeMethods.GetWindowThreadProcessId(action.Owner.Handle, out owner) != 0
                || RemoteDesktop.Read() != RemoteDesktop.State.Local
                || !MonitorSelection.SameDisplays(action.Displays, ReadDisplays())) return selected;
            action.Consumed = true;
            action.Owner = next;
            clientSelection.Select(next);
            // The normal auto-span timer must wait for the queued placement,
            // especially when this replacement belongs to a Restore.
            restoredPids.Add(next.Pid);
            originalWindows[next.Pid] = new WindowSnapshot { Handle = next.Handle, Bounds = action.Original.Bounds,
                Style = action.Original.Style, ClientSize = action.Original.ClientSize };
            BeginInvoke((Action)delegate
            {
                if (action != coaDisplayAction || !next.SameWindow(clientSelection.Current)
                    || action.Generation != displaySelectionGeneration || RemoteDesktop.Read() != RemoteDesktop.State.Local
                    || !MonitorSelection.SameDisplays(action.Displays, ReadDisplays())) return;
                recoveringCoADisplay = true;
                try
                {
                    bool ok = action.RestoredBounds.HasValue ? InvokeRestoreWindow(false, false) : InvokeSpanWindow(false);
                    AddLog(ok ? Loc.T("CoA graphics restarted. Requested the selected window placement.")
                        : Loc.T("CoA graphics restarted. Window placement needs another attempt."));
                }
                finally { recoveringCoADisplay = false; }
            });
            return next;
        }

        private readonly Dictionary<int, WindowSnapshot> originalWindows = new Dictionary<int, WindowSnapshot>();
        private readonly Dictionary<int, ClassicGraphicsRecovery> classicRecovery = new Dictionary<int, ClassicGraphicsRecovery>();
        private readonly Dictionary<int, DateTime> retryAfter = new Dictionary<int, DateTime>();
        private readonly Dictionary<int, DateTime> launchTimes = new Dictionary<int, DateTime>();
        private readonly WoWClientSelection clientSelection = new WoWClientSelection();
        private List<WoWClientWindow> knownClients = new List<WoWClientWindow>();
        private readonly int currentSessionId;
        private readonly int currentProcessId;
        private RemoteDesktop.State remoteState = RemoteDesktop.Read();
        private readonly RemoteDesktopWatcher remoteWatcher;
        private int remoteGeneration;
        private RemoteSpan remoteSpan;
        private sealed class RemoteSpan
        {
            internal int ProcessId;
            internal IntPtr Handle;
            internal List<MonitorSelection.Display> Displays;
            internal TopologySnapshot Topology;
        }
        private string lastObservedWowDir;
        private string lastTopologyRepairFailure;
        private readonly WindowCoverageBridge windowCoverage = new WindowCoverageBridge();
        private bool bridgeAttemptedWhileStopped;
        private bool uiInteractionPaused;

        private void InvalidateRemoteSpan()
        {
            remoteGeneration++;
            displaySelectionGeneration++;
            if (cancelLayoutTrial != null) cancelLayoutTrial();
            var previous = remoteSpan;
            remoteSpan = null;
            if (previous == null) return;
            // A local plan or a replacement connection must not re-use this
            // window as an automatic span target until the player reviews it.
            spannedPids.Remove(previous.ProcessId);
            appliedTopologies.Remove(previous.ProcessId);
            restoredPids.Add(previous.ProcessId);
            classicRecovery.Remove(previous.ProcessId);
            try { previous.Topology.Restore(); }
            catch (IOException ex) { if (!IsDisposed && !Disposing) AddLog(Loc.T("Remote Desktop topology cleanup: ") + ex.Message); }
            catch (UnauthorizedAccessException ex) { if (!IsDisposed && !Disposing) AddLog(Loc.T("Remote Desktop topology cleanup: ") + ex.Message); }
            if (!IsDisposed && !Disposing) AddLog(Loc.T("Remote Desktop span ended. Confirm the screens before spanning again."));
        }

        private MonitorSelection.Plan ConfirmRemotePlan(List<MonitorSelection.Display> displays)
        {
            if (!remoteWatcher.Registered)
                throw new InvalidOperationException(Loc.T("Offhand could not monitor Remote Desktop connection changes. Restart the Companion and try again."));
            if (remoteSpan != null)
                throw new InvalidOperationException(Loc.T("Click Restore Window before changing the screens for this Remote Desktop span."));
            if (displays.Count < 2)
                throw new InvalidOperationException(Loc.T("Connect to Remote Desktop with at least two displays before spanning."));
            if (!Visible) RestoreForm();
            SuspendUiPolling();
            try
            {
                using (var dialog = new RemoteDisplayDialog(displays))
                {
                    if (dialog.ShowDialog(this) != DialogResult.OK) return null;
                    return RemoteDesktop.CreatePlan(displays, dialog.Mainhand, dialog.Workspace);
                }
            }
            finally { ResumeUiPolling(); }
        }

        private void ValidateRemoteConfirmation(int generation, List<MonitorSelection.Display> displays)
        {
            if (!RemoteDesktop.SameConnection(RemoteDesktop.Read(), remoteWatcher.Registered,
                generation, remoteGeneration, displays, ReadDisplays()))
                throw new InvalidOperationException(Loc.T("The Remote Desktop connection or display layout changed. Click Span WoW Now to confirm the screens again."));
        }

        protected override void WndProc(ref Message m)
        {
            const int WM_ENTERSIZEMOVE = 0x0231;
            const int WM_EXITSIZEMOVE = 0x0232;
            const int WM_DISPLAYCHANGE = 0x007E;
            const int WM_SETTINGCHANGE = 0x001A;
            if (m.Msg == WM_DISPLAYCHANGE) standardDisplayModeGeneration++;
            if (m.Msg == WM_ENTERSIZEMOVE) SuspendUiPolling();
            base.WndProc(ref m);
            if (m.Msg == WM_SETTINGCHANGE && updateAvailable) RefreshUpdatePulse();
            if (m.Msg == WM_EXITSIZEMOVE) ResumeUiPolling();
        }

        private void ShowDisplayIdentifiers()
        {
            List<MonitorSelection.Display> displays = ReadDisplays();
            RefreshDisplayControls(displays);
            bool remote = RemoteDesktop.Read() != RemoteDesktop.State.Local;
            if (displays.Count == 0)
            {
                MessageBox.Show(Loc.T("Windows did not report any connected displays."), Loc.T("Identify Displays"),
                    MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }

            SuspendUiPolling();
            int mainhandIndex = -1;
            var choice = cmbMainhand == null ? null : cmbMainhand.SelectedItem as DisplayChoice;
            if (choice != null) mainhandIndex = choice.Index;
            var overlays = new List<DisplayIdentifierForm>();
            var closeTimer = new Timer { Interval = 4000 };
            int remaining = displays.Count;
            bool resumed = false;
            Action finish = () =>
            {
                if (resumed) return;
                resumed = true;
                closeTimer.Stop();
                closeTimer.Dispose();
                ResumeUiPolling();
                if (!IsDisposed) Activate();
            };

            for (int i = 0; i < displays.Count; i++)
            {
                bool selected = clbMonitors != null && i < clbMonitors.Items.Count
                    && clbMonitors.GetItemChecked(i);
                string role;
                if (remote) role = Loc.T("Remote Desktop");
                else if (selected && chkSingleSplit != null && chkSingleSplit.Checked)
                    role = Loc.T("Selected super-ultrawide • game ") +
                        (cmbSingleSide != null && cmbSingleSide.SelectedIndex == 1 ? Loc.T("left") : Loc.T("right"));
                else if (selected && i == mainhandIndex) role = Loc.T("Mainhand (game)");
                else if (selected) role = Loc.T("Offhand workspace");
                else role = Loc.T("Not selected");

                var overlay = new DisplayIdentifierForm(displays[i], role,
                    Color.FromArgb(12, 12, 14), cGold, cGoldBright, cText);
                overlay.FormClosed += (s, e) =>
                {
                    remaining--;
                    if (remaining <= 0) finish();
                };
                overlays.Add(overlay);
            }

            closeTimer.Tick += (s, e) =>
            {
                closeTimer.Stop();
                foreach (DisplayIdentifierForm overlay in overlays.ToArray())
                    if (!overlay.IsDisposed) overlay.Close();
                if (remaining <= 0) finish();
            };
            foreach (DisplayIdentifierForm overlay in overlays) overlay.Show();
            closeTimer.Start();
            AddLog(Loc.T("Display identifiers shown for four seconds."));
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing)
            {
                if (updatePulse != null) updatePulse.Dispose();
                if (monitorTimer != null)
                {
                    monitorTimer.Dispose();
                    monitorTimer = null;
                }
                StopSpanVerification();
                if (trayIcon != null)
                {
                    ContextMenuStrip menu = trayIcon.ContextMenuStrip;
                    trayIcon.Dispose();
                    trayIcon = null;
                    if (menu != null) menu.Dispose();
                }
            }
            base.Dispose(disposing);
        }

        public CompanionForm()
        {
            using (Process current = Process.GetCurrentProcess())
            {
                currentSessionId = current.SessionId;
                currentProcessId = current.Id;
            }
            LoadConfig();
            string language;
            appSettings.TryGetValue(Loc.Setting, out language);
            Loc.Load(language, CultureInfo.CurrentUICulture.Name);
            if (configWarning != null) configWarning = Loc.T("Cannot read settings: ") + configWarning;
#if UI_PREVIEW
            appSettings["AutoSpan"] = "False";
#endif
#if RDP_TEST
            appSettings["AutoSpan"] = "False";
#endif
#if HDR_DPI_DIAGNOSTICS_TEST
            // Import display choices in memory, but never arm automatic spanning
            // from the public user's settings in a diagnostics candidate.
            appSettings["AutoSpan"] = "False";
#endif
#if GRAININESS_TEST
            // Candidate preferences are isolated; never auto-span during this experiment.
            appSettings["AutoSpan"] = "False";
#endif
            InitializeUI();
            remoteWatcher = new RemoteDesktopWatcher(InvalidateRemoteSpan);
            Disposed += (s, e) =>
            {
                windowCoverage.Stop();
                if (!storeUpdateStopped)
                {
                    storeUpdateStopped = true;
                    if (storeUpdateTimer != null) storeUpdateTimer.Dispose();
                    storeUpdateLifetime.Cancel();
                    storeUpdateLifetime.Dispose();
                }
                remoteWatcher.Dispose();
                InvalidateRemoteSpan();
            };
            InitializeTray();
            InitializeTimer();
#if UI_PREVIEW
            chkAutoSpan.Enabled = false;
            itemAuto.Enabled = false;
            AddLog("UI PREVIEW: separate local settings; automatic spanning and graphics recovery disabled.");
#endif
#if RDP_TEST
            this.Text = "Offhand Companion - RDP Test 1";
            AddLog("RDP TEST 1: preferences are saved beside this test executable.");
#endif
#if GRAININESS_TEST
            chkAutoSpan.Enabled = false;
            itemAuto.Enabled = false;
            this.Text = "Offhand Graininess Test2: " + SpanPresentationTest.Mode;
            AddLog("TEST MODE: " + SpanPresentationTest.Mode + "; manual Span only. Logs: " + SpanPresentationTest.LogPath);
#endif
            if (configWarning != null) AddLog(configWarning);
            AddLog("Offhand Companion v" + FullVersion + " (build " +
                ((AssemblyFileVersionAttribute)Attribute.GetCustomAttribute(typeof(CompanionForm).Assembly,
                    typeof(AssemblyFileVersionAttribute))).Version + Loc.T(") initialized."));
            AddLog(Loc.T("Settings storage: ") + (isStorePackage ? Loc.T("Microsoft Store package data.") : Loc.T("local user profile.")));
#if HDR_DPI_DIAGNOSTICS_TEST
            this.Text = "Offhand Companion - HDR / DPI DIAGNOSTICS TEST 3";
            chkAutoSpan.Enabled = false;
            itemAuto.Enabled = false;
            AddLog("DIAGNOSTICS TEST 3: manual Span only; settings saved beside this test executable. Public settings are read once as defaults and never overwritten.");
#endif
            if (GraphicsRecoveryTestBuild)
                AddLog(RecoveryScope + " TEST ONLY: launch auto-span disabled; test settings isolated. Click Span WoW Now, then wait for stable-span confirmation.");
            if (isStorePackage) AddLog(Loc.T("Updates are managed by Microsoft Store."));
            AddLog(Loc.T("Monitoring active. For first setup, enable Offhand in WoW and open /offhand guide."));
        }

        private void CheckForUpdates()
        {
            if (isStorePackage)
            {
                AddLog(Loc.T("Opening the official Microsoft Store page for updates..."));
                try
                {
                    Process.Start(CompanionDistribution.StoreProductUri);
                }
                catch (Exception ex)
                {
                    AddLog(Loc.T("Could not open Microsoft Store: ") + ex.Message);
                    MessageBox.Show(Loc.T("The Companion could not open its Microsoft Store page.\n\n") + ex.Message +
                        Loc.T("\n\nOpen Microsoft Store manually and search for Offhand Companion."),
                        Loc.T("Microsoft Store Unavailable"), MessageBoxButtons.OK, MessageBoxIcon.Warning);
                }
                return;
            }

            if (updateCheckInProgress) return;
            updateCheckInProgress = true;
            SetUpdateAvailable(false);
            if (btnCheckUpdates != null) btnCheckUpdates.Enabled = false;
            AddLog(Loc.T("Checking GitHub for Companion updates (requested by user)..."));

            System.Threading.ThreadPool.QueueUserWorkItem(_ =>
            {
                try
                {
                    System.Net.ServicePointManager.SecurityProtocol = System.Net.SecurityProtocolType.Tls12;
                    using (System.Net.WebClient wc = new System.Net.WebClient())
                    {
                        wc.Headers.Add("User-Agent", "Offhand-Companion");
                        wc.Headers.Add("Accept", "application/vnd.github+json");
                        string json = wc.DownloadString("https://api.github.com/repos/N4UX-GIT/Offhand-DualMonitor/releases?per_page=30");
                        var informational = Assembly.GetExecutingAssembly()
                            .GetCustomAttribute<AssemblyInformationalVersionAttribute>();
                        CompanionReleaseVersion current;
                        if (informational == null || !CompanionReleaseVersion.TryParse(informational.InformationalVersion, out current))
                            throw new FormatException(Loc.T("The installed Companion version was not recognized."));
                        CompanionUpdateRelease latest = CompanionUpdatePolicy.SelectLatest(json, current);

                        CompleteUpdateCheck(new Action(() =>
                        {
                            if (latest.Version.CompareTo(current) > 0)
                            {
                                SetUpdateAvailable(true);
                                AddLog(Loc.T("UPDATE AVAILABLE: ") + latest.Version.Display);
                                if (MessageBox.Show("Offhand Companion " + latest.Version.Display + Loc.T(" is available.\n\nOpen the official GitHub release page?"), Loc.T("Update Available"), MessageBoxButtons.YesNo, MessageBoxIcon.Information) == DialogResult.Yes)
                                    System.Diagnostics.Process.Start(latest.Url ?? "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases");
                            }
                            else
                            {
                                AddLog(Loc.T("Companion is up to date (") + current.Display + ").");
                                MessageBox.Show(Loc.T("You are running the latest published Companion version."), Loc.T("No Update Available"), MessageBoxButtons.OK, MessageBoxIcon.Information);
                            }
                        }));
                    }
                }
                catch (Exception ex)
                {
                    CompleteUpdateCheck(new Action(() =>
                    {
                        AddLog(Loc.T("Update check failed: ") + ex.Message);
                        MessageBox.Show(Loc.T("The Companion could not check the official GitHub releases.\n\n") + ex.Message + Loc.T("\n\nNo automatic retry will be made."), Loc.T("Update Check Failed"), MessageBoxButtons.OK, MessageBoxIcon.Warning);
                    }));
                }
            });
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            QueueDashboardFit();
            if (IsHandleCreated && Visible && !startupIntroductionScheduled) {
                startupIntroductionScheduled = true;
                bool first = TutorialNeeded(appSettings) && !appSettings.ContainsKey("CompanionLastSeenVersion");
                bool news = UpdateNoticeNeeded(appSettings);
                if (first || news) BeginInvoke(new Action(() => {
                    if (IsDisposed || !Visible || uiInteractionPaused) return;
                    // Start live on Setup. Help still owns the complete interactive
                    // tour. Recording this version must not mark that tour as seen.
                    if (first) {
                        if (RememberCompanionVersion(appSettings)) SaveConfig();
                    }
                    else ShowWhatsNew();
                }));
            }
            if (!StoreUpdateCheck.Eligible(isStorePackage) || storeUpdateTimer != null) return;
            string build = ((AssemblyFileVersionAttribute)Attribute.GetCustomAttribute(
                typeof(CompanionForm).Assembly, typeof(AssemblyFileVersionAttribute))).Version;
            storeUpdateCache = new StoreUpdateCache(Path.Combine(Path.GetDirectoryName(configPath), "StoreUpdateCheck.ini"), build);
            try { ApplyStoreUpdateState(storeUpdateCache.Cached(DateTime.UtcNow)); }
            catch (Exception) { ApplyStoreUpdateState(StoreUpdateState.Unavailable); }
            storeUpdateTimer = new Timer { Interval = 30000 };
            storeUpdateTimer.Tick += async (s, args) =>
            {
                storeUpdateTimer.Stop();
                DateTime attempted = DateTime.UtcNow;
                try
                {
                    if (storeUpdateCache.TryClaim(attempted))
                    {
                        var result = await StoreUpdateCheck.RunAsync(
                            token => storeUpdateQuery(Handle, token), 15000, storeUpdateLifetime.Token);
                        if (IsDisposed || Disposing || isExplicitExit) return;
                        storeUpdateCache.Complete(attempted, result);
                        ApplyStoreUpdateState(result);
                    }
                    else ApplyStoreUpdateState(storeUpdateCache.Cached(attempted));
                }
                catch (Exception)
                {
                    if (!IsDisposed && !Disposing && !isExplicitExit) ApplyStoreUpdateState(StoreUpdateState.Unavailable);
                }
                if (IsDisposed || Disposing || isExplicitExit) return;
                TimeSpan delay = StoreUpdateCache.Interval;
                try { var remaining = storeUpdateCache.UntilDue(DateTime.UtcNow); if (remaining > TimeSpan.Zero) delay = remaining; }
                catch (Exception) { }
                storeUpdateTimer.Interval = (int)Math.Max(1000, Math.Min(StoreUpdateCache.Interval.TotalMilliseconds, delay.TotalMilliseconds));
                storeUpdateTimer.Start();
            };
            storeUpdateTimer.Start();
        }

        private void ApplyStoreUpdateState(StoreUpdateState state)
        {
            if (!isStorePackage || IsDisposed || Disposing) return;
            DateTime? attempted = null;
            try { if (storeUpdateCache != null) attempted = storeUpdateCache.LastAttemptUtc(DateTime.UtcNow); }
            catch (Exception) { }
            string tip = CompanionDistribution.StoreUpdateTip(state, attempted);
            btnCheckUpdates.Text = CompanionDistribution.UpdateButtonText(true, state);
            btnCheckUpdates.AccessibleName = btnCheckUpdates.Text;
            btnCheckUpdates.AccessibleDescription = tip;
            SetUpdateAvailable(state == StoreUpdateState.Available);
            uiToolTips.SetToolTip(btnCheckUpdates, tip);
            if (lblStoreUpdateInfo != null) {
                lblStoreUpdateInfo.Visible = true;
                lblStoreUpdateInfo.Text = CompanionDistribution.StoreUpdateDetails(state, attempted);
                lblStoreUpdateInfo.AccessibleDescription = tip;
            }
            if (itemCheckUpdates != null) itemCheckUpdates.Text = state == StoreUpdateState.Available
                ? Loc.T("Update available in Microsoft Store…") : CompanionDistribution.UpdateMenuText(true);
            if (itemCheckUpdates != null) itemCheckUpdates.ToolTipText = tip;
        }

        [DllImport("user32.dll", ExactSpelling = true)]
        private static extern bool SystemParametersInfoW(uint action, uint param, out bool enabled, uint flags);

        private void SetUpdateAvailable(bool available)
        {
            updateAvailable = available;
            btnCheckUpdates.ForeColor = available ? cGoldBright : cText;
            RefreshUpdatePulse();
        }

        private void RefreshUpdatePulse()
        {
            if (Disposing || IsDisposed || btnCheckUpdates == null || btnCheckUpdates.IsDisposed) return;
            SetUpdatePulseRunning(updateAvailable && btnCheckUpdates.Visible && AllowDashboardMotion());
        }

        private bool AllowDashboardMotion()
        {
            bool motion;
            const uint SPI_GETCLIENTAREAANIMATION = 0x1042;
            return WindowState != FormWindowState.Minimized && !SystemInformation.HighContrast
                && SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, out motion, 0) && motion;
        }

        private void SetUpdatePulseRunning(bool animate)
        {
            if (animate)
            {
                if (updatePulse == null)
                {
                    updatePulse = new Timer { Interval = 40 };
                    updatePulse.Tick += (s, e) => PaintUpdatePulse(updatePulseClock.Elapsed.TotalSeconds);
                }
                if (updatePulse.Enabled) return;
                updatePulseClock.Restart();
                PaintUpdatePulse(0);
                updatePulse.Start();
            }
            else
            {
                if (updatePulse != null) updatePulse.Stop();
                updatePulseClock.Reset();
                btnCheckUpdates.BackColor = cBtnBg;
                btnCheckUpdates.FlatAppearance.BorderColor = updateAvailable ? cGoldBright : cBorder;
            }
        }

        // One slow breath every three seconds. Keep the label and focus cues steady.
        private void PaintUpdatePulse(double seconds)
        {
            double amount = (1 - Math.Cos(seconds * (2 * Math.PI / 3))) / 2;
            btnCheckUpdates.BackColor = BlendUpdateColor(cBtnBg, Color.FromArgb(85, 61, 22), amount);
            btnCheckUpdates.FlatAppearance.BorderColor = BlendUpdateColor(cBorder, cGoldBright, amount);
        }

        private static Color BlendUpdateColor(Color from, Color to, double amount)
        {
            return Color.FromArgb(from.R + (int)Math.Round((to.R - from.R) * amount),
                from.G + (int)Math.Round((to.G - from.G) * amount),
                from.B + (int)Math.Round((to.B - from.B) * amount));
        }

        protected override void OnLoad(EventArgs e)
        {
            base.OnLoad(e);
            FitDashboardToWorkingArea(Screen.FromControl(this).WorkingArea);
        }

        private int DashboardRequiredClientHeight()
        {
            return Math.Max(dashboardScroll.AutoScrollMinSize.Height,
                dashboardStack.GetPreferredSize(new Size(dashboardStack.Width, 0)).Height + dashboardScroll.Padding.Vertical)
                + dashboardFooter.Height;
        }

        internal void FitDashboardToWorkingArea(Rectangle workArea)
        {
            if (dashboardStack == null) return;
            LayoutDashboardCards();
            float scale = btnSpanNow.Height / (float)DashboardActionHeight;
            Size desired = SizeFromClientSize(new Size((int)Math.Ceiling(548 * scale),
                DashboardRequiredClientHeight()));
            Size fitted = new Size(Math.Min(desired.Width, workArea.Width), Math.Min(desired.Height, workArea.Height));
            Bounds = new Rectangle(workArea.Left + (workArea.Width - fitted.Width) / 2,
                workArea.Top + (workArea.Height - fitted.Height) / 2, fitted.Width, fitted.Height);
            dashboardScroll.AutoScrollPosition = Point.Empty;
            PerformLayout();
            LayoutDashboardCards();
        }

        private void QueueDashboardFit()
        {
            if (!IsHandleCreated || !Visible || WindowState != FormWindowState.Normal) return;
            if (dashboardFitQueued) return;
            dashboardFitQueued = true;
            BeginInvoke(new Action(() =>
            {
                dashboardFitQueued = false;
                if (!IsDisposed && !Disposing && Visible && tutorialOverlay == null)
                    ResizeDashboardToWorkingArea(Screen.FromControl(this).WorkingArea);
            }));
        }

        internal void ResizeDashboardToWorkingArea(Rectangle workArea)
        {
            if (WindowState != FormWindowState.Normal) return;
            LayoutDashboardCards();
            int required = SizeFromClientSize(new Size(ClientSize.Width, DashboardRequiredClientHeight())).Height;
            int fitted = Math.Min(required, workArea.Height);
            if (fitted == Height) return;
            int top = Math.Max(workArea.Top, Math.Min(Top, workArea.Bottom - fitted));
            SetBounds(Left, top, Width, fitted, BoundsSpecified.Y | BoundsSpecified.Height);
            LayoutDashboardCards();
        }

        private void CompleteUpdateCheck(Action completion)
        {
            if (IsDisposed || Disposing || !IsHandleCreated) return;
            try
            {
                BeginInvoke(new Action(() =>
                {
                    updateCheckInProgress = false;
                    if (btnCheckUpdates != null) btnCheckUpdates.Enabled = true;
                    if (completion != null) completion();
                }));
            }
            catch (InvalidOperationException) { }
        }

        private void InitializeUI()
        {
            this.SuspendLayout();
            // Every coordinate below is authored against a 96-DPI baseline.
            // Explicit DPI scaling keeps the fixed dashboard geometry and its
            // fonts proportional on high-resolution and mixed-DPI displays.
            this.AutoScaleDimensions = new SizeF(96F, 96F);
            this.AutoScaleMode = AutoScaleMode.Dpi;
            this.DoubleBuffered = true;
            this.Font = new Font("Segoe UI", 9F);
            this.Text = GraphicsRecoveryTestBuild ? "Offhand Companion - " + (ForeverGraphicsRecoveryEnabled ? "FOREVER TEST 5" : RetailGraphicsRecoveryEnabled ? "RETAIL TEST 4" : "CLASSIC TEST 3") : "Offhand Companion " + FullVersion;
            this.ClientSize = new Size(548, 824);
            this.MinimumSize = new Size(500, 400);
            this.StartPosition = FormStartPosition.CenterScreen;
            this.FormBorderStyle = FormBorderStyle.Sizable;
            this.MaximizeBox = true;
            this.AutoScroll = false;
            this.BackColor = cBg;
            this.ForeColor = cText;
            uiToolTips = new ToolTip
            {
                AutoPopDelay = 12000,
                InitialDelay = 450,
                ReshowDelay = 100,
                ShowAlways = true
            };
            this.Disposed += (s, e) => { if (uiToolTips != null) uiToolTips.Dispose(); };

            // Load Application Icon if available
            // Use the same executable icon in the dashboard and its dialogs.
            Icon = CompanionUi.AppIcon;

            // Header Panel
            Panel headerPanel = new Panel();
            headerPanel.Location = new Point(0, 0);
            headerPanel.Size = new Size(548, 144);
            headerPanel.BackColor = Color.FromArgb(15, 15, 18);
            headerPanel.Paint += (s, e) =>
            {
                using (Pen pen = new Pen(cBorder, 2))
                {
                    e.Graphics.DrawLine(pen, 0, headerPanel.Height - 1, headerPanel.Width, headerPanel.Height - 1);
                }
            };
            this.Controls.Add(headerPanel);

            // Header Logo
            PictureBox logoBox = new PictureBox();
            logoBox.Location = new Point(14, 9);
            logoBox.Size = new Size(74, 74);
            logoBox.SizeMode = PictureBoxSizeMode.Zoom;
            logoBox.BackColor = Color.Transparent;

            try
            {
                using (Stream stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("Offhand.Companion.Resources.offhand-logo.png"))
                {
                    if (stream != null)
                    {
                        logoBox.Image = Image.FromStream(stream);
                    }
                }
            }
            catch { }

            if (logoBox.Image == null)
            {
                // Fallback to disk asset if running unpackaged
                string[] diskFallbacks = new string[] {
                    Path.Combine(AppDomain.CurrentDomain.BaseDirectory, @"..\Media\offhand-icon.png"),
                    Path.Combine(AppDomain.CurrentDomain.BaseDirectory, @"..\Media\offhand-logo.png"),
                    Path.Combine(AppDomain.CurrentDomain.BaseDirectory, @"Media\offhand-icon.png"),
                    Path.Combine(AppDomain.CurrentDomain.BaseDirectory, @"Media\offhand-logo.png"),
                    Path.Combine(AppDomain.CurrentDomain.BaseDirectory, @"..\Website\assets\offhand-icon.png")
                };
                foreach (string path in diskFallbacks)
                {
                    if (File.Exists(path))
                    {
                        try { logoBox.Image = Image.FromFile(path); break; } catch { }
                    }
                }
            }
            headerPanel.Controls.Add(logoBox);

            // Title
            Label titleLabel = lblHeaderTitle = new Label();
            titleLabel.Text = "OFFHAND";
            titleLabel.Location = new Point(102, 9);
            titleLabel.Size = new Size(365, 38);
            titleLabel.Font = new Font("Georgia", 22, FontStyle.Bold);
            titleLabel.ForeColor = cGold;
            titleLabel.BackColor = Color.Transparent;
            headerPanel.Controls.Add(titleLabel);

            Label tagline = lblHeaderTagline = new Label { Text = Loc.T("Dual-wield your monitors"), Location = new Point(104, 47),
                Size = new Size(365, 18), Font = new Font("Segoe UI", 9, FontStyle.Bold),
                ForeColor = cText, BackColor = Color.Transparent, AccessibleName = Loc.T("Brand tagline") };
            headerPanel.Controls.Add(tagline);

            // Descriptive subtitle follows the brand tagline.
            Label subLabel = lblHeaderSubtitle = new Label();
            subLabel.Text = Loc.T("Multi-Monitor Companion for World of Warcraft");
            subLabel.Location = new Point(104, 67);
            subLabel.Size = new Size(365, 18);
            subLabel.Font = new Font("Segoe UI", 8.5f);
            subLabel.ForeColor = cBrass;
            subLabel.BackColor = Color.Transparent;
            headerPanel.Controls.Add(subLabel);

            // Version
            Label verLabel = lblHeaderVersion = new Label();
            verLabel.Text = HeaderVersionText(null, false);
            verLabel.AccessibleName = Loc.T("Companion and detected addon versions");
            verLabel.UseMnemonic = false;
            verLabel.Location = new Point(104, 87);
            verLabel.Size = new Size(365, 14);
            verLabel.Font = new Font("Segoe UI", 7.5f, FontStyle.Italic);
            verLabel.ForeColor = cMuted;
            verLabel.BackColor = Color.Transparent;
            headerPanel.Controls.Add(verLabel);
            uiToolTips.SetToolTip(verLabel, Loc.T("Addon version comes from the running WoW client's installed files. Confirm Offhand is enabled in WoW; file detection does not confirm it is loaded."));

            Button website = CreateButton(Loc.T("Website"), 104, 86, 78, 25, cBtnBg, cText, cBorderDim);
            website.Click += (s, e) => OpenCommunityLink(CompanionDistribution.WebsiteUrl, Loc.T("the Offhand website"));
            headerPanel.Controls.Add(website);
            uiToolTips.SetToolTip(website, Loc.T("Open the Offhand website in your default browser."));

            Button discord = CreateButton("Discord", 190, 86, 78, 25, cBtnBg, cText, cBorderDim);
            discord.Click += (s, e) => OpenCommunityLink(CompanionDistribution.DiscordUrl, Loc.T("the Offhand Discord invite"));
            headerPanel.Controls.Add(discord);
            uiToolTips.SetToolTip(discord, Loc.T("Open the Offhand Discord invite in your default browser."));

            Button curseForge = CreateButton("CurseForge", 276, 86, 96, 25, cBtnBg, cText, cBorderDim);
            curseForge.Click += (s, e) => OpenCommunityLink(CompanionDistribution.CurseForgeUrl, Loc.T("Offhand on CurseForge"));
            headerPanel.Controls.Add(curseForge);
            uiToolTips.SetToolTip(curseForge, Loc.T("Open the Offhand addon page on CurseForge in your default browser."));

            languageButton = CreateButton("", 380, 86, 42, 25, cBtnBg, cGoldBright, cBorderDim);
            languageButton.Name = "Language";
            languageButton.AccessibleName = Loc.T("Language");
            languageButton.AccessibleDescription = Loc.T("Companion follows Windows or lets you choose one of 11 languages. Exit and reopen Companion to apply a change.");
            uiToolTips.SetToolTip(languageButton, languageButton.AccessibleName + "\r\n" + languageButton.AccessibleDescription);
            languageButton.Paint += DrawLanguageGlobe;
            languageButton.Click += (s, e) => ShowLanguageMenu(languageButton);
            headerPanel.Controls.Add(languageButton);

            btnHelp = CreateButton("?", 470, 12, 34, 34, cBtnPrimaryBg, cGoldBright, cGold);
            btnHelp.Anchor = AnchorStyles.Top | AnchorStyles.Right;
            btnHelp.Font = new Font("Georgia", 14, FontStyle.Bold);
            btnHelp.AccessibleName = Loc.T("Companion Help and Setup Guide");
            btnHelp.Click += (s, e) => { ShowHelpDialog(); };
            headerPanel.Controls.Add(btnHelp);
            uiToolTips.SetToolTip(btnHelp, Loc.T("Open the complete Companion setup, daily-use, recovery, and troubleshooting guide."));

            // Status Card
            statusPanel = CreateCardPanel(16, 102, 490, 184, "System Status");
            this.Controls.Add(statusPanel);
            lblStatusSummary = new Label { Text = Loc.T("Checking WoW..."), AutoEllipsis = true,
                Font = new Font("Segoe UI", 8.5f), ForeColor = cMuted,
                TextAlign = ContentAlignment.MiddleLeft, UseMnemonic = false,
                AccessibleName = Loc.T("System status summary") };
            statusPanel.Controls.Add(lblStatusSummary);
            lblStatusSummary.Click += (s, e) => { SetDashboardSectionExpanded(statusPanel, true, true); };

            lblWowStatus = new Label
            {
                Text = Loc.T("WoW: Checking..."),
                Location = new Point(0, 30),
                Size = new Size(490, 20),
                Font = new Font("Segoe UI", 9, FontStyle.Bold),
                ForeColor = cMuted
            };
            statusPanel.Controls.Add(lblWowStatus);

            lblAddonStatus = new Label
            {
                Text = Loc.T("Offhand addon: Checking..."),
                Location = new Point(0, 54),
                Size = new Size(490, 20),
                Font = new Font("Segoe UI", 9, FontStyle.Bold),
                ForeColor = cMuted
            };
            statusPanel.Controls.Add(lblAddonStatus);

            lblDisplayInfo = new Label
            {
                Text = Loc.T("Display layout: Checking..."),
                Location = new Point(10, 76),
                Size = new Size(470, 54),
                AutoSize = false,
                UseMnemonic = false,
                Font = new Font("Segoe UI", 8.5f),
                ForeColor = cMuted
            };
            statusPanel.Controls.Add(lblDisplayInfo);

            lblAddonReason = new Label
            {
                Text = "",
                Location = new Point(10, 134),
                Size = new Size(470, 42),
                AutoSize = false,
                UseMnemonic = false,
                Font = new Font("Segoe UI", 8.5f),
                ForeColor = cMuted
            };
            statusPanel.Controls.Add(lblAddonReason);

            checkAddon = CreateButton(Loc.T("Check again"), 0, 0, 160, 30, cBtnBg, cText, cBorder);
            checkAddon.Name = "CheckAddon";
            checkAddon.Click += (sender, args) => {
                // Refresh the selected client's files only. A manual check must
                // never enter the monitor timer's automatic span or repair path.
                bool anyRunning;
                using (Process selected = GetWoWProcess(out anyRunning))
                    UpdateClientStatus(selected == null ? null : TestOffhandAddonStatus(selected), anyRunning);
            };
            statusPanel.Controls.Add(checkAddon);

            // Ordinary display selection is kept separate from opt-in layout and launch tools.
            Panel configPanel = CreateCardPanel(16, 296, 490, 212, "Configuration");
            this.Controls.Add(configPanel);
            lblDisplayAlignment = new Label { Font = new Font("Segoe UI", 8.5f), ForeColor = cMuted,
                BackColor = Color.Transparent, UseMnemonic = false, AccessibleName = Loc.T("Windows display alignment") };
            configPanel.Controls.Add(lblDisplayAlignment);
            setupPrompt = new Label { Name = "SetupPrompt", Text = SetupInstruction(false), ForeColor = cText, UseMnemonic = false };
            setupPreview = new DisplayPreview { Name = "SetupPreview", AccessibleName = Loc.T("Span displays"),
                Font = new Font("Segoe UI", 8.5f) };
            configPanel.Controls.Add(setupPrompt);
            setupPreview.AllowMotion = AllowDashboardMotion;
            configPanel.Controls.Add(setupPreview);
            var configLayout = CreateDashboardGrid(configPanel, 1);
            var configLeft = CreateDashboardColumn(new Padding(0, 0, 6, 0));
            var configRight = CreateDashboardColumn(new Padding(6, 0, 0, 0));
            configLayout.Controls.Add(configLeft, 0, 0);
            configLayout.Controls.Add(configRight, 1, 0);
            Label lblMonitors = new Label { Text = Loc.T("Span displays"), AutoSize = true, Margin = new Padding(0, 0, 0, 6), ForeColor = cText, BackColor = Color.Transparent };
            configLeft.Controls.Add(lblMonitors);
            clbMonitors = new CheckedListBox { Width = 220, IntegralHeight = false, BackColor = cBtnBg, ForeColor = cText, BorderStyle = BorderStyle.FixedSingle };
            clbMonitors.CheckOnClick = true;
            clbMonitors.MouseMove += (s, e) => UpdateMonitorListTooltip(clbMonitors.IndexFromPoint(e.Location));
            clbMonitors.MouseLeave += (s, e) => UpdateMonitorListTooltip(-1);
            uiDisplays = ReadDisplays();
            for (int i = 0; i < uiDisplays.Count; i++)
                clbMonitors.Items.Add(FormatMonitorCheckLabel(uiDisplays[i], i), DefaultMonitorSelected(uiDisplays, i));
            configLeft.Controls.Add(clbMonitors);

            Label lblMainhand = new Label { Text = Loc.T("Mainhand (game)"), Height = 22, Margin = new Padding(0, 0, 0, 4),
                TextAlign = ContentAlignment.MiddleLeft, ForeColor = cText, BackColor = Color.Transparent };
            configRight.Controls.Add(lblMainhand);
            cmbMainhand = new ComboBox { Width = 220, Margin = Padding.Empty, DropDownStyle = ComboBoxStyle.DropDownList, BackColor = cCard, ForeColor = cText };
            CompanionUi.StyleCombo(cmbMainhand, (item, inEdit) =>
            {
                var choice = item as DisplayChoice;
                if (choice == null) return cmbMainhand.GetItemText(item);
                return inEdit || string.IsNullOrEmpty(choice.DropDownLabel) ? choice.Label : choice.DropDownLabel;
            });
            cmbMainhand.AccessibleName=Loc.T("Mainhand game display");
            cmbMainhand.DropDown += (s, e) => UpdateMainhandDropDownWidth();
            cmbMainhand.SelectedIndexChanged += (s, e) => UpdateMainhandTooltip();
            for (int i = 0; i < uiDisplays.Count; i++)
            {
                cmbMainhand.Items.Add(new DisplayChoice { Index = i, DeviceName = uiDisplays[i].DeviceName,
                    StableId = uiDisplays[i].StableId,
                    Label = FormatMainhandLabel(uiDisplays[i], i),
                    DropDownLabel = FormatMainhandDropDownLabel(uiDisplays[i], i) });
            }
            UpdateMainhandDropDownWidth();
            configRight.Controls.Add(cmbMainhand);
            swapDisplays = CreateButton(Loc.T("Swap screens"), 0, 0, 220, 30, cBtnBg, cText, cBorder);
            swapDisplays.Margin = new Padding(0, 6, 0, 6);
            swapDisplays.Enabled = false;
            swapDisplays.Click += (sender, args) => {
                // Apply the same edit as a dropdown selection. Never span
                // or silently confirm a changed physical display here.
                var connected = ReadDisplays();
                if (CanSwapDisplays(connected) && RemoteDesktop.Read() == RemoteDesktop.State.Local)
                    cmbMainhand.SelectedIndex = 1 - cmbMainhand.SelectedIndex;
                else RefreshDisplayControls(connected, true);
            };
            configPanel.Controls.Add(swapDisplays);

            chkSingleSplit = new CheckBox { Text = Loc.T("Single-display 32:9 split"), Size = new Size(220, 22), Margin = new Padding(0, 12, 0, 4), Font = new Font("Segoe UI", 9), ForeColor = cText, BackColor = Color.Transparent };
            configRight.Controls.Add(chkSingleSplit);
            FlowLayoutPanel sideRow = new FlowLayoutPanel
            {
                FlowDirection = FlowDirection.LeftToRight,
                WrapContents = false,
                Size = new Size(220, 24),
                Margin = Padding.Empty,
                Padding = Padding.Empty,
                BackColor = Color.Transparent
            };
            Label lblSingleSide = new Label { Text = Loc.T("Game side"), Size = new Size(90, 22), Margin = Padding.Empty,
                TextAlign = ContentAlignment.MiddleLeft, AutoEllipsis = true, ForeColor = cText, BackColor = Color.Transparent };
            sideRow.Controls.Add(lblSingleSide);
            cmbSingleSide = new ComboBox { Width = 100, Margin = Padding.Empty, DropDownStyle = ComboBoxStyle.DropDownList, BackColor = cCard, ForeColor = cText };
            CompanionUi.StyleCombo(cmbSingleSide);cmbSingleSide.AccessibleName=Loc.T("Game side on single display");
            cmbSingleSide.Items.AddRange(new object[] { Loc.T("Right"), Loc.T("Left") });
            cmbSingleSide.SelectedIndex = 0;
            sideRow.Controls.Add(cmbSingleSide);
            configRight.Controls.Add(sideRow);

            btnTrial = CreateButton(Loc.T("Test WoW Span"), 0, 0, 220, 30, cBtnBg, cText, cBorder);
            btnTrial.Margin = new Padding(0, 6, 0, 0);
            btnTrial.Click += (s, e) => InvokeSpanWindow(true, false, true);
            btnTrial.AccessibleDescription = Loc.T("Review the selected displays, then try the layout for 20 seconds. Undo returns WoW to its previous window.");
            uiToolTips.SetToolTip(btnTrial, btnTrial.AccessibleDescription);

            Button btnIdentifyDisplays = CreateButton(Loc.T("Identify Displays"), 0, 0, 220, 30, cBtnBg, cText, cBorder);
            btnIdentifyDisplays.Margin = Padding.Empty;
            btnIdentifyDisplays.Font = new Font("Segoe UI", 8.5f, FontStyle.Bold);
            btnIdentifyDisplays.Click += (sender, args) => ShowDisplayIdentifiers();
            configLeft.Controls.Add(btnIdentifyDisplays);

            Button displaySettings = CreateButton(Loc.T("Windows Display Settings"), 0, 0, 220, 30, cBtnBg, cText, cBorder);
            displaySettings.Margin = new Padding(0, 6, 0, 0);
            displaySettings.Font = btnIdentifyDisplays.Font;
            displaySettings.Click += (sender, args) => OpenWindowsDisplaySettings(this);
            configLeft.Controls.Add(displaySettings);
            configLeft.Controls.Add(btnTrial);
            chkControllerAim = new CheckBox { Text = Loc.T("Align Gamepad Aim"), AutoSize = true, Visible = false,
                Margin = new Padding(0, 6, 0, 0), ForeColor = cText, BackColor = Color.Transparent,
                Checked = ForeverControllerAim.Enabled(appSettings),
                AccessibleDescription = Loc.T("Align gamepad targeting on Mainhand with a full second display or the selected Secondary Area. The larger WoW window can reduce performance.") };
            uiToolTips.SetToolTip(chkControllerAim, chkControllerAim.AccessibleDescription);
            chkControllerAim.Click += (sender, args) =>
            {
                bool previous = ForeverControllerAim.Enabled(appSettings);
                if (chkControllerAim.Checked && !previous)
                {
                    MonitorSelection.Plan plan = null;
                    try { plan = GetMonitorPlan(ReadDisplays()); }
                    catch (InvalidOperationException) { /* The user can finish selecting displays before spanning. */ }
                    DialogResult choice;
                    SuspendUiPolling();
                    try
                    {
                        choice = MessageBox.Show(this, ForeverControllerAim.EnableConfirmation(plan), Loc.T("Align Gamepad Aim?"),
                            MessageBoxButtons.OKCancel, MessageBoxIcon.Information, MessageBoxDefaultButton.Button2);
                    }
                    finally { ResumeUiPolling(); }
                    if (choice != DialogResult.OK)
                    {
                        chkControllerAim.Checked = previous;
                        return;
                    }
                }
                appSettings[ForeverControllerAim.Setting] = chkControllerAim.Checked.ToString();
                if (!SaveConfig())
                {
                    chkControllerAim.Checked = previous;
                    appSettings[ForeverControllerAim.Setting] = previous.ToString();
                    return;
                }
                AddLog(Loc.T("Forever gamepad aim ") + (chkControllerAim.Checked ? Loc.T("on") : Loc.T("off")) + Loc.T(". Click Span WoW Now to apply."));
            };
            configRight.Controls.Add(chkControllerAim);
            lblControllerAimStatus = new Label { AutoSize = true, MaximumSize = new Size(220, 0), Visible = false,
                Margin = new Padding(0, 2, 0, 0), ForeColor = cMuted, BackColor = Color.Transparent };
            configRight.Controls.Add(lblControllerAimStatus);

            uiToolTips.SetToolTip(lblDisplayAlignment, Loc.T("See your displays to scale in Advanced > Display Diagnostics."));
            uiToolTips.SetToolTip(displaySettings, Loc.T("Identify and rearrange your monitors in Windows, then span WoW again."));

            advancedPanel = CreateCardPanel(16, 510, 490, 170, "Advanced Options");
            this.Controls.Add(advancedPanel);
            lblStoreUpdateInfo = new Label { Text = CompanionDistribution.StoreUpdateDetails(StoreUpdateState.NotChecked, null),
                AutoSize = false, Font = new Font("Segoe UI", 8.5f), ForeColor = cMuted, BackColor = Color.Transparent,
                UseMnemonic = false, Visible = isStorePackage, AccessibleName = Loc.T("Store update check status") };
            advancedPanel.Controls.Add(lblStoreUpdateInfo);
            var advancedLayout = CreateDashboardGrid(advancedPanel, 2);
            var layoutOptions = CreateDashboardColumn(new Padding(0, 0, 6, 8));
            var profileOptions = CreateDashboardColumn(new Padding(6, 0, 0, 8));
            var autoOptions = CreateDashboardColumn(new Padding(0, 0, 6, 0));
            var standardOptions = CreateDashboardColumn(new Padding(6, 0, 0, 0));
            advancedLayout.Controls.Add(layoutOptions, 0, 0);
            advancedLayout.Controls.Add(profileOptions, 1, 0);
            advancedLayout.Controls.Add(autoOptions, 0, 1);
            advancedLayout.Controls.Add(standardOptions, 1, 1);

            btnPartialSpan = CreateButton(Loc.T("Workspace layout (standard)…"), 0, 0, 220, 30, cBtnBg, cText, cBorder);
            btnPartialSpan.Margin = Padding.Empty;
            btnPartialSpan.Click += (sender, args) => EditPartialSpan();
            layoutOptions.Controls.Add(btnPartialSpan);
            btnWorkspaceProfiles = CreateButton(Loc.T("Workspace profiles..."), 0, 0, 220, 30, cBtnBg, cText, cBorder);
            btnWorkspaceProfiles.Margin = Padding.Empty;
            btnWorkspaceProfiles.Click += (sender, args) => EditWorkspaceProfiles();
            profileOptions.Controls.Add(btnWorkspaceProfiles);
            btnUseStandardLayout = CreateButton(Loc.T("Use standard display layout"), 0, 0, 220, 30, cBtnBg, cText, cBorder);
            btnUseStandardLayout.Margin = Padding.Empty;
            btnUseStandardLayout.Click += (sender, args) => EditWorkspaceLayout(true);
            standardOptions.Controls.Add(btnUseStandardLayout);
            uiToolTips.SetToolTip(btnUseStandardLayout, Loc.T("Turn off custom workspaces and review the standard display selection. Saved workspace profiles remain available. Click Span WoW Now afterward to apply."));
            chkAutoSpan = new CheckBox
            {
                Text = Loc.T("Auto-span WoW on launch"),
                Size = new Size(220, 22),
                Margin = new Padding(0, 0, 0, 4),
                Font = new Font("Segoe UI", 9),
                ForeColor = cText,
                BackColor = Color.Transparent,
                Checked = CompanionDefaults.AutoSpanOnLaunch
            };
            chkAutoSpan.CheckedChanged += (s, e) =>
            {
                if (!chkAutoSpan.Checked) clientSelection.CancelForeverRelaunch();
                if (itemAuto != null) itemAuto.Checked = chkAutoSpan.Checked;
                AddLog(Loc.T("Auto-Span on launch: ") + chkAutoSpan.Checked);
            };
            autoOptions.Controls.Add(chkAutoSpan);

            FlowLayoutPanel delayRow = new FlowLayoutPanel
            {
                FlowDirection = FlowDirection.LeftToRight,
                WrapContents = false,
                Size = new Size(220, 24),
                Margin = new Padding(0, 0, 0, 4),
                Padding = Padding.Empty,
                BackColor = Color.Transparent
            };
            lblDelay = new Label { Text = Loc.T("Auto-span delay (sec)"), Size = new Size(130, 22), Margin = Padding.Empty,
                TextAlign = ContentAlignment.MiddleLeft, AutoEllipsis = true, ForeColor = cText, BackColor = Color.Transparent };
            delayRow.Controls.Add(lblDelay);
            numDelaySpan = new NumericUpDown { Width = 60, Minimum = 0, Maximum = 60, Value = 15, Margin = Padding.Empty, BackColor = cCard, ForeColor = cText };
            numDelaySpan.AccessibleName = Loc.T("Auto-span delay in seconds");
            delayRow.Controls.Add(numDelaySpan);
            autoOptions.Controls.Add(delayRow);

            uiToolTips.SetToolTip(btnWorkspaceProfiles,Loc.T("Save and manage named display plans. After loading a plan, click Span WoW Now and type /reload in WoW."));
            uiToolTips.SetToolTip(btnPartialSpan, Loc.T("Edit a custom workspace or return to a standard display layout."));

            uiToolTips.SetToolTip(chkAutoSpan,
                Loc.T("Select Windowed in WoW. To allow unattended spans after the delay, choose Don't ask again when you confirm Span WoW Now. Confirm custom layouts once on the same monitors."));
            uiToolTips.SetToolTip(lblDelay,
                Loc.T("Wait time before automatically spanning a newly detected WoW window. Use 0 for immediate pre-login spanning."));
            uiToolTips.SetToolTip(numDelaySpan,
                Loc.T("CoA defaults to 0 seconds for pre-login spanning. Other clients default to 15 seconds. A delay you set applies to all clients."));
            uiToolTips.SetToolTip(btnIdentifyDisplays,
                Loc.T("Temporarily label every connected screen with the same Display number and role used by Offhand."));
            uiToolTips.SetToolTip(lblMonitors,
                Loc.T("Select every display that should form WoW's borderless virtual desktop."));
            UpdateMonitorListTooltip(-1);
            UpdateMainhandTooltip();
            uiToolTips.SetToolTip(chkSingleSplit,
                Loc.T("For one 32:9 or 32:10 super-ultrawide only: divide that display into a game half and workspace half. Leave disabled for ordinary single-monitor use."));
            uiToolTips.SetToolTip(cmbSingleSide,
                Loc.T("Choose which half of a single super-ultrawide contains the game view."));

            string savedDevices, savedIdentities;
            bool useStableIdentities = MonitorSelection.HasSavedIdentitySettings(appSettings);
            appSettings.TryGetValue("MonitorIdentities", out savedIdentities);
            if (appSettings.TryGetValue("MonitorDevices", out savedDevices) || useStableIdentities)
            {
                string wantedValues = useStableIdentities ? savedIdentities : savedDevices;
                var wanted = new HashSet<string>((wantedValues ?? "").Split(new char[] { '|' }, StringSplitOptions.RemoveEmptyEntries), StringComparer.OrdinalIgnoreCase);
                for (int i = 0; i < clbMonitors.Items.Count; i++)
                    clbMonitors.SetItemChecked(i, useStableIdentities ? HasSelectedIdentity(wanted,uiDisplays,i) : wanted.Contains(uiDisplays[i].DeviceName ?? ""));
            }
            else if (appSettings.ContainsKey("Monitors"))
            {
                string[] saved = appSettings["Monitors"].Split(new char[] { ',' }, StringSplitOptions.RemoveEmptyEntries);
                for (int i = 0; i < clbMonitors.Items.Count; i++) clbMonitors.SetItemChecked(i, false);
                foreach (string m in saved) { int idx; if (int.TryParse(m, out idx) && idx >= 0 && idx < clbMonitors.Items.Count) clbMonitors.SetItemChecked(idx, true); }
            }

            string savedMainhand, savedMainhandIdentity;
            appSettings.TryGetValue("MainhandDevice", out savedMainhand);
            appSettings.TryGetValue("MainhandIdentity", out savedMainhandIdentity);
            for (int i = 0; i < cmbMainhand.Items.Count; i++)
            {
                var choice = (DisplayChoice)cmbMainhand.Items[i];
                if ((useStableIdentities && MonitorSelection.FindDisplay(uiDisplays,savedMainhandIdentity,null)==i)
                    || (!useStableIdentities && string.Equals(choice.DeviceName,savedMainhand,StringComparison.OrdinalIgnoreCase))) { cmbMainhand.SelectedIndex = i; break; }
            }
            if (cmbMainhand.SelectedIndex < 0 && cmbMainhand.Items.Count > 0
                && string.IsNullOrWhiteSpace(savedMainhand)&&string.IsNullOrWhiteSpace(savedMainhandIdentity))
            {
                for (int i = 0; i < uiDisplays.Count; i++)
                    if (uiDisplays[i].Primary) { cmbMainhand.SelectedIndex = i; break; }
                if (cmbMainhand.SelectedIndex < 0) cmbMainhand.SelectedIndex = 0;
            }
            chkSingleSplit.Checked = appSettings.ContainsKey("SingleDisplaySplit") && appSettings["SingleDisplaySplit"] == "True";
            if (appSettings.ContainsKey("SingleGameSide") && appSettings["SingleGameSide"].Equals("LEFT", StringComparison.OrdinalIgnoreCase)) cmbSingleSide.SelectedIndex = 1;

            cmbMainhand.SelectedIndexChanged += (s, e) => { if(!refreshingDisplayControls)displaySelectionEdited=true;SaveDisplaySettingsFromControls(); };
            chkSingleSplit.CheckedChanged += (s, e) => { if(!refreshingDisplayControls)displaySelectionEdited=true;cmbSingleSide.Enabled = chkSingleSplit.Checked; SaveDisplaySettingsFromControls(); UpdateDashboardNavigation(); };
            cmbSingleSide.SelectedIndexChanged += (s, e) => { if(!refreshingDisplayControls)displaySelectionEdited=true;SaveDisplaySettingsFromControls(); };
            clbMonitors.ItemCheck += (s, e) => {
                if (!this.IsHandleCreated||refreshingDisplayControls) return;
                int generation = displaySelectionGeneration;
                if (clbMonitors.Focused && e.NewValue == CheckState.Checked && CanSuggestWorkspaces())
                {
                    var draft = DisplaySelectionFeedback.ThirdDisplayDraft(uiDisplays, CheckedDisplayIndices(),
                        cmbMainhand.SelectedIndex, e.Index);
                    if (draft != null)
                    {
                        // Keep the live pair intact. Only the editor's validated Save
                        // can change the layout. Never persist a three-check standard plan.
                        e.NewValue = e.CurrentValue;
                        BeginInvoke(new Action(() => {
                            if (!IsDisposed && generation == displaySelectionGeneration && CanSuggestWorkspaces()
                                && cmbMainhand.SelectedIndex == draft[0] && clbMonitors.CheckedItems.Count == 2
                                && clbMonitors.GetItemChecked(draft[0]) && clbMonitors.GetItemChecked(draft[1]))
                                EditWorkspaceLayout(false, draft);
                        }));
                        return;
                    }
                }
                displaySelectionEdited=true;
                this.BeginInvoke(new Action(() => {
                    // ItemCheck is raised for programmatic rebuilds as well as
                    // player clicks. A rebuild advances the generation before
                    // this deferred callback runs, so only real input is saved.
                    if (!IsDisposed && generation == displaySelectionGeneration)
                        SaveDisplaySettingsFromControls();
                }));
            };
            cmbSingleSide.Enabled = chkSingleSplit.Checked;
            UpdatePartialControls();

            if (appSettings.ContainsKey("AutoSpan")) chkAutoSpan.Checked = appSettings["AutoSpan"] == "True";
            if (GraphicsRecoveryTestBuild)
            {
                // Candidate must not auto-span a launch before its scope is reviewed.
                // Do not overwrite the user's saved public Companion preference.
                chkAutoSpan.Checked = false;
                chkAutoSpan.Enabled = false;
            }
            if (appSettings.ContainsKey("DelaySpan")) numDelaySpan.Value = PreferenceFile.Delay(appSettings["DelaySpan"]);

            chkAutoSpan.CheckedChanged += (s, e) =>
            {
                if (RemoteDesktop.Read() != RemoteDesktop.State.Local) return;
                appSettings["AutoSpan"] = chkAutoSpan.Checked.ToString();
                SaveConfig();
            };
            numDelaySpan.ValueChanged += (s, e) => SaveSpanDelay();
            numDelaySpan.KeyUp += (s, e) =>
            {
                if ((e.KeyCode >= Keys.D0 && e.KeyCode <= Keys.D9) || (e.KeyCode >= Keys.NumPad0 && e.KeyCode <= Keys.NumPad9)
                    || e.KeyCode == Keys.Enter || e.KeyCode == Keys.Delete || e.KeyCode == Keys.Back)
                    SaveSpanDelay();
                if (e.KeyCode == Keys.Enter) { e.Handled = true; this.ActiveControl = null; }
            };
            // Migrate legacy numeric monitor indices only when every saved
            // display is currently connected. Never erase evidence of a
            // disconnected display merely because Windows renumbered screens.
            if (!appSettings.ContainsKey("MonitorDevices"))
            {
                bool completeLegacySelection = true;
                string legacySelection;
                if (appSettings.TryGetValue("Monitors", out legacySelection))
                {
                    foreach (string token in legacySelection.Split(new char[] { ',' }, StringSplitOptions.RemoveEmptyEntries))
                    {
                        int index;
                        if (!int.TryParse(token, out index) || index < 0 || index >= uiDisplays.Count)
                        {
                            completeLegacySelection = false;
                            break;
                        }
                    }
                }
                if (completeLegacySelection) SaveDisplaySettingsFromControls();
            }


            // Action Buttons
            btnSpanNow = CreateButton(Loc.T("Span WoW Now"), 16, 522, 158, DashboardActionHeight, cBtnPrimaryBg, cGoldBright, cGold);
            btnSpanNow.Click += (s, e) => { InvokeSpanWindow(true); };
            btnSpanNow.MouseEnter += (s, e) => { if (setupPreview != null) setupPreview.PreviewSpan(); };
            btnSpanNow.Enter += (s, e) => { if (setupPreview != null && ShowFocusCues) setupPreview.PreviewSpan(); };
            this.Controls.Add(btnSpanNow);
            uiToolTips.SetToolTip(btnSpanNow, (btnSpanNow.Text == "Span WoW Now" ? "" : "Span WoW Now\r\n") +
                Loc.T("Select Windowed in WoW's Graphics settings before spanning. ") + FirstSetupSpanInstruction +
                Loc.T(" After setup, type /reload once to load a new or changed layout."));

            btnRestoreNow = CreateButton(Loc.T("Restore Window"), 182, 522, 158, DashboardActionHeight, cBtnBg, cText, cBorder);
            btnRestoreNow.FlatAppearance.BorderColor = cBorderDim;
            btnRestoreNow.Font = new Font("Segoe UI", 9);
            btnRestoreNow.Click += (s, e) => { InvokeRestoreWindow(true); };
            this.Controls.Add(btnRestoreNow);
            uiToolTips.SetToolTip(btnRestoreNow, (btnRestoreNow.Text == "Restore Window" ? "" : "Restore Window\r\n") +
                Loc.T("Return WoW to the bordered bounds remembered before spanning. Missing-display recovery still fills the surviving Mainhand. Automatic spanning pauses for that WoW process until Span WoW Now is used."));

            // Color status is advisory and never gates Span or auto-spanning.
            Panel colorPanel = CreateCardPanel(16, 570, 490, 206, "Display Diagnostics");
            this.Controls.Add(colorPanel);
            displayPreview = new DisplayPreview { Location = new Point(10, 28), Size = new Size(470, 120),
                Font = new Font("Segoe UI", 8.5f) };
            colorPanel.Controls.Add(displayPreview);
            displayPreview.Name = "DiagnosticPreview";
            uiToolTips.SetToolTip(displayPreview, Loc.T("Your displays are shown to scale. Gold marks Mainhand, teal marks the Offhand workspace and a dashed line outlines the WoW window."));
            lblColorModes = new Label { Text = Loc.T("Color mode: Checking..."), Location = new Point(10, 28),
                Size = new Size(470, 38), Font = new Font("Segoe UI", 8.5f), ForeColor = cText, UseMnemonic = false };
            colorPanel.Controls.Add(lblColorModes);
            lblColorWarning = new Label { Text = "", Location = new Point(10, 68), Size = new Size(470, 44),
                Font = new Font("Segoe UI", 8.5f), ForeColor = cMuted, UseMnemonic = false };
            colorPanel.Controls.Add(lblColorWarning);
            lblScaleInfo = new Label { Text = "", Location = new Point(10, 116), Size = new Size(470, 34),
                Font = new Font("Segoe UI", 8.5f), ForeColor = cMuted, UseMnemonic = false };
            colorPanel.Controls.Add(lblScaleInfo);
            Button colorHelp = CreateButton(Loc.T("Display Troubleshooting"), 10, 160, 224, 30, cBtnBg, cText, cBorderDim);
            colorHelp.Click += (s, e) => { ShowHelpDialog(true); };
            colorPanel.Controls.Add(colorHelp);
            Button colorCopy = CreateButton(Loc.T("Copy Display Diagnostics"), 244, 160, 236, 30, cBtnBg, cText, cBorderDim);
            colorCopy.Click += (s, e) => { CopyColorDiagnostics(); };
            colorPanel.Controls.Add(colorCopy);

            // Activity Log Card
            Panel logPanel = CreateCardPanel(16, 788, 490, 200, "Activity Log");
            this.Controls.Add(logPanel);

            logBox = new RichTextBox
            {
                Location = new Point(4, 28),
                Size = new Size(482, 166),
                BackColor = cLogBg,
                ForeColor = cLogText,
                BorderStyle = BorderStyle.None,
                Font = new Font("Consolas", 8.5f),
                ReadOnly = true,
                DetectUrls = false,
                ScrollBars = RichTextBoxScrollBars.Vertical,
                WordWrap = true,
                TabStop = false
            };
            logPanel.Controls.Add(logBox);

            // Footer Buttons
            Button btnMinimize = CreateButton(Loc.T("Minimize to Tray"), 16, 1000, 152, 30, cBtnBg, cMuted, cBorderDim);
            btnMinimize.Click += (s, e) =>
            {
                // Hiding removes the taskbar button without recreating the dashboard window.
                this.Hide();
                if (spanVerificationTimer == null)
                    trayIcon.ShowBalloonTip(2000, Loc.T("Offhand Running in Tray"), Loc.T("Monitoring in background. Double-click tray icon to restore."), ToolTipIcon.Info);
            };
            this.Controls.Add(btnMinimize);
            uiToolTips.SetToolTip(btnMinimize, Loc.T("Hide the dashboard while keeping the Companion and launch monitor running in the Windows notification tray."));

            btnCheckUpdates = CreateButton(CompanionDistribution.UpdateButtonText(isStorePackage), 182, 1000, 158, 30, cBtnBg, cText, cBorder);
            btnCheckUpdates.Click += (s, e) => { CheckForUpdates(); };
            VisibleChanged += (s, e) => RefreshUpdatePulse();
            this.Controls.Add(btnCheckUpdates);
            uiToolTips.SetToolTip(btnCheckUpdates, isStorePackage
                ? CompanionDistribution.StoreUpdateTip(StoreUpdateState.NotChecked)
                : Loc.T("Contact the official GitHub Releases API once to compare versions. The Companion never checks for updates automatically."));

            Button btnExit = CreateButton(Loc.T("Exit Companion"), 356, 1000, 152, 30, cBtnDanger, Color.FromArgb(235, 130, 130), Color.FromArgb(140, 45, 45));
            btnExit.Click += (s, e) => { ExitApplication(); };
            this.Controls.Add(btnExit);
            uiToolTips.SetToolTip(btnExit, Loc.T("Stop monitoring and fully exit the Companion. Closing the title-bar X only minimizes it to the tray."));

            ArrangeDashboard(headerPanel, statusPanel, configPanel, advancedPanel, colorPanel, logPanel,
                new Control[] { btnSpanNow, btnRestoreNow },
                new Control[] { btnMinimize, btnCheckUpdates, btnExit });
            CompanionUi.StyleScrollbars(this);

            this.FormClosing += (s, e) =>
            {
                if (cancelLayoutTrial != null) cancelLayoutTrial();
                if (!isExplicitExit && e.CloseReason == CloseReason.UserClosing)
                {
                    e.Cancel = true;
                    this.Hide();
                    if (tutorialOverlay != null) EndDashboardTutorial(true);
                    if (spanVerificationTimer == null)
                        trayIcon.ShowBalloonTip(1500, Loc.T("Offhand Minimized"), Loc.T("Running in System Tray. Right-click or double-click to control."), ToolTipIcon.Info);
                }
                else if (!e.Cancel)
                {
                    windowCoverage.Stop();
                    if (tutorialOverlay != null) EndDashboardTutorial(!isExplicitExit);
                }
            };
            this.FormClosed += (s, e) => clientSelection.ForgetCoARelaunch();
            this.FormClosed += (s, e) => clientSelection.ForgetForeverRelaunch();
            this.ResumeLayout(false);
        }

        internal static bool TutorialNeeded(Dictionary<string, string> settings)
        {
            string value;
            bool seen;
            return !settings.TryGetValue("CompanionTutorialSeen", out value) || !bool.TryParse(value, out seen) || !seen;
        }

        internal static bool UpdateNoticeNeeded(Dictionary<string, string> settings)
        {
            // Fresh installations see the review alone. Future upgrade
            // notices do not depend on whether the optional tour was taken.
            if (TutorialNeeded(settings) && !settings.ContainsKey("CompanionLastSeenVersion")) return false;
            string value;
            CompanionReleaseVersion seen, current;
            if (!CompanionReleaseVersion.TryParse(BaseVersion, out current)) return false;
            return !settings.TryGetValue("CompanionLastSeenVersion", out value)
                || !CompanionReleaseVersion.TryParse(value, out seen)
                || current.CompareTo(seen) > 0;
        }

        internal static bool RememberCompanionVersion(Dictionary<string, string> settings)
        {
            string value;
            CompanionReleaseVersion seen, current;
            if (!CompanionReleaseVersion.TryParse(BaseVersion, out current)) return false;
            if (settings.TryGetValue("CompanionLastSeenVersion", out value)
                && CompanionReleaseVersion.TryParse(value, out seen) && seen.CompareTo(current) >= 0) return false;
            settings["CompanionLastSeenVersion"] = BaseVersion;
            return true;
        }

        private List<TutorialStep> CreateTutorialSteps()
        {
            // A tour opened from Help pauses live status polling.
            MonitorSelection.Plan plan = null;
            try { plan = GetMonitorPlan(uiDisplays); }
            catch (InvalidOperationException) { /* Show physical displays until the selection is confirmed. */ }
            displayPreview.SetLayout(uiDisplays, plan);
            return new List<TutorialStep> {
                new TutorialStep(languageButton.AccessibleName, languageButton.AccessibleDescription, languageButton),
                new TutorialStep(cmbWowClient.AccessibleName, Loc.T("Log in to a character with Offhand enabled and select Windowed in WoW's Graphics settings. ") +
                    uiToolTips.GetToolTip(cmbWowClient), cmbWowClient),
                new TutorialStep(Loc.T("Select and identify displays"), IsCustomSelection()
                    ? Loc.T("A custom layout is active. Use Identify Displays to match the numbers to your desk. To change the selected displays, open Advanced > Workspace layout.")
                    : Loc.T("Use Identify Displays to match the numbers to your desk. Check the screens you want WoW to span. For a single ultrawide, select it and use the split option on the right."), clbMonitors),
                new TutorialStep(Loc.T("Choose Mainhand and check alignment"), Loc.T("Mainhand is where you play. If the display positions differ from your desk, open Windows Display Settings. Choose Identify, drag the numbered displays into place, and select Apply."), cmbMainhand),
                new TutorialStep(btnSpanNow.Text, Loc.T("For first-time setup, type /offhand guide, choose Use Companion and wait for the guide to ask you to span.") +
                    " " + Loc.T("Click Span WoW Now and confirm when you're ready."), btnSpanNow),
                new TutorialStep(Loc.T("Finish setup in WoW"), FirstSetupSpanInstruction + " " +
                    Loc.T("For manual calibration, choose Adjust alignment and scale instead. Follow the prompts to create or select a Mainhand HUD layout."), spanExpectation),
                new TutorialStep(btnTrial.Text, Loc.T("Try a layout for 20 seconds. Choose Keep span to keep it, or let the timer run out to restore the previous window."), btnTrial),
                new TutorialStep(btnRestoreNow.Text, Loc.T("Return WoW to its previous window. Auto-span pauses for this session until you click Span WoW Now again."), btnRestoreNow),
                new TutorialStep(Loc.T("Workspace layout"), Loc.T("Use a custom area only when you want an unequal split, only part of another monitor, or extra workspace regions. Two physical monitors alone do not require the two-monitor custom editor."), btnPartialSpan),
                new TutorialStep(btnWorkspaceProfiles.Text, uiToolTips.GetToolTip(btnWorkspaceProfiles), btnWorkspaceProfiles),
                new TutorialStep(chkAutoSpan.Text, uiToolTips.GetToolTip(chkAutoSpan), chkAutoSpan),
                new TutorialStep(Loc.T("Display Diagnostics"), uiToolTips.GetToolTip(displayPreview), displayPreview),
                new TutorialStep(btnHelp.AccessibleName, Loc.T("Choose Finish to return to the dashboard. Open Help with the ? button to replay the tour or troubleshoot a problem."), btnHelp)
            };
        }

        internal void StartDashboardTutorial()
        {
            if (tutorialOverlay != null || IsDisposed || uiInteractionPaused) return;
            tutorialPreviousPage = advancedPage;
            tutorialPreviousScroll = new Point(-dashboardScroll.AutoScrollPosition.X, -dashboardScroll.AutoScrollPosition.Y);
            tutorialPreviousFocus = ActiveControl;
            tutorialPreviousAccept = AcceptButton;
            tutorialSections = new Dictionary<Panel,bool>();
            foreach (var section in dashboardSections.Values) tutorialSections[section.Panel] = section.Expanded;
            SuspendUiPolling();
            foreach (var section in dashboardSections.Values)
                if (section.CanCollapse) SetDashboardSectionExpanded(section.Panel, false, false);
            SelectDashboardPage(false);
            tutorialSteps = CreateTutorialSteps();
            tutorialIndex = 0;
            tutorialOverlay = new TutorialOverlay();
            tutorialCard = new Panel { BackColor = cCard, AccessibleName = Loc.T("Tutorial explanation") };
            tutorialCard.Paint += (sender,args) => {
                using (var pen = new Pen(cBorderDim)) args.Graphics.DrawRectangle(pen,0,0,tutorialCard.Width-1,tutorialCard.Height-1);
            };
            tutorialProgress = new Label { ForeColor = cMuted, Font = new Font("Segoe UI",8.5f), UseMnemonic = false };
            tutorialTitle = new Label { ForeColor = cGoldBright, Font = new Font("Segoe UI",11,FontStyle.Bold), UseMnemonic = false };
            tutorialBody = new Label { ForeColor = cText, Font = new Font("Segoe UI",9), UseMnemonic = false };
            tutorialBack = CreateButton(Loc.T("Back"),0,0,76,32,cBtnBg,cText,cBorderDim);
            tutorialNext = CreateButton(Loc.T("Next"),0,0,92,32,cBtnPrimaryBg,cGoldBright,cGold);
            tutorialSkip = CreateButton(Loc.T("Skip tour"),0,0,86,32,cBtnBg,cText,cBorderDim);
            tutorialBack.Click += (sender,args) => MoveDashboardTutorial(-1);
            tutorialNext.Click += (sender,args) => MoveDashboardTutorial(1);
            tutorialSkip.Click += (sender,args) => EndDashboardTutorial(true);
            tutorialCard.Controls.AddRange(new Control[] { tutorialProgress,tutorialTitle,tutorialBody,tutorialSkip,tutorialBack,tutorialNext });
            tutorialOverlay.Controls.Add(tutorialCard);
            AcceptButton = tutorialNext;
            RenderDashboardTutorial();
        }

        internal void MoveDashboardTutorial(int direction)
        {
            if (tutorialOverlay == null) return;
            if (direction > 0 && tutorialIndex == tutorialSteps.Count-1) { EndDashboardTutorial(true); return; }
            tutorialIndex = Math.Max(0,Math.Min(tutorialSteps.Count-1,tutorialIndex+direction));
            RenderDashboardTutorial();
        }

        internal void EndDashboardTutorial(bool remember)
        {
            if (tutorialOverlay == null) return;
            var overlay = tutorialOverlay;
            tutorialOverlay = null;
            Controls.Remove(overlay);
            dashboardScroll.Enabled = dashboardFooter.Enabled = true;
            if (trayIcon != null && trayIcon.ContextMenuStrip != null) trayIcon.ContextMenuStrip.Enabled = true;
            AcceptButton = tutorialPreviousAccept;
            foreach (var section in tutorialSections) SetDashboardSectionExpanded(section.Key,section.Value,false);
            SelectDashboardPage(tutorialPreviousPage);
            dashboardScroll.AutoScrollPosition = tutorialPreviousScroll;
            overlay.Dispose();
            if (tutorialPreviousFocus != null && !tutorialPreviousFocus.IsDisposed && tutorialPreviousFocus.CanFocus) tutorialPreviousFocus.Focus();
            if (remember) { appSettings["CompanionTutorialSeen"] = "True"; SaveConfig(); }
            ResumeUiPolling();
        }

        private Rectangle TutorialBounds(Control target)
        {
            int x = 0, y = 0;
            Control current = target;
            while (current != null && current != this) {
                x += current.Left;
                y += current.Top;
                current = current.Parent;
            }
            return current == this ? new Rectangle(x,y,target.Width,target.Height) : Rectangle.Empty;
        }

        internal void RenderDashboardTutorial()
        {
            if (tutorialOverlay == null || tutorialRendering || ClientSize.Width < 1 || ClientSize.Height < 1) return;
            tutorialRendering = true;
            try {
                var overlay = tutorialOverlay;
                Controls.Remove(overlay);
                dashboardScroll.Enabled = dashboardFooter.Enabled = true;
                var step = tutorialSteps[tutorialIndex];
                bool showAdvanced = advancedPanel.Contains(step.Target) || diagnosticsPanel.Contains(step.Target);
                if (advancedPage != showAdvanced) SelectDashboardPage(showAdvanced);
                foreach (var section in dashboardSections.Values) {
                    bool expand = section.Panel.Contains(step.Target);
                    if (section.CanCollapse && section.Expanded != expand)
                        SetDashboardSectionExpanded(section.Panel, expand, false);
                }
                LayoutDashboardCards();
                float scale = btnSpanNow.Height/(float)DashboardActionHeight;
                int inset = (int)Math.Ceiling(14*scale), gap = (int)Math.Ceiling(10*scale);
                tutorialProgress.Text = Loc.T("COMPANION TUTORIAL  ") + (tutorialIndex+1) + " / " + tutorialSteps.Count;
                tutorialTitle.Text = step.Title;
                tutorialBody.Text = step.Body;
                int width = Math.Min((int)Math.Ceiling(440*scale),ClientSize.Width-2*gap);
                int textWidth = Math.Max(1,width-2*inset), y = inset;
                foreach (Label label in new[] { tutorialProgress,tutorialTitle,tutorialBody }) {
                    int height = TextRenderer.MeasureText(label.Text,label.Font,new Size(textWidth,int.MaxValue),TextFormatFlags.WordBreak|TextFormatFlags.NoPrefix).Height;
                    label.SetBounds(inset,y,textWidth,height);
                    y += height+gap;
                }
                int buttonHeight = (int)Math.Ceiling(32*scale), buttonGap = (int)Math.Ceiling(8*scale);
                int nextWidth = (int)Math.Ceiling(92*scale), backWidth = (int)Math.Ceiling(76*scale);
                int skipWidth = Math.Max((int)Math.Ceiling(86*scale), TextRenderer.MeasureText(tutorialSkip.Text, tutorialSkip.Font).Width + inset);
                tutorialSkip.SetBounds(inset,y,skipWidth,buttonHeight);
                tutorialNext.SetBounds(width-inset-nextWidth,y,nextWidth,buttonHeight);
                tutorialBack.SetBounds(tutorialNext.Left-buttonGap-backWidth,y,backWidth,buttonHeight);
                tutorialBack.Enabled = tutorialIndex > 0;
                tutorialNext.Text = tutorialIndex == tutorialSteps.Count-1 ? Loc.T("Finish") : Loc.T("Next");
                tutorialNext.AccessibleName = tutorialNext.Text;
                int heightCard = y+buttonHeight+inset;
                Rectangle target = TutorialBounds(step.Target);
                int padding = (int)Math.Ceiling(3*scale);
                int room = heightCard + 2*gap + padding;
                if (dashboardScroll.Contains(step.Target) &&
                    (target.Top < dashboardScroll.Top || target.Bottom > dashboardScroll.Bottom ||
                     (target.Top < room && target.Bottom + room > ClientSize.Height))) {
                    int position = -dashboardScroll.AutoScrollPosition.Y;
                    int offset = position + target.Top - dashboardScroll.Top - gap;
                    dashboardScroll.AutoScrollPosition = new Point(0, Math.Max(0, offset));
                    target = TutorialBounds(step.Target);
                    // A target near the end may not scroll high enough. Make room above it instead.
                    if (target.Top < room && target.Bottom + room > ClientSize.Height) {
                        position = -dashboardScroll.AutoScrollPosition.Y;
                        dashboardScroll.AutoScrollPosition = new Point(0, Math.Max(0, position + target.Bottom - dashboardScroll.Bottom + gap));
                        target = TutorialBounds(step.Target);
                    }
                }
                // Keep the highlight border outside label text and native control edges.
                if (!target.IsEmpty) target.Inflate(padding, padding);
                target.Intersect(dashboardScroll.Bounds);
                overlay.UiScale = scale;
                overlay.Highlight = target;
                var image = new Bitmap(ClientSize.Width,ClientSize.Height);
                try {
                    using (var graphics = Graphics.FromImage(image)) graphics.Clear(BackColor);
                    dashboardScroll.DrawToBitmap(image,dashboardScroll.Bounds);
                    dashboardFooter.DrawToBitmap(image,dashboardFooter.Bounds);
                }
                catch { image.Dispose(); throw; }
                if (overlay.Snapshot != null) overlay.Snapshot.Dispose();
                overlay.Snapshot = image;
                dashboardScroll.Enabled = dashboardFooter.Enabled = false;
                if (trayIcon != null && trayIcon.ContextMenuStrip != null) trayIcon.ContextMenuStrip.Enabled = false;
                overlay.Bounds = ClientRectangle;
                int left = Math.Max(gap,Math.Min(ClientSize.Width-width-gap,target.Left+(target.Width-width)/2));
                int top = target.Bottom+gap;
                if (top+heightCard > ClientSize.Height-gap) top = target.Top-gap-heightCard;
                top = Math.Max(gap,Math.Min(top,ClientSize.Height-gap-heightCard));
                tutorialCard.SetBounds(left,top,width,heightCard);
                overlay.AccessibleDescription = tutorialProgress.Text + ". " + step.Title + ". " + step.Body;
                Controls.Add(overlay);
                overlay.BringToFront();
                overlay.Invalidate();
                tutorialNext.Focus();
            }
            catch (Exception ex) {
                EndDashboardTutorial(false);
                AddLog(Loc.T("The Companion tutorial could not be displayed. Open Help to try again. ") + ex.Message);
            }
            finally { tutorialRendering = false; }
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
        {
            if (tutorialOverlay != null && keyData == Keys.Escape) { EndDashboardTutorial(true); return true; }
            return base.ProcessCmdKey(ref msg,keyData);
        }

        protected override void OnResize(EventArgs e)
        {
            base.OnResize(e);
            if (updateAvailable) RefreshUpdatePulse();
            if (tutorialOverlay != null) RenderDashboardTutorial();
        }

        private TableLayoutPanel DashboardButtonRow(Control[] buttons, int height)
        {
            var row = new TableLayoutPanel { Height = height, ColumnCount = buttons.Length, RowCount = 1,
                Dock = DockStyle.Top, Margin = Padding.Empty, Padding = Padding.Empty, BackColor = cBg };
            row.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
            for (int i = 0; i < buttons.Length; i++)
            {
                row.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100f / buttons.Length));
                buttons[i].Dock = DockStyle.Fill;
                buttons[i].Margin = new Padding(0, 0, i + 1 == buttons.Length ? 0 : 10, 0);
                row.Controls.Add(buttons[i], i, 0);
            }
            return row;
        }

        private TableLayoutPanel CreateClientPicker()
        {
            var row = new TableLayoutPanel { ColumnCount = 2, RowCount = 1, AutoSize = true,
                AutoSizeMode = AutoSizeMode.GrowAndShrink, Margin = Padding.Empty, Padding = Padding.Empty, BackColor = cBg };
            row.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
            row.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            var label = new Label { Text = Loc.T("WoW client"), ForeColor = cText, AutoSize = true,
                Anchor = AnchorStyles.Left, Margin = new Padding(0, 0, 10, 0) };
            cmbWowClient = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill,
                AccessibleName = Loc.T("WoW client"), Margin = Padding.Empty, MaxDropDownItems = 12 };
            CompanionUi.StyleCombo(cmbWowClient);
            // The native dropdown can be taller than the row's preferred height.
            row.MinimumSize = new Size(0, cmbWowClient.Height);
            cmbWowClient.SizeChanged += (s, e) => row.MinimumSize = new Size(0, cmbWowClient.Height);
            cmbWowClient.Items.Add(Loc.T("Looking for WoW windows…"));
            cmbWowClient.SelectedIndex = 0;
            cmbWowClient.SelectionChangeCommitted += (s, e) =>
            {
                var choice = cmbWowClient.SelectedItem as WoWClientWindow;
                cmbWowClient.DroppedDown = false;
                if (choice == null) lastShownClient = null;
                SelectClient(choice);
            };
            uiToolTips.SetToolTip(cmbWowClient, Loc.T("Select the running WoW window for Span and Restore. The PID identifies its process in Task Manager."));
            row.Controls.Add(label, 0, 0);
            row.Controls.Add(cmbWowClient, 1, 0);
            return row;
        }

        private void RefreshClientPicker(List<WoWClientWindow> choices, WoWClientWindow selected, bool anyRecognizedProcess)
        {
            if (numDelaySpan != null && !appSettings.ContainsKey("DelaySpan"))
            {
                decimal initial = CompanionTiming.AutoSpanDelay(selected == null ? null : selected.ProcessName, null);
                if (displayedDefaultSpanDelay != initial)
                {
                    refreshingSpanDelay = true;
                    try
                    {
                        numDelaySpan.Value = initial;
                        displayedDefaultSpanDelay = initial;
                    }
                    finally { refreshingSpanDelay = false; }
                }
            }
            lastShownClient = WoWClientSelection.NextShownClient(lastShownClient, selected, anyRecognizedProcess);
            // Keep rows stable under the pointer. SelectClient validates the committed window against a new scan.
            if (cmbWowClient == null || cmbWowClient.DroppedDown) return;
            string prompt = WoWClientSelection.PickerPrompt(choices, selected, lastShownClient);
            int selectedIndex = selected == null ? 0 : choices.FindIndex(w => w.SameWindow(selected)) + 1;
            bool changed = cmbWowClient.Items.Count != choices.Count + 1 || !prompt.Equals(cmbWowClient.Items[0]);
            for (int i = 0; !changed && i < choices.Count; ++i)
            {
                var displayed = cmbWowClient.Items[i + 1] as WoWClientWindow;
                changed = displayed == null || !choices[i].SameWindow(displayed) || choices[i].ToString() != displayed.ToString();
            }
            if (changed)
            {
                cmbWowClient.BeginUpdate();
                try
                {
                    cmbWowClient.Items.Clear();
                    cmbWowClient.Items.Add(prompt);
                    foreach (var choice in choices) cmbWowClient.Items.Add(choice);
                    cmbWowClient.SelectedIndex = selectedIndex;
                }
                finally { cmbWowClient.EndUpdate(); }
            }
            else if (cmbWowClient.SelectedIndex != selectedIndex)
                cmbWowClient.SelectedIndex = selectedIndex;
        }

        private void ArrangeDashboard(Panel header, Panel status, Panel config, Panel advanced, Panel diagnostics, Panel log,
            Control[] actions, Control[] footer)
        {
            SuspendLayout();
            dashboardHeader = header;
            configurationPanel = config;
            diagnosticsPanel = diagnostics;
            activityPanel = log;
            dashboardNavigation = new TableLayoutPanel { Height = 32, ColumnCount = 2, RowCount = 1,
                Margin = Padding.Empty, Padding = Padding.Empty, BackColor = cBg, AccessibleName = Loc.T("Companion navigation"),
                AccessibleRole = AccessibleRole.PageTabList };
            dashboardNavigation.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
            dashboardNavigation.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
            dashboardNavigation.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
            setupTab = CreateButton(Loc.T("Setup"), 0, 0, 220, 32, cBtnBg, cText, cBorder);
            advancedTab = CreateButton(Loc.T("Advanced"), 0, 0, 220, 32, cBtnBg, cText, cBorder);
            setupTab.Dock = advancedTab.Dock = DockStyle.Fill;
            setupTab.Margin = new Padding(0, 0, 6, 0);
            advancedTab.Margin = new Padding(6, 0, 0, 0);
            setupTab.AccessibleRole = advancedTab.AccessibleRole = AccessibleRole.PageTab;
            setupTab.Click += (sender, args) => SelectDashboardPage(false);
            advancedTab.Click += (sender, args) => SelectDashboardPage(true);
            foreach (Button tab in new[] { setupTab, advancedTab }) {
                tab.FlatAppearance.BorderSize = 1;
                tab.FlatAppearance.BorderColor = Color.FromArgb(43, 43, 49);
                tab.FlatAppearance.MouseOverBackColor = Color.FromArgb(24, 24, 28);
                tab.FlatAppearance.MouseDownBackColor = Color.FromArgb(29, 29, 33);
                tab.Paint += (sender, args) => {
                    if ((tab == advancedTab) != advancedPage) return;
                    float scale = btnSpanNow.Height / (float)DashboardActionHeight;
                    using (var pen = new Pen(cGold, Math.Max(2, 2 * scale)))
                        args.Graphics.DrawLine(pen, 0, tab.Height - pen.Width / 2, tab.Width, tab.Height - pen.Width / 2);
                };
                tab.PreviewKeyDown += (sender, args) => {
                    if (args.KeyCode == Keys.Left || args.KeyCode == Keys.Right || args.KeyCode == Keys.Home || args.KeyCode == Keys.End)
                        args.IsInputKey = true;
                };
                tab.KeyDown += (sender, args) => {
                    if (args.KeyCode != Keys.Left && args.KeyCode != Keys.Right && args.KeyCode != Keys.Home && args.KeyCode != Keys.End) return;
                    bool selectAdvanced = args.KeyCode == Keys.Right || args.KeyCode == Keys.End;
                    SelectDashboardPage(selectAdvanced);
                    (selectAdvanced ? advancedTab : setupTab).Focus();
                    args.Handled = args.SuppressKeyPress = true;
                };
            }
            dashboardNavigation.Controls.Add(setupTab, 0, 0);
            dashboardNavigation.Controls.Add(advancedTab, 1, 0);
            dashboardScroll = new DashboardViewport { Dock = DockStyle.Fill, AutoScroll = true, Padding = new Padding(16, 10, 16, 6), BackColor = cBg };
            dashboardStack = new DashboardStack { Location = new Point(16, 10), AutoSize = true,
                AutoSizeMode = AutoSizeMode.GrowAndShrink, ColumnCount = 1, RowCount = 0,
                Margin = Padding.Empty, Padding = Padding.Empty, BackColor = cBg };
            dashboardStack.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            var actionRow = DashboardButtonRow(actions, DashboardActionHeight);
            actionRow.ColumnStyles[0].Width = 50;
            actionRow.ColumnStyles[1].Width = 50;
            actions[0].Margin = new Padding(0,0,6,0);
            actions[1].Margin = new Padding(6,0,0,0);
            spanGuidance = CreateCardPanel(0, 0, 490, 108, "Span guidance");
            spanExpectation = new Label {
                ForeColor = cText, UseMnemonic = false, AccessibleName = Loc.T("Span guidance instructions"),
                Text = Loc.T("Login, character selection and loading screens fill the WoW window. In game, your character is centered on Mainhand.\r\n") +
                    Loc.T("Blurry image? Restore Window, set WoW graphics to Windowed, then click Span WoW Now.")
            };
            layoutNotice = new Panel { BackColor = cCard, Visible = false, AccessibleName = Loc.T("Layout reminder") };
            lblLayoutNoticeHeading = new Label { Text = Loc.T("⚠  Span failed"), AccessibleName = Loc.T("Span failed"),
                ForeColor = cYellow, Font = new Font("Segoe UI", 9, FontStyle.Bold), Visible = false };
            lblLayoutNotice = new Label { AccessibleName = Loc.T("Layout notice instructions"),
                ForeColor = cGold, Font = new Font("Segoe UI", 9), UseMnemonic = false };
            btnDismissLayoutNotice = CreateButton(Loc.T("Dismiss"), 0, 0, 72, 26, cBtnBg, cText, cBorderDim);
            btnDismissLayoutNotice.AccessibleName = Loc.T("Dismiss layout reminder");
            btnDismissLayoutNotice.Click += (sender, args) => {
                SetLayoutNotice(0, "");
                btnSpanNow.Select();
            };
            layoutNotice.Controls.AddRange(new Control[] { lblLayoutNoticeHeading, lblLayoutNotice, btnDismissLayoutNotice });
            spanGuidance.Controls.AddRange(new Control[] { layoutNotice, spanExpectation });
            foreach (Control item in new Control[] { header, dashboardNavigation, CreateClientPicker(), actionRow, spanGuidance, status, config, advanced, diagnostics, log })
            {
                item.Dock = DockStyle.Top;
                item.Margin = new Padding(0, 0, 0, 10);
                dashboardStack.RowCount++;
                dashboardStack.RowStyles.Add(new RowStyle(SizeType.AutoSize));
                dashboardStack.Controls.Add(item, 0, dashboardStack.RowCount - 1);
            }
            dashboardNavigation.Margin = new Padding(0, 0, 0, 18);
            foreach (Control child in header.Controls)
            {
                if (child is Label) child.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
            }
            dashboardFooter = DashboardButtonRow(footer, 56);
            dashboardFooter.Dock = DockStyle.Bottom;
            dashboardFooter.Padding = new Padding(16, 8, 16, 12);
            dashboardScroll.Controls.Add(dashboardStack);
            Controls.Add(dashboardScroll);
            Controls.Add(dashboardFooter);
            dashboardFooter.BringToFront();
            dashboardScroll.BringToFront();
            foreach (var section in dashboardSections.Values)
            {
                if (section.Panel == config || section.Panel == advanced) {
                    section.CanCollapse = false;
                    section.Expanded = true;
                    section.Toggle.Visible = false;
                }
                bool collapsed = section.Panel != config && section.Panel != spanGuidance;
                string saved;
                bool parsed;
                if (appSettings.TryGetValue(section.Key, out saved) && bool.TryParse(saved, out parsed)) collapsed = parsed;
                SetDashboardSectionExpanded(section.Panel, !collapsed, false);
                section.Panel.SizeChanged += (s, e) => { LayoutDashboardCards(); };
            }
            foreach (Label label in new[] { lblWowStatus, lblAddonStatus, lblDisplayInfo, lblAddonReason,
                lblColorModes, lblColorWarning, lblScaleInfo, lblDisplayAlignment, lblStoreUpdateInfo })
                label.TextChanged += (s, e) =>
                {
                    UpdateDashboardStatusSummary();
                    LayoutDashboardCards();
                    QueueDashboardFit();
                };
            lblDisplayInfo.ForeColorChanged += (s, e) => { UpdateDashboardStatusSummary(); };
            dashboardStack.Layout += (s, e) => { LayoutDashboardCards(); };
            dashboardScroll.SizeChanged += (s, e) => { LayoutDashboardCards(); };
            SelectDashboardPage(false);
            ResumeLayout(true);
            LayoutDashboardCards();
        }

        internal void SelectDashboardPage(bool showAdvanced)
        {
            if (dashboardScroll == null) return;
            dashboardScroll.SuspendLayout();
            dashboardStack.SuspendLayout();
            try {
                advancedPage = showAdvanced;
                configurationPanel.Visible = !showAdvanced;
                advancedPanel.Visible = diagnosticsPanel.Visible = activityPanel.Visible = showAdvanced;
                UpdateDashboardNavigation();
                dashboardScroll.AutoScrollPosition = Point.Empty;
            }
            finally {
                dashboardStack.ResumeLayout(true);
                dashboardScroll.ResumeLayout(true);
            }
            LayoutDashboardCards();
            QueueDashboardFit();
        }

        private void UpdateDashboardNavigation()
        {
            if (setupTab == null) return;
            bool custom = IsCustomSelection();
            advancedTab.Text = custom ? Loc.T("Advanced · Custom layout saved") : Loc.T("Advanced");
            foreach (Button tab in new[] { setupTab, advancedTab }) {
                bool selected = (tab == advancedTab) == advancedPage;
                tab.BackColor = cBg;
                tab.ForeColor = selected ? cText : cMuted;
                tab.Invalidate();
                tab.AccessibleName = tab == setupTab ? Loc.T("Setup tab") : Loc.T("Advanced tab");
                tab.AccessibleDescription = (selected ? Loc.T("Selected. ") : "") + (tab == advancedTab
                    ? Loc.T("Workspace layouts, profiles, automatic spanning, diagnostics and activity log. ") + (custom ? Loc.T("Custom layout saved.") : "")
                    : Loc.T("Display selection and setup guidance. Switching tabs does not change your saved layout."));
            }
        }

        private static string SetupInstruction(bool placed)
        {
            return placed ? Loc.T("Mainhand (game)") + " · " + Loc.T("Offhand workspace")
                : Loc.T("Where do you want to play? Start /offhand guide in WoW before spanning.");
        }

        private void RefreshSetupInstruction()
        {
            var selected = clientSelection.Current;
            bool placed = selected != null && spannedPids.Contains(selected.Pid) && !restoredPids.Contains(selected.Pid);
            // Keep placement, retry and return instructions in one place.
            string instruction = SetupInstruction(placed || layoutNoticeProcessId != 0);
            if (setupPrompt.Text == instruction) return;
            setupPrompt.Text = instruction;
            LayoutDashboardCards();
            QueueDashboardFit();
        }

        internal void SetLayoutNotice(int processId, string message, bool spanFailed = false)
        {
            layoutNoticeProcessId = processId;
            layoutNoticeIsFailure = processId != 0 && spanFailed;
            layoutNotice.AccessibleName = layoutNoticeIsFailure ? Loc.T("Span failure warning") : Loc.T("Layout reminder");
            lblLayoutNoticeHeading.Visible = layoutNoticeIsFailure;
            lblLayoutNotice.ForeColor = layoutNoticeIsFailure ? cText : cGold;
            btnDismissLayoutNotice.AccessibleName = layoutNoticeIsFailure ? Loc.T("Dismiss span failure warning") : Loc.T("Dismiss layout reminder");
            lblLayoutNotice.Text = message;
            layoutNotice.Visible = processId != 0 && dashboardSections[spanGuidance].Expanded;
            RefreshSetupInstruction();
            LayoutDashboardCards();
            QueueDashboardFit();
        }

        internal void SetDashboardSectionExpanded(Panel panel, bool expanded, bool persist)
        {
            DashboardSection section;
            if (!dashboardSections.TryGetValue(panel, out section)) return;
            if (!section.CanCollapse) expanded = true;
            dashboardScroll.SuspendLayout();
            panel.SuspendLayout();
            try
            {
                section.Expanded = expanded;
                section.Toggle.Text = expanded ? Loc.T("Hide") : Loc.T("Show");
                section.Toggle.AccessibleName = (expanded ? Loc.T("Collapse ") : Loc.T("Expand ")) + section.Heading.Text.Trim();
                foreach (Control child in panel.Controls)
                    if (child == lblStatusSummary) child.Visible = !expanded;
                    else if (child == layoutNotice) child.Visible = expanded && layoutNoticeProcessId != 0;
                    else if (child == lblStoreUpdateInfo) child.Visible = expanded && isStorePackage;
                    else if (child != section.Heading && child != section.Toggle) child.Visible = expanded;
                LayoutDashboardCards();
            }
            finally
            {
                panel.ResumeLayout(false);
                dashboardScroll.ResumeLayout(true);
            }
            if (persist && section.CanCollapse)
            {
                appSettings[section.Key] = (!expanded).ToString();
                SaveConfig();
                QueueDashboardFit();
            }
        }

        private int LayoutDashboardLabels(Panel panel, Label[] labels, float scale, int below = 0)
        {
            int y = (int)Math.Ceiling(40 * scale) + below;
            int inset = (int)Math.Ceiling(14 * scale);
            int gap = (int)Math.Ceiling(5 * scale);
            foreach (var label in labels)
            {
                label.Visible = !string.IsNullOrEmpty(label.Text);
                int height = string.IsNullOrEmpty(label.Text) ? 0 : TextRenderer.MeasureText(label.Text, label.Font,
                    new Size(Math.Max(1, panel.Width - 2 * inset), int.MaxValue), TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix).Height;
                label.SetBounds(inset, y, Math.Max(1, panel.Width - 2 * inset), height);
                if (height > 0) y += height + gap;
            }
            return Math.Max((int)Math.Ceiling(40 * scale) + below, y - gap);
        }

        private static FlowLayoutPanel CreateDashboardColumn(Padding margin)
        {
            return new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown,
                WrapContents = false, Margin = margin, Padding = Padding.Empty, BackColor = Color.Transparent };
        }

        private static int MeasureDashboardColumn(FlowLayoutPanel column, float scale)
        {
            int contentHeight = 0;
            column.SuspendLayout();
            int width = Math.Max(1, column.ClientSize.Width);
            foreach (Control item in column.Controls)
            {
                if (!item.AutoSize) item.Width = width;
                var fieldRow = item as FlowLayoutPanel;
                if (fieldRow == null) continue;
                var caption = (Label)fieldRow.Controls[0];
                var field = fieldRow.Controls[1];
                int gap = (int)Math.Ceiling(8 * scale);
                fieldRow.SuspendLayout();
                field.Width = (int)Math.Ceiling((field is NumericUpDown ? 64 : 104) * scale);
                field.Margin = new Padding(gap, 0, 0, 0);
                caption.Width = Math.Max(1, width - field.Width - gap);
                caption.Height = Math.Max(caption.PreferredHeight, field.Height);
                fieldRow.Height = caption.Height;
                fieldRow.ResumeLayout(true);
            }
            column.ResumeLayout(true);
            foreach (Control item in column.Controls)
                contentHeight = Math.Max(contentHeight, item.Bottom + item.Margin.Bottom);
            return contentHeight + column.Margin.Vertical;
        }

        private TableLayoutPanel CreateDashboardGrid(Panel panel, int rows)
        {
            var table = new TableLayoutPanel { Location = new Point(14, 40), Size = new Size(462, 150),
                ColumnCount = 2, RowCount = rows, Margin = Padding.Empty, Padding = Padding.Empty, BackColor = Color.Transparent };
            table.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
            table.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
            for (int row=0; row<rows; row++) table.RowStyles.Add(new RowStyle(SizeType.Absolute, 50));
            panel.Controls.Add(table);
            return table;
        }

        private void LayoutDashboardConfiguration(Panel panel, TableLayoutPanel table, int inset, float scale)
        {
            int top = (int)Math.Ceiling(40 * scale);
            int width = Math.Max(1, panel.Width - 2 * inset);
            if (panel == configurationPanel && setupPreview != null) {
                int textHeight = TextRenderer.MeasureText(setupPrompt.Text, setupPrompt.Font,
                    new Size(width, int.MaxValue), TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix).Height;
                setupPrompt.SetBounds(inset, top, width, textHeight);
                int swapWidth = (int)Math.Ceiling(width * .36);
                int swapHeight = Math.Max((int)Math.Ceiling(36 * scale), TextRenderer.MeasureText(
                    swapDisplays.Text, swapDisplays.Font, new Size(Math.Max(1, swapWidth - 18), int.MaxValue),
                    TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix).Height + 12);
                setupPreview.SetBounds(inset, setupPrompt.Bottom + 2, Math.Max(1, width - swapWidth - inset),
                    Math.Max(swapHeight, (int)Math.Ceiling(90 * scale)));
                swapDisplays.SetBounds(setupPreview.Right + inset, setupPreview.Top + (setupPreview.Height - swapHeight)/2, swapWidth, swapHeight);
                top = setupPreview.Bottom + (int)Math.Ceiling(4 * scale);
            }
            table.SetBounds(inset, top, width, table.Height);
            table.PerformLayout();
            if (table.Contains(clbMonitors)) {
                var displayCaption=(Label)clbMonitors.Parent.Controls[0];
                var gameCaption=(Label)cmbMainhand.Parent.Controls[0];
                displayCaption.AutoSize=false;
                displayCaption.Height=gameCaption.Height=(int)Math.Ceiling(22*scale);
                gameCaption.Margin=new Padding(0,0,0,(int)Math.Ceiling(6*scale));
                displayCaption.Margin = gameCaption.Margin;
                // Measure native rows after font/DPI scaling. Additional displays scroll.
                int rows = Math.Max(1, Math.Min(4, clbMonitors.Items.Count));
                int border = clbMonitors.Height - clbMonitors.ClientSize.Height;
                clbMonitors.Height = rows * clbMonitors.ItemHeight + border;
                clbMonitors.Margin = new Padding(0, 0, 0, (int)Math.Ceiling(10 * scale));
            }
            int height=0;
            for (int row=0; row<table.RowCount; row++)
            {
                int rowHeight = Math.Max(
                    MeasureDashboardColumn((FlowLayoutPanel)table.GetControlFromPosition(0, row), scale),
                    MeasureDashboardColumn((FlowLayoutPanel)table.GetControlFromPosition(1, row), scale));
                table.RowStyles[row].Height=rowHeight;
                height+=rowHeight;
            }
            table.Height=height;
            panel.Height=table.Bottom+inset;
            Label note = panel == configurationPanel ? lblDisplayAlignment : isStorePackage ? lblStoreUpdateInfo : null;
            if (note != null) note.Visible = !string.IsNullOrEmpty(note.Text);
            if (note != null && !string.IsNullOrEmpty(note.Text)) {
                int available = Math.Max(1, panel.Width - 2 * inset);
                int textHeight = TextRenderer.MeasureText(note.Text, note.Font,
                    new Size(available, int.MaxValue), TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix).Height;
                note.SetBounds(inset, table.Bottom + (int)Math.Ceiling(10 * scale), available, textHeight);
                panel.Height = note.Bottom + inset;
            }
        }

        private void LayoutDashboardCards()
        {
            if (dashboardStack == null || layingOutDashboard) return;
            layingOutDashboard = true;
            try
            {
                float scale = btnSpanNow.Height / (float)DashboardActionHeight;
                // Reserve the native scrollbar gutter even while it is hidden.
                // Dock=Top would otherwise resize every card when WS_VSCROLL
                // changes the viewport's client width during Show/Hide.
                int width = Math.Max(1, dashboardScroll.Width - dashboardScroll.Padding.Horizontal
                    - CompanionUi.ScrollbarGutter(scale));
                dashboardStack.MinimumSize = new Size(width, 0);
                dashboardStack.MaximumSize = new Size(width, 0);
                dashboardStack.Width = width;
                dashboardStack.PerformLayout();
                dashboardStack.SuspendLayout();
                int inset = (int)Math.Ceiling(14 * scale);
                if (layoutNoticeProcessId != 0 && dashboardSections[spanGuidance].Expanded)
                {
                    layoutNotice.SetBounds(1, (int)Math.Ceiling(34 * scale), Math.Max(1, spanGuidance.Width - 2), layoutNotice.Height);
                    int padding = (int)Math.Ceiling(8 * scale);
                    int textWidth = Math.Max(1, layoutNotice.Width - 2 * inset - padding - btnDismissLayoutNotice.Width);
                    int textHeight = TextRenderer.MeasureText(lblLayoutNotice.Text, lblLayoutNotice.Font,
                        new Size(textWidth, int.MaxValue), TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix).Height;
                    int headingSpace = 0;
                    if (layoutNoticeIsFailure)
                    {
                        int headingHeight = TextRenderer.MeasureText(lblLayoutNoticeHeading.Text, lblLayoutNoticeHeading.Font).Height;
                        lblLayoutNoticeHeading.SetBounds(inset, padding, textWidth, headingHeight);
                        headingSpace = headingHeight + (int)Math.Ceiling(3 * scale);
                    }
                    int labelHeight = headingSpace + textHeight;
                    int contentHeight = Math.Max(labelHeight, btnDismissLayoutNotice.Height);
                    lblLayoutNotice.SetBounds(inset, padding + headingSpace + (contentHeight - labelHeight) / 2, textWidth, textHeight);
                    btnDismissLayoutNotice.Location = new Point(layoutNotice.Width - inset - btnDismissLayoutNotice.Width,
                        padding + (contentHeight - btnDismissLayoutNotice.Height) / 2);
                    layoutNotice.Height = contentHeight + 2 * padding;
                }
                foreach (Control child in dashboardHeader.Controls)
                {
                    if (child is Button && (child.Anchor & AnchorStyles.Right) != 0)
                        child.Left = dashboardHeader.Width - child.Width - inset;
                    else if (child is Label) child.Width = Math.Max(1, dashboardHeader.Width - child.Left - inset
                        - (child.Top < (int)Math.Ceiling(40 * scale) ? (int)Math.Ceiling(44 * scale) : 0));
                }
                if (lblHeaderVersion != null) {
                    int headerGap = (int)Math.Ceiling(2 * scale);
                    lblHeaderTagline.Top = lblHeaderTitle.Bottom + headerGap;
                    lblHeaderSubtitle.Top = lblHeaderTagline.Bottom + headerGap;
                    lblHeaderVersion.Top = lblHeaderSubtitle.Bottom + headerGap;
                    lblHeaderVersion.Height = TextRenderer.MeasureText(lblHeaderVersion.Text, lblHeaderVersion.Font,
                        new Size(lblHeaderVersion.Width, int.MaxValue), TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix).Height;
                    int bottom = lblHeaderVersion.Bottom;
                    foreach (Control link in dashboardHeader.Controls) {
                        if (!(link is Button)) continue;
                        if (link.Name != "Language" && link.Text != Loc.T("Website") && link.Text != "Discord" && link.Text != "CurseForge") continue;
                        link.Top = lblHeaderVersion.Bottom + (int)Math.Ceiling(6 * scale);
                        bottom = Math.Max(bottom, link.Bottom);
                    }
                    dashboardHeader.Height = bottom + inset;
                }
                foreach (var section in dashboardSections.Values)
                {
                    Panel panel = section.Panel;
                    section.Toggle.Left = panel.Width - section.Toggle.Width - inset;
                    section.Heading.SetBounds(inset, (int)Math.Ceiling(6 * scale),
                        Math.Max(1, (section.CanCollapse ? section.Toggle.Left : panel.Width) - 2 * inset), (int)Math.Ceiling(22 * scale));
                    if (panel.Controls.Contains(lblStatusSummary) && !section.Expanded)
                    {
                        section.Heading.Width = (int)Math.Ceiling(128 * scale);
                        int left = section.Heading.Right + (int)Math.Ceiling(8 * scale);
                        lblStatusSummary.SetBounds(left, section.Heading.Top,
                            Math.Max(1, section.Toggle.Left - inset - left), section.Heading.Height);
                    }
                    if (!section.Expanded) { panel.Height = (int)Math.Ceiling(34 * scale); continue; }
                    if (panel == spanGuidance)
                    {
                        int below = layoutNoticeProcessId != 0 ? layoutNotice.Height : 0;
                        panel.Height = LayoutDashboardLabels(panel, new[] { spanExpectation }, scale, below) + inset;
                    }
                    else if (panel.Controls.Contains(lblWowStatus))
                    {
                        int bottom = LayoutDashboardLabels(panel, new[] { lblWowStatus, lblAddonStatus, lblDisplayInfo, lblAddonReason }, scale);
                        int checkWidth = Math.Max(1, panel.Width - inset * 2);
                        int height = TextRenderer.MeasureText(checkAddon.Text, checkAddon.Font,
                            new Size(Math.Max(1, checkWidth - 18), int.MaxValue), TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix).Height;
                        checkAddon.SetBounds(inset, bottom + inset / 2, checkWidth, Math.Max(height + 10, (int)Math.Ceiling(30 * scale)));
                        panel.Height = checkAddon.Bottom + inset;
                    }
                    else if (panel.Controls.Contains(lblColorModes))
                    {
                        int previewTop = (int)Math.Ceiling(40 * scale);
                        int previewHeight = (int)Math.Ceiling(130 * scale);
                        if (displayPreview != null)
                            displayPreview.SetBounds(inset, previewTop, Math.Max(1, panel.Width - 2 * inset), previewHeight);
                        int bottom = LayoutDashboardLabels(panel, new[] { lblColorModes, lblColorWarning, lblScaleInfo }, scale,
                            displayPreview == null ? 0 : previewHeight + (int)Math.Ceiling(10 * scale));
                        var buttons = new List<Button>();
                        foreach (Control child in panel.Controls) if (child is Button && child != section.Toggle) buttons.Add((Button)child);
                        buttons.Sort((a, b) => a.Left.CompareTo(b.Left));
                        int gap = (int)Math.Ceiling(12 * scale);
                        int available = Math.Max(2, panel.Width - 2 * inset - gap);
                        int y = bottom + gap;
                        int height = (int)Math.Ceiling(32 * scale);
                        buttons[0].SetBounds(inset, y, available / 2, height);
                        buttons[1].SetBounds(inset + available / 2 + gap, y, available - available / 2, height);
                        panel.Height = y + height + inset;
                    }
                    else if (panel.Controls.Contains(logBox))
                    {
                        panel.Height = (int)Math.Ceiling(168 * scale);
                        int top = (int)Math.Ceiling(40 * scale);
                        logBox.SetBounds(inset, top, Math.Max(1, panel.Width - 2 * inset),
                            panel.Height - top - inset);
                    }
                    else
                    {
                        foreach (Control child in panel.Controls)
                            if (child is TableLayoutPanel)
                                LayoutDashboardConfiguration(panel, (TableLayoutPanel)child, inset, scale);
                    }
                }

            }
            finally
            {
                dashboardStack.ResumeLayout(true);
                dashboardScroll.AutoScrollMinSize = new Size(0, dashboardStack.Height + dashboardScroll.Padding.Vertical);
                layingOutDashboard = false;
            }
        }

        private Panel CreateCardPanel(int x, int y, int w, int h, string englishTitle)
        {
            string title = Loc.T(englishTitle);
            Panel panel = new Panel
            {
                Location = new Point(x, y),
                Size = new Size(w, h),
                BackColor = cCard
            };

            Label lblTitle = new Label
            {
                Text = title.ToUpperInvariant(),
                Location = new Point(14, 6),
                Size = new Size(w, 20),
                Font = new Font("Segoe UI", 8.5f, FontStyle.Bold),
                TextAlign = ContentAlignment.MiddleLeft,
                ForeColor = cGold
            };
            panel.Controls.Add(lblTitle);
            var toggle = CreateButton(Loc.T("Hide"), w - 78, 6, 64, 22, cCard, cGold, cBorderDim);
            toggle.Font = new Font("Segoe UI", 8, FontStyle.Bold);
            toggle.AccessibleName = Loc.T("Collapse ") + title;
            toggle.Anchor = AnchorStyles.Top | AnchorStyles.Right;
            panel.Controls.Add(toggle);
            var section = new DashboardSection { Panel = panel, Heading = lblTitle, Toggle = toggle,
                Key = "DashboardCollapsed." + englishTitle.Replace(" ", "") };
            dashboardSections.Add(panel, section);
            toggle.Click += (s, e) => { SetDashboardSectionExpanded(panel, !section.Expanded, true); };
            lblTitle.Click += (s, e) => { if (section.CanCollapse) SetDashboardSectionExpanded(panel, !section.Expanded, true); };

            panel.Paint += (s, e) =>
            {
                using (Pen pen = new Pen(cBorderDim, 1))
                {
                    e.Graphics.DrawRectangle(pen, 0, 0, panel.ClientSize.Width - 1, panel.ClientSize.Height - 1);
                }
                if (section.Expanded)
                {
                    int divider = Math.Max(lblTitle.Bottom, toggle.Bottom) + lblTitle.Top / 2;
                    using (Pen penDim = new Pen(cBorderDim, 1))
                        e.Graphics.DrawLine(penDim, lblTitle.Left, divider, toggle.Right, divider);
                }
            };

            return panel;
        }

        private Button CreateButton(string text, int x, int y, int w, int h, Color bg, Color fg, Color border)
        {
            Button btn = new Button
            {
                Text = text,
                Location = new Point(x, y),
                Size = new Size(w, h),
                FlatStyle = FlatStyle.Flat,
                BackColor = bg,
                ForeColor = fg,
                Font = new Font("Segoe UI", 9, FontStyle.Bold),
                Cursor = Cursors.Hand
            };
            btn.FlatAppearance.BorderSize = 1;
            btn.FlatAppearance.BorderColor = border;
            btn.UseVisualStyleBackColor=false;
            btn.FlatAppearance.MouseOverBackColor=Color.FromArgb(53,48,37);
            btn.FlatAppearance.MouseDownBackColor=Color.FromArgb(69,57,32);
            btn.AccessibleName=text.Replace("&","");
            CompanionUi.StyleDisabledButton(btn);
            return btn;
        }

        private void OpenCommunityLink(string url, string destination)
        {
            try { Process.Start(new ProcessStartInfo(url) { UseShellExecute = true }); }
            catch (System.ComponentModel.Win32Exception)
            {
                MessageBox.Show(this, Loc.T("Windows could not open ") + destination + Loc.T(". Open this address in your browser:\r\n\r\n") + url,
                    "Offhand Companion", MessageBoxButtons.OK, MessageBoxIcon.Information);
            }
        }

        private static void OpenWindowsDisplaySettings(IWin32Window owner)
        {
            try { Process.Start(new ProcessStartInfo("ms-settings:display") { UseShellExecute = true }); }
            catch (System.ComponentModel.Win32Exception)
            {
                MessageBox.Show(owner, Loc.T("Open Settings > System > Display to rearrange your monitors."),
                    Loc.T("Display Settings"), MessageBoxButtons.OK, MessageBoxIcon.Information);
            }
        }

        private void AppendHelpSection(RichTextBox guide, Font sectionFont, string title, params string[] paragraphs)
        {
            if (guide.TextLength > 0) guide.AppendText("\n");
            guide.SelectionFont = sectionFont;
            guide.SelectionColor = cGoldBright;
            guide.AppendText(title + "\n");
            guide.SelectionFont = guide.Font;
            guide.SelectionColor = cText;
            guide.AppendText(string.Join("\n\n", paragraphs) + "\n");
        }

        private void FillSetupHelp(RichTextBox guide, Font sectionFont)
        {
            AppendHelpSection(guide, sectionFont, Loc.T("First-time setup: use Companion only"),
                Loc.T("Companion, FancyZones and manual placement are alternatives. Follow only one method. These steps cover Companion, recommended on Windows."),
                Loc.T("1. Enter the world with Offhand enabled. Check your Edit Mode backup and save other UI profiles separately. Open /offhand guide and choose Use Companion. Select Already installed and Windowed if asked. Leave Auto-span WoW on launch off for this first test."),
                Loc.T("2. Identify your screens. On the Setup tab, click Identify Displays. Arrange the numbered displays in Windows Display settings to match your desk, then apply. System Status stays expanded until the addon is detected; click Show or Hide there anytime to check the detected client and installed addon files. Installed files do not confirm that the addon is enabled in WoW."),
                Loc.T("3. Select your displays. Standard layout is already selected for a new setup. For two full screens, check both under Span displays and select Mainhand (game). For an equal ultrawide split, select one 32:9 or 32:10 screen, enable Single-display 32:9 split and choose Game side. Keep Workspace layout (standard); custom editors are optional."),
                Loc.T("4. Apply the span. If several WoW clients are open, select the game window by title and PID. Click Span WoW Now at the top of the dashboard. If asked to confirm saved displays, check the game and workspace screens, then choose OK. If they are wrong, cancel and correct the selection before spanning."),
                Loc.T("5. Return to the open WoW guide and click Reload UI. Type /reload only if asked. Check Mainhand. Choose Confirm & open map or Confirm & set up HUD if offered. Otherwise, click Confirm and use this layout. To make changes, choose Adjust alignment and scale."));

            AppendHelpSection(guide, sectionFont, Loc.T("Calibration: finish in the same guide"),
                Loc.T("Review display detection, Mainhand orientation, the physical seam and UI size in that order. Companion supplies exact geometry, so locked orientation and seam-width controls are expected. Change screens or Mainhand in Companion only if the selected arrangement is wrong, then span again and reload."),
                Loc.T("Where offered, finish with Create Mainhand HUD Layout outside combat with Blizzard Edit Mode closed, then reload when prompted. Clients without that step use Finish Setup. Follow any additional HUD-addon step offered by your client. Wait for setup to succeed before arranging ordinary workspace panels."),
                Loc.T("If calibration and HUD setup are already complete, continue with the check below. Do not create the HUD layout again just to read this Help."));

            AppendHelpSection(guide, sectionFont, Loc.T("After calibration: check your next launch"),
                Loc.T("Arrange supported panels in WoW. Exit WoW normally, relaunch it, apply your chosen span and confirm that the game, workspace panels and Mainhand HUD return."),
                Loc.T("For unattended launches, select Don't ask again when confirming Span WoW Now, then enable Auto-span WoW on launch. The tray menu can restore the reminder. Confirm custom layouts again after changing the layout or a monitor. The title-bar X minimizes to the tray. Exit Companion leaves the current span in place."),
                Loc.T("Keep Companion running for automatic spanning, active display-disconnect recovery, the remembered Restore Window bounds or an indicated Forever recovery bridge. Restore Window at the top returns WoW to its pre-span window and suspends auto-span for that session. The tray menu provides Pause/Resume background monitoring; manual Span and Restore remain available."));

            AppendHelpSection(guide, sectionFont, Loc.T("Optional: custom workspaces and saved plans"),
                Loc.T("Use custom areas only for unequal widths, part of a second screen or extra workspace regions. Two full monitors need only standard layout. On the Advanced tab, open Workspace layout and enable I want custom workspace areas only when you need one of these changes."),
                Loc.T("Choose one editor: Custom split on one monitor, Custom area on a second monitor, Custom areas on separate monitors or Flexible custom layout (prototype). ") + WorkspaceEditorLayout.FlexibleAddon,
                Loc.T("Where available, Select area on monitor lets you drag the area or its edges. Arrow keys move it; Ctrl + arrow moves one pixel and Shift + arrow resizes. Enter accepts and Esc returns. Review the preview and Save plan. To apply changed settings, click Span WoW Now and reload in WoW."),
                Loc.T("Workspace profiles saves named display plans, including two full displays and Secondary Areas. Loading stages settings: Load selected, then Save changes. Apply them with the same Span and reload sequence, which activates the matching Panel layout in WoW. In-game Profiles controls addon settings, not physical display rectangles."));

            AppendHelpSection(guide, sectionFont, Loc.T("Recovery: choose the matching symptom"),
                DisplayScaling.BlurrySpanRecovery + " " + DisplayScaling.FullscreenExplanation,
                Loc.T("Wrong window or screens: use Restore Window, Identify Displays, then review Span displays and Mainhand before spanning again. If a saved display is missing, reconnect it or review the current layout before retrying. In Remote Desktop, confirm the game and workspace screens for that connection."),
                Loc.T("Correct window but wrong addon area: reload after the corrected span and check that Offhand is enabled for that WoW client. Open Activity Log with Show for installation paths and span or file errors. Include /offhand diag if the problem remains."),
                Loc.T("Expected full monitors but got a custom area: open Workspace layout (custom) and choose Use standard display layout. Review the displays, span again and reload. Named plans stay saved. A saved custom plan is restored on launch until you switch back; Restore Window alone does not change the saved mode."),
                Loc.T("Missing supported panel or HUD element: use Recover Missing UI under Help & recovery > Recovery & Preview first. It targets fully off-screen supported elements. Move All Panels to Mainhand is broader and can change visible panel positions. Use Blizzard Edit Mode for personal HUD adjustments; back up before rebuilding a layout."),
                Loc.T("Access denied or error 5: close WoW and Companion and restart them normally at the same privilege level. Do not run only one as administrator."),
                Loc.T("Color, sharpness or Windows scaling: expand Display Diagnostics with Show, open Display Troubleshooting and use Copy Display Diagnostics for your report. These controls report display information rather than changing HDR or Windows scale."),
                Loc.T("On Forever, follow any Use Modern / Restore Saved Layout recovery prompt after a disconnect. Keep Companion running through normal shutdown when that client needs its compatibility recovery bridge. Do not rebuild a working HUD merely because the window has not yet been placed."));

            AppendHelpSection(guide, sectionFont, Loc.T("Test WoW Span"),
                Loc.T("Try a display layout for 20 seconds. In Configuration, choose Test WoW Span. Review which display will hold the game and which will hold your panels. Choose Start test, then Keep span if the layout fits. Type /reload in WoW after keeping a new layout."),
                Loc.T("To undo the trial, select Undo, press Escape in the trial dialog or let the countdown finish. WoW returns to its previous window."));
            AppendHelpSection(guide, sectionFont, Loc.T("Measure a manually positioned window"),
                Loc.T("With addon Beta 45 or later, select your WoW client and keep background monitoring on. Auto-span can stay off. Move or resize WoW, wait a few seconds, then type /reload."),
                Loc.T("Open /offhand wizard or /offhand diag to see whether an edge of your manually positioned window clips Mainhand or a workspace, and by how many physical pixels."));
            AppendHelpSection(guide, sectionFont, Loc.T("Improved display alignment"),
                Loc.T("The span review shows how many pixels the planned window covers compared with Mainhand. When the current WoW window can be measured, the activity log also shows the change from its current size."),
                Loc.T("If your monitors touch on the desk but Windows shows a gap or offset, inspect the outlines in Advanced > Display Diagnostics. Arrange their edges in Windows Display Settings to match your desk."));
            AppendHelpSection(guide, sectionFont, Loc.T("If a Forever span shrinks after a few seconds"),
                Loc.T("After a manual Span WoW Now with a standard local layout, the activity log records if WoW returns to its old size. It distinguishes an observed resize from a Restore performed by Companion. Automatic recovery requires a matching earlier Restore Window and unchanged focus and display mode."),
                Loc.T("Before restoring manually, open Advanced > Display Diagnostics > Copy Display Diagnostics and include the result in your report."));
            AppendHelpSection(guide, sectionFont, Loc.T("Span displays"),
                Loc.T("Mirrored displays are selected as one desktop. If a monitor duplicates to an HDMI receiver, select that desktop once under Span displays. If Windows changes the mirror group, reselect the affected desktop and Mainhand before spanning again."),
                Loc.T("For a custom layout, open Advanced > Workspace layout, review the display assigned to each affected area, and save."));
            AppendHelpSection(guide, sectionFont, Loc.T("Close the dashboard or exit Companion"),
                Loc.T("The title-bar X hides the dashboard in the Windows notification area. Background monitoring continues if it was enabled. Choose Exit Companion from the tray menu to stop monitoring. Exiting now releases the tray menu and stops pending updates that could trigger a shutdown error."));
            AppendHelpSection(guide, sectionFont, Loc.T("Try Companion on macOS or Linux"),
                Loc.T("Companion test builds for macOS and Linux are available in the Offhand Discord. Join the Offhand channels to download a test build and share feedback."));

            AppendHelpSection(guide, sectionFont, Loc.T("Updates and support"),
                CompanionDistribution.UpdateHelpText(isStorePackage),
                CompanionDistribution.PrivacyNetworkText(isStorePackage),
                Loc.T("Website, Discord and CurseForge buttons open your default browser. For support, include the exact symptom, client, display arrangement, copied display diagnostics and /offhand diag. Review logs for private details before sharing."));
        }

        internal Form CreateHelpDialog(bool displayTroubleshooting)
        { return CreateGuideDialog(displayTroubleshooting, false); }

        internal Form CreateWhatsNewDialog()
        { return CreateGuideDialog(false, true); }

        private Form CreateGuideDialog(bool displayTroubleshooting, bool whatsNew)
        {
            string title = whatsNew ? Loc.T("What's new in ") + BaseVersion
                : displayTroubleshooting ? Loc.T("Display Troubleshooting") : Loc.T("Setup and Help");
            var help = new Form
            {
                Text = whatsNew ? "Offhand Companion " + BaseVersion + Loc.T(" - What's new")
                    : displayTroubleshooting ? title : Loc.T("Offhand Companion Help"),
                StartPosition = FormStartPosition.CenterParent,
                AutoScaleDimensions = new SizeF(96F, 96F),
                AutoScaleMode = AutoScaleMode.Dpi,
                Size = whatsNew ? new Size(660, 600) : new Size(740, 710),
                MinimumSize = new Size(540, 430),
                BackColor = cBg,
                ForeColor = cText,
                MinimizeBox = false,
                ShowInTaskbar = false
            };
            if (Icon != null) help.Icon = Icon;
            help.Load += (s, e) => CompanionUi.Fit(help, Screen.FromControl(this).WorkingArea);

            var heading = new Label
            {
                Text = title,
                Dock = DockStyle.Top,
                Height = 56,
                Padding = new Padding(22, 0, 12, 0),
                TextAlign = ContentAlignment.MiddleLeft,
                Font = new Font("Georgia", 15, FontStyle.Bold),
                ForeColor = cGoldBright,
                BackColor = cCard
            };
            var footer = new Panel { Dock = DockStyle.Bottom, Height = 56, Padding = new Padding(22, 10, 22, 12), BackColor = cCard };
            Button close = CreateButton(whatsNew ? Loc.T("Got it") : Loc.T("Close"), 0, 0, 120, 32, cBtnPrimaryBg, cGoldBright, cGold);
            close.Click += (s, e) => help.Close();
            if (whatsNew)
            {
                Button setupHelp = CreateButton(Loc.T("Setup help"),0,0,180,32,cBtnBg,cText,cBorderDim);
                setupHelp.Click += (s,e) => { help.DialogResult = DialogResult.Retry; help.Close(); };
                var buttons = DashboardButtonRow(new Control[] { setupHelp, close }, 32);
                buttons.Dock = DockStyle.Fill;
                buttons.BackColor = cCard;
                footer.Controls.Add(buttons);
            }
            else if (displayTroubleshooting)
            {
                Button settings = CreateButton(Loc.T("Windows Display Settings"), 0, 0, 0, 32, cBtnBg, cText, cBorderDim);
                settings.Click += (s, e) => OpenWindowsDisplaySettings(help);
                Button copy = CreateButton(Loc.T("Copy Diagnostics"), 0, 0, 0, 32, cBtnBg, cText, cBorderDim);
                copy.Click += (s, e) => CopyColorDiagnostics();
                var buttons = DashboardButtonRow(new Control[] { settings, copy, close }, 32);
                buttons.Dock = DockStyle.Fill;
                buttons.BackColor = cCard;
                footer.Controls.Add(buttons);
            }
            else
            {
                Button tutorial = CreateButton(Loc.T("Start Companion tutorial"),0,0,220,32,cBtnBg,cText,cBorderDim);
                tutorial.Click += (s,e) => { help.DialogResult = DialogResult.Retry; help.Close(); };
                Button support = CreateButton(Loc.T("Help Center"), 0, 0, 0, 32, cBtnBg, cText, cBorderDim);
                support.Click += (s, e) => OpenCommunityLink(CompanionDistribution.SupportUrl, Loc.T("the Offhand Help Center"));
                Button news = CreateButton(Loc.T("What's new"),0,0,130,32,cBtnBg,cText,cBorderDim);
                news.Click += (s,e) => { help.DialogResult = DialogResult.Yes; help.Close(); };
                var buttons = DashboardButtonRow(new Control[] { tutorial, news, support, close }, 32);
                buttons.Dock = DockStyle.Fill;
                buttons.BackColor = cCard;
                footer.Controls.Add(buttons);
            }

            var guide = new RichTextBox
            {
                Dock = DockStyle.Fill,
                ReadOnly = true,
                DetectUrls = false,
                BorderStyle = BorderStyle.None,
                BackColor = cBg,
                ForeColor = cText,
                Font = new Font("Segoe UI", 10),
                ScrollBars = RichTextBoxScrollBars.Vertical,
                AccessibleName = title + Loc.T(" guide")
            };
            CompanionUi.StyleScrollbars(guide);
            using (var sectionFont = new Font(guide.Font.FontFamily, 11, FontStyle.Bold))
            {
                if (whatsNew)
                {
                    AppendHelpSection(guide, sectionFont, Loc.T("WoW Forever"),
                        Loc.T("With monitoring on and auto-span off, Companion can reselect WoW Forever after a restart. If more than one client is open, choose one yourself. Span when you are ready."));
                    AppendHelpSection(guide, sectionFont, Loc.T("New features"),
                        Loc.T("Setup opens first. Preview your screens and use Swap screens when available. The full tutorial is in Help."),
                        Loc.T("Available updates now highlight the update button. The highlight stays still with high contrast or Windows animations off."),
                        Loc.T("When /offhand guide asks you to span, confirm in Companion. Auto-span waits until you choose Don't ask again and complete a span."));
                    AppendHelpSection(guide, sectionFont, Loc.T("Memory warnings"),
                        Loc.T("Companion warns you when Windows is low on memory. Save your work, close unused apps and check again. Critical pressure pauses auto-span."));
                    AppendHelpSection(guide, sectionFont, Loc.T("Language"),
                        Loc.T("Companion follows Windows or lets you choose one of 11 languages. Exit and reopen Companion to apply a change."));
                    AppendHelpSection(guide, sectionFont, Loc.T("Bug fixes"),
                        Loc.T("Forever recovery now keeps each character's saved HUD library separate. Keep a backup of your layouts."));
                }
                else if (displayTroubleshooting)
                {
                    AppendHelpSection(guide, sectionFont, Loc.T("Color and HDR"), DisplayColor.Guidance);
                    AppendHelpSection(guide, sectionFont, Loc.T("Windows display scaling"), DisplayScaling.Guidance);
                }
                else FillSetupHelp(guide, sectionFont);
            }
            guide.Select(0, 0);
            guide.ScrollToCaret();
            var guidePanel = new Panel { Dock = DockStyle.Fill, Padding = new Padding(22, 18, 22, 16), BackColor = cBg };
            guidePanel.Controls.Add(guide);
            help.Controls.Add(guidePanel);
            help.Controls.Add(footer);
            help.Controls.Add(heading);
            help.AcceptButton = close;
            help.CancelButton = close;
            help.ActiveControl = whatsNew ? (Control)guide : close;
            return help;
        }

        private void ShowHelpDialog(bool displayTroubleshooting = false)
        {
            DialogResult action = DialogResult.None;
            SuspendUiPolling();
            try
            {
                using (Form help = CreateHelpDialog(displayTroubleshooting))
                    action = help.ShowDialog(this);
            }
            finally { ResumeUiPolling(); }
            if (action == DialogResult.Retry) StartDashboardTutorial();
            else if (action == DialogResult.Yes) ShowWhatsNew();
        }

        private void ShowWhatsNew()
        {
            bool setupHelp = false;
            SuspendUiPolling();
            try {
                using (Form news = CreateWhatsNewDialog()) setupHelp = news.ShowDialog(this) == DialogResult.Retry;
                if (RememberCompanionVersion(appSettings)) SaveConfig();
            }
            catch (Exception ex) { AddLog(Loc.T("Could not show update notes. Read them from Help > What's new. ") + ex.Message); }
            finally { ResumeUiPolling(); }
            if (setupHelp) ShowHelpDialog();
        }

        private static void DrawLanguageGlobe(object sender, PaintEventArgs e)
        {
            var button = (Button)sender;
            float size = Math.Min(button.ClientSize.Height * .64f, button.ClientSize.Width * .45f);
            float x = button.ClientSize.Width / 2f - size * .8f, y = (button.ClientSize.Height - size) / 2f;
            var g = e.Graphics;
            g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            using (var pen = new Pen(button.ForeColor, Math.Max(1.2f, size * .08f))) {
                g.DrawEllipse(pen, x, y, size, size);
                g.DrawEllipse(pen, x + size * .28f, y, size * .44f, size);
                g.DrawLine(pen, x, y + size / 2, x + size, y + size / 2);
                g.DrawLines(pen, new[] {
                    new PointF(x + size * 1.22f, y + size * .42f),
                    new PointF(x + size * 1.42f, y + size * .62f),
                    new PointF(x + size * 1.62f, y + size * .42f)
                });
            }
        }

        private void ShowLanguageMenu(Button anchor)
        {
            string saved;
            appSettings.TryGetValue(Loc.Setting, out saved);
            var menu = new ContextMenuStrip();
            for (int i = -1; i < Loc.Codes.Length; i++)
            {
                string code = i < 0 ? null : Loc.Codes[i];
                var item = new ToolStripMenuItem(i < 0 ? Loc.T("Automatic (Windows)") : Loc.Names[i]);
                item.Checked = Array.IndexOf(Loc.Codes, saved) == i;
                item.Click += (s, e) =>
                {
                    if (item.Checked) return;
                    if (code == null) appSettings.Remove(Loc.Setting);
                    else appSettings[Loc.Setting] = code;
                    bool ok = SaveConfig();
                    if (!ok)
                    {
                        if (saved == null) appSettings.Remove(Loc.Setting);
                        else appSettings[Loc.Setting] = saved;
                    }
                    MessageBox.Show(this, ok
                        ? Loc.T("The language will change the next time you open Companion. Choose Exit Companion in the dashboard and reopen the app. Your WoW window will stay as it is.")
                        : Loc.T("Could not save your language. Check that your settings folder is writable."),
                        Loc.T("Language"), MessageBoxButtons.OK, ok ? MessageBoxIcon.Information : MessageBoxIcon.Warning);
                };
                menu.Items.Add(item);
                if (i == -1) menu.Items.Add(new ToolStripSeparator());
            }
            menu.Closed += (s, e) => BeginInvoke(new Action(menu.Dispose));
            menu.Show(anchor, new Point(0, anchor.Height));
        }

        private void InitializeTray()
        {
            trayIcon = new NotifyIcon
            {
                Text = "Offhand Companion",
                Visible = true
            };

            // Programmatic icon or loaded icon
            if (this.Icon != null)
            {
                trayIcon.Icon = this.Icon;
            }
            else
            {
                using (Bitmap bmp = new Bitmap(16, 16))
                using (Graphics g = Graphics.FromImage(bmp))
                using (SolidBrush brush = new SolidBrush(Color.FromArgb(90, 184, 255)))
                using (Font font = new Font("Georgia", 9, FontStyle.Bold))
                {
                    g.Clear(Color.FromArgb(8, 10, 18));
                    g.DrawString("A", font, brush, 1, 0);
                    trayIcon.Icon = Icon.FromHandle(bmp.GetHicon());
                }
            }

            ContextMenuStrip trayMenu = new ContextMenuStrip
            {
                BackColor = cCard,
                ForeColor = cText
            };

            ToolStripMenuItem itemOpen = new ToolStripMenuItem(Loc.T("Open Dashboard"));
            itemOpen.Click += (s, e) => { RestoreForm(); };
            trayMenu.Items.Add(itemOpen);

            ToolStripMenuItem itemHelp = new ToolStripMenuItem(Loc.T("Help / Setup Guide"));
            itemHelp.Click += (s, e) => { RestoreForm(); ShowHelpDialog(); };
            trayMenu.Items.Add(itemHelp);

            itemCheckUpdates = new ToolStripMenuItem(CompanionDistribution.UpdateMenuText(isStorePackage));
            itemCheckUpdates.Click += (s, e) => { RestoreForm(); CheckForUpdates(); };
            trayMenu.Items.Add(itemCheckUpdates);

            trayMenu.Items.Add(new ToolStripSeparator());

            ToolStripMenuItem itemSpan = new ToolStripMenuItem(Loc.T("Span WoW Now"));
            itemSpan.Click += (s, e) => { InvokeSpanWindow(true); };
            trayMenu.Items.Add(itemSpan);

            itemAuto = new ToolStripMenuItem(Loc.T("Automatically Span on Launch"))
            {
                Checked = chkAutoSpan.Checked,
                Enabled = chkAutoSpan.Enabled
            };
            itemAuto.Click += (s, e) =>
            {
                if (RemoteDesktop.Read() != RemoteDesktop.State.Local) return;
                chkAutoSpan.Checked = !chkAutoSpan.Checked;
                itemAuto.Checked = chkAutoSpan.Checked;
            };
            trayMenu.Items.Add(itemAuto);

            itemRestoreSpanPrompt = new ToolStripMenuItem(Loc.T("Show span confirmation again"))
                { Enabled = !SpanPreflight.Ask(appSettings) };
            itemRestoreSpanPrompt.Click += (s, e) => SetSpanConfirmation(true);
            trayMenu.Items.Add(itemRestoreSpanPrompt);

            itemMonitor = new ToolStripMenuItem(Loc.T("Pause background monitoring"));
            itemMonitor.Click += (s, e) => { ToggleBackgroundMonitoring(); };
            trayMenu.Items.Add(itemMonitor);

            trayMenu.Items.Add(new ToolStripSeparator());

            ToolStripMenuItem itemExit = new ToolStripMenuItem(Loc.T("Exit"));
            itemExit.Click += (s, e) => { ExitApplication(); };
            trayMenu.Items.Add(itemExit);

            trayIcon.ContextMenuStrip = trayMenu;
            trayIcon.DoubleClick += (s, e) => { RestoreForm(); };
        }

        private void RestoreForm()
        {
            this.Show();
            this.WindowState = FormWindowState.Normal;
            this.Activate();
            QueueDashboardFit();
        }

        internal void ToggleBackgroundMonitoring()
        {
            isMonitoring = !isMonitoring;
            if (!isMonitoring) clientSelection.CancelForeverRelaunch();
            if (!isMonitoring) classicRecovery.Clear();
            if (itemMonitor != null)
                itemMonitor.Text = isMonitoring ? Loc.T("Pause background monitoring") : Loc.T("Resume background monitoring");
            AddLog(isMonitoring ? Loc.T("Background auto-watcher resumed.") : Loc.T("Background auto-watcher PAUSED by user."));
            UpdateDashboardStatusSummary();
        }

        private void ExitApplication()
        {
            isExplicitExit = true;
            if (cancelLayoutTrial != null) cancelLayoutTrial();
            windowCoverage.Stop();
            StopSpanVerification();
            if (monitorTimer != null) monitorTimer.Stop();
            coaWindow.Clear();
            if (remoteSpan != null) InvokeRestoreWindow(false);
            if (trayIcon != null) trayIcon.Visible = false;
            this.Close();
            Application.Exit();
        }

        private void AddLog(string message)
        {
#if GRAININESS_TEST
            SpanPresentationTest.Log(message);
#endif
            if (GraphicsRecoveryTestBuild)
            {
                try { File.AppendAllText(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, RecoveryScope.ToLowerInvariant() + "-recovery.log"),
                    DateTime.UtcNow.ToString("o") + " " + message + Environment.NewLine); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
            if (Disposing || IsDisposed) return;
            if (logBox == null) { configWarning = message; return; }
            if (logBox.Disposing || logBox.IsDisposed) return;
            string time = DateTime.Now.ToString("HH:mm:ss");
            activityLogEntries.Insert(0, string.Format("[{0}] {1}", time, message));
            while (activityLogEntries.Count > 100) activityLogEntries.RemoveAt(activityLogEntries.Count - 1);
            logBox.Lines = activityLogEntries.ToArray();
            logBox.SelectionStart = 0;
            logBox.SelectionLength = 0;
            logBox.ScrollToCaret();
        }

        private void InitializeTimer()
        {
            monitorTimer = new Timer
            {
                Interval = 2000
            };
            monitorTimer.Tick += (s, e) => { OnTimerTick(); };
            monitorTimer.Start();
        }

        private void SuspendUiPolling()
        {
            uiInteractionPaused = true;
            if (monitorTimer != null) monitorTimer.Stop();
        }

        private void ResumeUiPolling()
        {
            if (tutorialOverlay != null) { uiInteractionPaused = true; return; }
            uiInteractionPaused = false;
            if (monitorTimer == null || isExplicitExit || Disposing || IsDisposed) return;
            monitorTimer.Start();
        }

        private void SaveSpanDelay()
        {
            if (refreshingSpanDelay || RemoteDesktop.Read() != RemoteDesktop.State.Local) return;
            appSettings["DelaySpan"] = numDelaySpan.Value.ToString();
            SaveConfig();
        }

        private void RememberWowDirectory(string wowDir)
        {
            if (string.IsNullOrEmpty(wowDir)) return;
            lastObservedWowDir = wowDir;
            string saved;
            if (!appSettings.TryGetValue("LastWowDir", out saved) ||
                !string.Equals(saved, wowDir, StringComparison.OrdinalIgnoreCase))
            {
                appSettings["LastWowDir"] = wowDir;
                SaveConfig();
            }
        }

        private string ResolveStoppedWowDirectory()
        {
            if (!string.IsNullOrEmpty(lastObservedWowDir) && Directory.Exists(lastObservedWowDir))
                return lastObservedWowDir;
            string saved;
            if (appSettings.TryGetValue("LastWowDir", out saved) && Directory.Exists(saved))
                return saved;

            var companion = new DirectoryInfo(AppDomain.CurrentDomain.BaseDirectory.TrimEnd(
                Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar));
            var addon = companion.Name.Equals("Companion", StringComparison.OrdinalIgnoreCase) ? companion.Parent : null;
            var addOns = addon == null ? null : addon.Parent;
            var interfaceDirectory = addOns == null ? null : addOns.Parent;
            var wow = interfaceDirectory == null ? null : interfaceDirectory.Parent;
            if (addon != null && addOns != null && interfaceDirectory != null && wow != null &&
                addon.Name.Equals("Offhand", StringComparison.OrdinalIgnoreCase) &&
                addOns.Name.Equals("AddOns", StringComparison.OrdinalIgnoreCase) &&
                interfaceDirectory.Name.Equals("Interface", StringComparison.OrdinalIgnoreCase))
                return wow.FullName;
            return null;
        }

        private void RefreshForeverStateWhileStopped()
        {
            if (bridgeAttemptedWhileStopped) return;
            bridgeAttemptedWhileStopped = true;
            string wowDir = ResolveStoppedWowDirectory();
            if (string.IsNullOrEmpty(wowDir)) return;
            string message;
            ForeverStateBridge.TryRefresh(wowDir, out message);
            AddLog(message);
        }

        private void UpdateControllerAimControl(bool local, string wowDir, MonitorSelection.Plan plan, bool applied, bool clientRunning)
        {
            bool forever = ClassicGraphicsRecovery.IsSupportedClient(wowDir, ClassicGraphicsRecovery.ClientScope.Forever);
            bool overridden = ForeverControllerAim.HasProfileOverride(appSettings);
            bool enabled = ForeverControllerAim.Enabled(appSettings);
            bool show = local && (!clientRunning || forever || string.IsNullOrEmpty(wowDir));
            chkControllerAim.Visible = show;
            lblControllerAimStatus.Visible = show;
            Rectangle previewBounds;
            bool eligible = ForeverControllerAim.TryBounds(plan, out previewBounds);
            chkControllerAim.Enabled = (!clientRunning || forever) && !overridden && (eligible || enabled);
            chkControllerAim.Checked = enabled;
            string state = applied ? (enabled ? Loc.T("Applied") : Loc.T("Off after next span"))
                : enabled ? Loc.T("Saved for the next span") : Loc.T("Off");

            string source = overridden ? Loc.T("Change this plan’s aim setting in Workspace profiles.")
                : Loc.T("If hover or pings miss the white dot on Mainhand, enable alignment, span WoW and reload.");
            string preview = ForeverControllerAim.Preview(plan);
            bool canConfigure = !clientRunning || forever;
            string guidance = canConfigure ? source + "\r\n" + preview
                : Loc.T("Start WoW Forever or select its client before setting gamepad aim alignment.");
            string status = eligible ? state : preview;
            if (overridden && canConfigure) status += "\r\n" + source;
            lblControllerAimStatus.Text = canConfigure ? status : guidance;
            if (chkControllerAim.AccessibleDescription != guidance)
            {
                chkControllerAim.AccessibleDescription = guidance;
                uiToolTips.SetToolTip(chkControllerAim, guidance);
            }
        }

        private void RefreshSelectedColorStatus()
        {
            var displays = ReadDisplays();
            MonitorSelection.Plan plan = null;
            string planFailure = null;
            try { plan = GetMonitorPlan(displays); }
            catch (Exception ex) { planFailure = ex.Message; }
            RefreshColorStatus(displays, plan, planFailure);
        }

        private List<int> CheckedDisplayIndices()
        {
            var selected = new List<int>();
            if (clbMonitors != null)
                foreach (int index in clbMonitors.CheckedIndices) selected.Add(index);
            return selected;
        }

        private DisplaySelectionFeedback.State ReadDisplaySelectionFeedback()
        {
            var choice = cmbMainhand == null ? null : cmbMainhand.SelectedItem as DisplayChoice;
            return DisplaySelectionFeedback.Inspect(uiDisplays, CheckedDisplayIndices(), choice == null ? -1 : choice.Index);
        }

        private string DisplaySelectionDiagnosticText(List<MonitorSelection.Display> displays, string planFailure)
        {
            var text = new StringBuilder();
            bool custom = IsCustomSelection();
            text.AppendLine("Layout mode: " + (custom ? "custom workspace" : "standard display selection"));
            text.AppendLine("Session state: " + remoteState);
            text.AppendLine("Selection snapshot matches current displays: " + MonitorSelection.SameDisplays(uiDisplays, displays));
            text.AppendLine("Selection controls refreshing: " + refreshingDisplayControls);
            var selected = CheckedDisplayIndices();
            // Standard controls are inactive for custom plans. Keep that fact
            // explicit rather than blaming a custom plan's unchecked dashboard.
            bool standardControlsActive = !custom && remoteState == RemoteDesktop.State.Local;
            text.AppendLine("Standard selection controls: " + (standardControlsActive ? "active" : "inactive"));
            if (standardControlsActive)
            {
                var feedback = ReadDisplaySelectionFeedback();
                text.AppendLine("Selection status: " + feedback.Code);
                text.AppendLine("Selection detail: " + feedback.Message);
            }
            text.AppendLine("Checked display count: " + selected.Count);
            foreach (int index in selected)
                text.AppendLine("Checked display: " + (uiDisplays != null && index >= 0 && index < uiDisplays.Count
                    ? DisplaySelectionFeedback.Label(uiDisplays[index], index) + "; device=" + uiDisplays[index].DeviceName
                    : "unavailable (index " + index + ")"));
            var choice = cmbMainhand == null ? null : cmbMainhand.SelectedItem as DisplayChoice;
            text.AppendLine("Mainhand control: " + (choice == null ? "not selected"
                : Loc.T("Display ") + (choice.Index + 1) + "; device=" + choice.DeviceName
                    + "; checked=" + selected.Contains(choice.Index)
                    + "; identity=" + (string.IsNullOrWhiteSpace(choice.StableId) ? "<missing>" : choice.StableId)));
            text.AppendLine("Forever gamepad aim preference: " + ForeverControllerAim.Enabled(appSettings));
            text.AppendLine("Single-display split control: " + (chkSingleSplit != null && chkSingleSplit.Checked));
            string version;
            text.AppendLine("Saved identity version: " + (appSettings.TryGetValue("DisplayIdentityVersion", out version) ? version : "<missing>"));
            text.AppendLine("Saved identity bindings: MonitorIdentities=" + appSettings.ContainsKey("MonitorIdentities")
                + "; MainhandIdentity=" + appSettings.ContainsKey("MainhandIdentity"));
            string identities, mainhandIdentity;
            text.AppendLine("Saved monitor identities: " + (appSettings.TryGetValue("MonitorIdentities", out identities) ? identities : "<missing>"));
            text.AppendLine("Saved Mainhand identity: " + (appSettings.TryGetValue("MainhandIdentity", out mainhandIdentity) ? mainhandIdentity : "<missing>"));
            text.AppendLine("Saved identity bindings valid: " + MonitorSelection.HasSavedIdentitySettings(appSettings));
            var savedState = MonitorSelection.InspectSavedDisplays(appSettings, displays);
            text.AppendLine("Saved display state: " + savedState);
            text.AppendLine("Saved display selection confirmed: " + (HasStableIdentitySettings() && !requiresDisplayIdentityConfirmation
                && savedState == MonitorSelection.SavedDisplayState.Available && planFailure == null));
            text.AppendLine("Saved plan validation: " + (planFailure ?? "passed"));
            foreach (var display in displays)
            {
                text.AppendLine(DisplaySelectionFeedback.Label(display, display.Index) + "; device=" + display.DeviceName
                    + "; bounds=" + display.Bounds + "; primary=" + display.Primary
                    + "; identity=" + (string.IsNullOrWhiteSpace(display.StableId) ? "<missing>" : display.StableId));
                text.AppendLine("Identity lookup: " + (display.IdentityDetail ?? "<unavailable>"));
                if (DisplayIdentity.IsMirror(display.StableId) && display.Targets != null)
                    text.AppendLine("Mirrored target paths: " + string.Join(" | ", display.Targets));
            }
            return text.ToString();
        }

        private static void AppendWorkspaceDiagnostic(StringBuilder detail, int number,
            MonitorSelection.Display display, Rectangle area)
        {
            // The editor measures from the monitor's top left. The WoW window can extend past its bottom.
            Rectangle monitor = display.Bounds;
            detail.AppendFormat("Planned workspace {0} (Display {1}, physical px): left={2}, top={3}, width={4}, height={5}"
                + "; desktop X={6}, Y={7}; bottom margin={8} px\r\n",
                number, display.Index + 1, area.Left - monitor.Left, area.Top - monitor.Top,
                area.Width, area.Height, area.Left, area.Top, monitor.Bottom - area.Bottom);
        }

        private void CopyColorDiagnostics()
        {
            RefreshSelectedColorStatus();
            try
            {
                Clipboard.SetText("Offhand Companion " + FullVersion
                    + "\r\nBuild: " + ((AssemblyFileVersionAttribute)Attribute.GetCustomAttribute(typeof(CompanionForm).Assembly,
                        typeof(AssemblyFileVersionAttribute))).Version
                    + "\r\nWindows: " + Environment.OSVersion.Version
                    + "\r\nSettings storage: " + (isStorePackage ? "Microsoft Store package data" : "local user profile")
                    + "\r\nCaptured UTC: " + DateTime.UtcNow.ToString("u")
                    + "\r\n" + colorDiagnostics
                    + "\r\nWindows display state only; game HDR conversion, WoW UI/render scale and image brightness are not measured."
                    + (lastSpanBoundsFailure == null ? "" : "\r\n\r\n" + lastSpanBoundsFailure));
                AddLog(Loc.T("Display diagnostics copied to clipboard."));
            }
            catch (ExternalException) { MessageBox.Show(this, Loc.T("The clipboard is busy. Try copying the diagnostics again."), Loc.T("Display Diagnostics")); }
            catch (System.Threading.ThreadStateException) { MessageBox.Show(this, Loc.T("Clipboard access is unavailable in this session."), Loc.T("Display Diagnostics")); }
        }

        internal static bool OrdinaryPair(IList<MonitorSelection.Display> displays)
        {
            if (displays == null || displays.Count != 2) return false;
            foreach (var display in displays)
                if (string.IsNullOrWhiteSpace(display.StableId) || DisplayIdentity.IsMirror(display.StableId)) return false;
            return !string.Equals(displays[0].StableId, displays[1].StableId, StringComparison.OrdinalIgnoreCase);
        }

        private bool CanSwapDisplays(List<MonitorSelection.Display> displays)
        {
            return remoteState == RemoteDesktop.State.Local && !refreshingDisplayControls && !IsCustomSelection()
                && OrdinaryPair(displays) && MonitorSelection.SameDisplays(uiDisplays, displays)
                && cmbMainhand.Items.Count == 2 && cmbMainhand.SelectedIndex >= 0
                && clbMonitors.CheckedItems.Count == 2 && !requiresDisplayIdentityConfirmation
                && MonitorSelection.InspectSavedDisplays(appSettings, displays) == MonitorSelection.SavedDisplayState.Available;
        }

        private bool CanSuggestWorkspaces()
        {
            string version;
            return remoteState == RemoteDesktop.State.Local && !refreshingDisplayControls && !IsCustomSelection()
                && uiDisplays != null && uiDisplays.Count >= 3 && clbMonitors != null && cmbMainhand != null
                && chkSingleSplit != null && !chkSingleSplit.Checked && clbMonitors.CheckedItems.Count == 2
                && clbMonitors.CheckedIndices.Contains(cmbMainhand.SelectedIndex)
                && (!appSettings.TryGetValue("DisplayIdentityVersion", out version) || version == "1" || version == "2");
        }

        internal static string SetupDisplayNote(string alignment, bool mixed, bool suggestWorkspaces)
        {
            var lines = new List<string>();
            if (mixed) lines.Add(Loc.T("Mixed HDR/SDR may affect brightness. See Advanced > Display Diagnostics before spanning."));
            if (!string.IsNullOrEmpty(alignment)) lines.Add(alignment);
            if (suggestWorkspaces) lines.Add(Loc.T("Check a third display to review Multiple workspaces. You can use up to four displays."));
            return string.Join("\r\n", lines.ToArray());
        }

        private void RefreshColorStatus(List<MonitorSelection.Display> displays, MonitorSelection.Plan plan, string planFailure = null)
        {
            if (displayPreview != null) displayPreview.SetLayout(displays, plan);
            if (setupPreview != null) {
                bool swap = CanSwapDisplays(displays);
                swapDisplays.Enabled = swap;
                // On a fresh machine the proposed arrangement has no saved
                // identity yet. Draw the selected pair without persisting it.
                var proposal = plan;
                if (proposal == null && swap) {
                    try {
                        proposal = MonitorSelection.CreatePlan(displays[0].StableId + "|" + displays[1].StableId,
                            null, null, displays[cmbMainhand.SelectedIndex].StableId, null, false, false, displays);
                    } catch (InvalidOperationException) { swapDisplays.Enabled = false; }
                }
                setupPreview.SetLayout(displays, proposal);
            }
            if (lblColorModes == null) return;
            bool local = remoteState == RemoteDesktop.State.Local;
            bool suggest = CanSuggestWorkspaces() && MonitorSelection.SameDisplays(uiDisplays, displays);
            if (plan == null)
            {
                lblDisplayAlignment.Text = SetupDisplayNote(null, false, suggest);
                lblDisplayAlignment.ForeColor = cMuted;
                lblColorModes.Text = Loc.T("Display layout is not confirmed. Copy Display Diagnostics includes selection and monitor identity details.");
                lblColorWarning.Text = "";
                lblColorWarning.ForeColor = cMuted;
                lblScaleInfo.Text = "";
                colorDiagnostics = lblColorModes.Text + "\r\n" + DisplaySelectionDiagnosticText(displays,
                    planFailure ?? Loc.T("No confirmed display plan is available."));
                lastColorDiagnostic = null;
                return;
            }
            string failure;
            var states = DisplayColor.Read(out failure);
            var mainhand = displays.Find(display => display.Index == plan.MainhandIndex);
            var workspace = displays.Find(display => display.Index == plan.WorkspaceIndex);
            var game = DisplayColor.Lookup(states, mainhand == null ? null : mainhand.DeviceName, failure);
            var work = DisplayColor.Lookup(states, workspace == null ? null : workspace.DeviceName, failure);
            var gameScale = DisplayScaling.Read(mainhand);
            var workScale = plan.SplitSingle ? gameScale : DisplayScaling.Read(workspace);
            bool mixed = DisplayColor.IsMixed(game, work, plan.SplitSingle);
            bool unknown = game.Active == DisplayColor.Mode.Unknown || work.Active == DisplayColor.Mode.Unknown;
            string colorSummary = string.Format(Loc.T("Mainhand (Display {0}): {1}, {2}\r\nOffhand (Display {3}): {4}, {5}{6}"),
                plan.MainhandIndex + 1, game.Label, gameScale.Label, plan.WorkspaceIndex + 1, work.Label,
                workScale.Label, plan.SplitSingle ? Loc.T(" (same display)") : "");
            string scaleSummary = DisplayScaling.Summary(gameScale, workScale, plan.SplitSingle);
            var scaleByIndex=new Dictionary<int,DisplayScaling.State>{{plan.MainhandIndex,gameScale}};
            scaleByIndex[plan.WorkspaceIndex]=workScale;
            if(plan.MultiRegion) {
                var lines=new List<string>{string.Format(Loc.T("Mainhand (Display {0}): {1}, {2}"),plan.MainhandIndex+1,game.Label,gameScale.Label)};
                var scales=new List<DisplayScaling.State>{gameScale};
                unknown=game.Active==DisplayColor.Mode.Unknown;var colors=new List<DisplayColor.State>{game};
                for(int i=0;i<plan.Workspaces.Length;i++) {
                    var region=plan.Workspaces[i];var display=displays[region.DisplayIndex];
                    var color=DisplayColor.Lookup(states,display.DeviceName,failure);var scale=DisplayScaling.Read(display);
                    if(!scaleByIndex.ContainsKey(region.DisplayIndex))scales.Add(scale);
                    scaleByIndex[region.DisplayIndex]=scale;colors.Add(color);unknown|=color.Active==DisplayColor.Mode.Unknown;
                    lines.Add(string.Format(Loc.T("Workspace {0} (Display {1}): {2}, {3}"),i+1,region.DisplayIndex+1,color.Label,scale.Label));
                }
                mixed=false;foreach(var a in colors)foreach(var b in colors)mixed|=DisplayColor.IsMixed(a,b,false);
                colorSummary=string.Join("\r\n",lines.ToArray());
                scaleSummary=DisplayScaling.Summary(scales);
            }
            // Each TextChanged event sizes the dashboard. Publish only the final values.
            lblDisplayAlignment.Text = local ? SetupDisplayNote(MonitorSelection.AlignmentGuidance(plan, displays, true), mixed, suggest) : "";
            lblDisplayAlignment.ForeColor = local && mixed ? cYellow : cMuted;
            lblColorModes.Text = colorSummary;
            lblColorWarning.Text = mixed ? Loc.T("Mixed HDR/SDR displays: WoW may appear too bright or washed out. See Display Troubleshooting.")
                : unknown ? Loc.T("Windows could not confirm every color mode. See Display Troubleshooting for guidance.")
                : Loc.T("Windows display modes detected. Game HDR conversion is not measured.");
            lblColorWarning.ForeColor = mixed ? cYellow : cMuted;
            lblScaleInfo.Text = scaleSummary;
            var detail = new StringBuilder();
            detail.Append(DisplaySelectionDiagnosticText(displays, planFailure));
            detail.AppendLine(lblColorModes.Text);
            detail.AppendLine(lblColorWarning.Text);
            detail.AppendLine(lblScaleInfo.Text);
            Rectangle aimWindow;
            bool planAim = clientSelection.Current != null && ForeverControllerAim.Applies(appSettings,
                remoteState == RemoteDesktop.State.Local, lastObservedWowDir, plan);
            if (remoteState == RemoteDesktop.State.Local && (clientSelection.Current == null
                || ClassicGraphicsRecovery.IsSupportedClient(lastObservedWowDir, ClassicGraphicsRecovery.ClientScope.Forever)))
                detail.AppendLine(ForeverControllerAim.Preview(plan));
            if (planAim)
                detail.AppendLine(ForeverControllerAim.TryBounds(plan, out aimWindow)
                    ? MonitorSelection.WindowPixelSummary(plan, aimWindow)
                    : Loc.T("Gamepad aim alignment exceeds the supported window size."));
            else
            {
                detail.AppendLine(MonitorSelection.WindowPixelSummary(plan));
                if (remoteState == RemoteDesktop.State.Local && ForeverControllerAim.Enabled(appSettings)
                    && ClassicGraphicsRecovery.IsSupportedClient(lastObservedWowDir, ClassicGraphicsRecovery.ClientScope.Forever)
                    && !ForeverControllerAim.SupportsLayout(plan))
                    detail.AppendLine(Loc.T("Gamepad aim alignment is saved for two full displays or a Secondary Area. This layout uses its own window bounds."));
            }
            if (plan.MultiRegion)
            {
                for (int i = 0; i < plan.Workspaces.Length; i++)
                {
                    var region = plan.Workspaces[i];
                    AppendWorkspaceDiagnostic(detail, i + 1, displays[region.DisplayIndex], region.Bounds);
                }
            }
            else if (plan.IsCustom)
                AppendWorkspaceDiagnostic(detail, 1, displays[plan.WorkspaceIndex], plan.WorkspaceBounds);
            string alignment = remoteState == RemoteDesktop.State.Local ? MonitorSelection.AlignmentGuidance(plan, displays) : null;
            if (alignment != null) detail.AppendLine(alignment);
            foreach (int index in plan.Indices)
            {
                var display = displays.Find(item => item.Index == index);
                if (display == null) continue;
                var state = DisplayColor.Lookup(states, display.DeviceName, failure);
                DisplayScaling.State scale;if(!scaleByIndex.TryGetValue(index,out scale))scale=DisplayScaling.Read(display);
                detail.AppendFormat(Loc.T("Display {0}: {1}; identity={2}; bounds={3}; {4}; {5}; {6}; {7}\r\n"),
                    index + 1, display.DeviceName, display.StableId, display.Bounds, state.Label, state.Detail, scale.Label, scale.Detail);
                detail.AppendLine("Identity lookup: " + display.IdentityDetail);
            }
            colorDiagnostics = detail.ToString();
            if (!string.Equals(lastColorDiagnostic, colorDiagnostics, StringComparison.Ordinal))
            {
                lastColorDiagnostic = colorDiagnostics;
                AddLog(Loc.T("Display diagnostics: ") + colorDiagnostics.Trim());
            }
        }

        private static string DescribeDashboardLayout(MonitorSelection.Plan plan, bool applied, bool wowRunning = true, bool restored = false)
        {
            string state = Loc.T("Selected display layout");
            if (applied) state = Loc.T("Layout sent to WoW");
            else if (restored) state = Loc.T("WoW is in its restored window.");
            else if (wowRunning) state = Loc.T("Layout selected. Click Span WoW Now to apply.");
            string game = string.Format(Loc.T("Game {0} × {1}"), plan.MainhandBounds.Width, plan.MainhandBounds.Height);
            string workspace = plan.MultiRegion
                ? string.Format(Loc.T("Workspaces × {0} · Displays × {1}"), plan.Workspaces.Length, plan.Indices.Length)
                : string.Format(Loc.T("Workspace {0} × {1}{2}"), plan.WorkspaceBounds.Width, plan.WorkspaceBounds.Height,
                    plan.SplitSingle ? Loc.T(" (single display)") : "");
            string mode = plan.IsCustom || plan.FlexibleLayout
                ? Loc.T("Custom workspace: selected areas")
                : plan.SplitSingle ? Loc.T("Standard layout: equal split") : Loc.T("Standard layout: full monitors");
            string detail = mode + "\r\n" + state + "\r\n" + game + "  •  " + workspace;
            if (!plan.IsCustom && !plan.SplitSingle && plan.WorkspaceBounds.Height > plan.WorkspaceBounds.Width
                && plan.Bounds.Height > plan.MainhandBounds.Height)
                detail += Loc.T("\r\nFull portrait can reduce FPS. Try 85% or 75% Render Scale in WoW Graphics.");
            return detail;
        }

        private void UpdateDashboardStatusSummary()
        {
            if (lblStatusSummary == null) return;
            string text;
            Color color;
            if (!isMonitoring) { text = Loc.T("Monitoring paused"); color = cYellow; }
            else if (lblDisplayInfo.ForeColor == cYellow) { text = Loc.T("Check display layout"); color = cYellow; }
            else if (lblAddonStatus.ForeColor == cYellow) { text = Loc.T("Check add-on"); color = cYellow; }
            else if (lblWowStatus.ForeColor == cGreen) { text = Loc.T("WoW running"); color = cGreen; }
            else
            {
                string state = lblWowStatus.Text.Replace("WoW: ", "");
                text = "WoW " + (state.Length == 0 ? Loc.T("checking...") : char.ToLowerInvariant(state[0]) + state.Substring(1));
                color = cMuted;
            }
            lblStatusSummary.Text = "\u25CF " + text;
            lblStatusSummary.ForeColor = color;
            uiToolTips.SetToolTip(lblStatusSummary, text + Loc.T(". Select Show for details."));
        }

        internal static string HeaderVersionText(AddonStatus status, bool anyWoWProcess)
        {
            string addon = anyWoWProcess ? Loc.T("checking WoW") : Loc.T("waiting for WoW");
            if (status != null) {
                string version = (status.Version ?? "").Trim();
                string release = (status.ReleaseTag ?? "").Trim();
                string releaseName = Regex.Replace(release, @"^beta\.(\d+)$", "Beta $1", RegexOptions.IgnoreCase);
                addon = version;
                if (release.Length > 0 && version.IndexOf(release, StringComparison.OrdinalIgnoreCase) < 0)
                    addon += (addon.Length > 0 ? " " : "") + releaseName;
                if (addon.Length == 0) addon = status.Installed ? Loc.T("version unavailable") : Loc.T("not found");
            }
            return "v" + FullVersion + Loc.T(" | Addon: ") + addon + Loc.T(" | Crafted by: N4UX");
        }

        internal void UpdateClientStatus(AddonStatus status, bool anyWoWProcess)
        {
            string headerText = HeaderVersionText(status, anyWoWProcess);
            if (lblHeaderVersion != null && lblHeaderVersion.Text != headerText) {
                lblHeaderVersion.Text = headerText;
                LayoutDashboardCards();
            }
            if (status == null)
            {
                bool chooseClient = anyWoWProcess && cmbWowClient != null && cmbWowClient.Items.Count > 1
                    && cmbWowClient.SelectedIndex == 0;
                lblWowStatus.Text = chooseClient ? Loc.T("WoW: Choose a client") : anyWoWProcess ? Loc.T("WoW: Waiting for a game window") : Loc.T("WoW: Not running");
                lblWowStatus.ForeColor = cMuted;
                lblAddonStatus.Text = Loc.T("Offhand addon: Waiting for WoW");
                lblAddonStatus.ForeColor = cMuted;
                lblAddonReason.Text = chooseClient ? Loc.T("Choose the WoW client above Span WoW Now to check its addon.")
                    : anyWoWProcess ? Loc.T("Wait for WoW to open. Keep one WoW window open when using Remote Desktop.")
                    : Loc.T("Start WoW to check the addon for that client.");
                UpdateDashboardStatusSummary();
                return;
            }

            string client = "";
            if (!string.IsNullOrEmpty(status.WowDir))
            {
                switch (Path.GetFileName(status.WowDir).ToLowerInvariant())
                {
                    case "_retail_": client = "Retail"; break;
                    case "_forever_": client = "Forever"; break;
                    case "_classic_": client = "Classic"; break;
                    case "_classic_era_": client = "Classic Era"; break;
                    case "_anniversary_": client = "Anniversary"; break;
                    case "_ptr_": case "_classic_ptr_": client = "PTR"; break;
                    case "_beta_": case "_classic_beta_": client = "Beta"; break;
                }
            }
            lblWowStatus.Text = string.IsNullOrEmpty(client) ? Loc.T("WoW: Running") : "WoW: " + client + Loc.T(" running");
            lblWowStatus.ForeColor = cGreen;
            string release = string.IsNullOrWhiteSpace(status.ReleaseTag) ? "" : " (" + status.ReleaseTag + ")";
            lblAddonStatus.Text = status.Installed
                ? Loc.T("Offhand addon: Installed") + release : Loc.T("Offhand addon: Needs attention");
            lblAddonStatus.ForeColor = status.Installed ? cGreen : cYellow;
            lblAddonReason.Text = status.Installed
                ? Loc.T("Confirm Offhand is enabled in WoW. ") + LayoutApplyInstruction
                : status.SetupHint;
            if (!status.Installed && !statusAutoExpandedForWarning && statusPanel != null
                && dashboardSections.ContainsKey(statusPanel) && tutorialOverlay == null
                && !appSettings.ContainsKey(dashboardSections[statusPanel].Key))
            {
                statusAutoExpandedForWarning = true;
                SetDashboardSectionExpanded(statusPanel, true, false);
            }
            UpdateDashboardStatusSummary();
        }

        private void OnTimerTick()
        {
            if (isExplicitExit || Disposing || IsDisposed || uiInteractionPaused || spanInProgress) return;
            bool savedDisplayDisconnected = false;
            MonitorSelection.Plan currentDisplayPlan = null;
            List<MonitorSelection.Display> currentDisplays = ReadDisplays();
            RemoteDesktop.State session = RemoteDesktop.Read();
            bool changedSession = session != remoteState;
            if (changedSession)
            {
                InvalidateRemoteSpan();
                remoteState = session;
                UpdatePartialControls();
            }
            if (remoteSpan != null && !MonitorSelection.SameDisplays(remoteSpan.Displays, currentDisplays))
                InvalidateRemoteSpan();
            RefreshDisplayControls(currentDisplays, changedSession);
            bool local = session == RemoteDesktop.State.Local;
            Color displayStatusColor = cText;
            if (!local)
            {
                lblDisplayInfo.Text = spanVerificationTimer != null ? CheckingSpan : remoteSpan != null
                    ? Loc.T("Remote Desktop span active. Use Restore Window when done.")
                    : session == RemoteDesktop.State.Active
                        ? Loc.T("Remote Desktop: choose two displays with Span WoW Now.")
                        : Loc.T("Waiting for an active Remote Desktop connection.");
            }
            else try
            {
                currentDisplayPlan = GetMonitorPlan(currentDisplays);
            }
            catch (Exception ex)
            {
                lblDisplayInfo.Text = ex.Message;
                displayStatusColor = cYellow;
                savedDisplayDisconnected = HasStableIdentitySettings() && !requiresDisplayIdentityConfirmation
                    && MonitorSelection.InspectSavedDisplays(appSettings, currentDisplays) == MonitorSelection.SavedDisplayState.Disconnected;
            }

            lblDisplayInfo.ForeColor = displayStatusColor;
            RefreshColorStatus(currentDisplays, currentDisplayPlan);

            bool anyWoWProcess;
            Process proc = GetWoWProcess(out anyWoWProcess);
            if (proc == null)
                UpdateControllerAimControl(local, null, currentDisplayPlan, false, clientRunning: false);
            if (layoutNoticeProcessId != 0 && (!anyWoWProcess || (proc != null && proc.Id != layoutNoticeProcessId)))
                SetLayoutNotice(0, "");
            RefreshSetupInstruction();
            if (monitorTimer != null) monitorTimer.Interval = proc == null && !anyWoWProcess ? 5000 : 2000;

            if (proc != null)
            {
                if (remoteSpan != null && remoteSpan.ProcessId == proc.Id && GetWoWWindowHandle(proc) != remoteSpan.Handle)
                    InvalidateRemoteSpan();
                AddonStatus status = TestOffhandAddonStatus(proc);
                ObserveWindowCoverage(proc, status, local, currentDisplays);
                UpdateClientStatus(status, true);
                RememberWowDirectory(status.WowDir);
                bridgeAttemptedWhileStopped = false;
                string addonDiagnostic = proc.Id + "|" + status.Installed + "|" + status.Reason;
                if (!string.Equals(lastAddonDiagnostic, addonDiagnostic, StringComparison.Ordinal))
                {
                    lastAddonDiagnostic = addonDiagnostic;
                    AddLog(Loc.T("Addon verification: ") + status.Reason);
                }
                bool windowBoundsMatch = false;
                bool paddedAim = false;
                bool trialOnHold = currentDisplayPlan != null && appSettings.ContainsKey(
                    AutoSpanAttemptPolicy.TrialHoldKey(currentDisplayPlan, currentDisplays));
                IntPtr observedHandle = IntPtr.Zero;
                if (currentDisplayPlan != null)
                {
                    observedHandle = GetWoWWindowHandle(proc);
                    NativeMethods.RECT observedRect = new NativeMethods.RECT();
                    bool hasWindow = observedHandle != IntPtr.Zero && NativeMethods.GetWindowRect(observedHandle, out observedRect);
                    Rectangle aimBounds;
                    if (hasWindow && local && ClassicGraphicsRecovery.IsSupportedClient(status.WowDir, ClassicGraphicsRecovery.ClientScope.Forever)
                        && ForeverControllerAim.TryBounds(currentDisplayPlan, out aimBounds)
                        && observedRect.Left == aimBounds.Left && observedRect.Top == aimBounds.Top
                        && observedRect.Width == aimBounds.Width && observedRect.Height == aimBounds.Height
                        && ForeverControllerAim.Matches(observedHandle, currentDisplayPlan, aimBounds))
                    {
                        paddedAim = aimBounds != currentDisplayPlan.Bounds;
                        currentDisplayPlan.Bounds = aimBounds;
                    }
                    if (hasWindow && local && CoACanvas.Applies(clientSelection.Current.WrathWindow, currentDisplayPlan))
                    {
                        var actual = new Rectangle(observedRect.Left, observedRect.Top, observedRect.Width, observedRect.Height);
                        // Recognize padding after a Companion restart only when the
                        // window still clips to the selected visible rectangles.
                        if (CoACanvas.HasPaddedBounds(currentDisplayPlan.Bounds, actual)
                            && SpanClipRegion.Matches(observedHandle, currentDisplayPlan, actual))
                            currentDisplayPlan.Bounds = actual;
                    }
                    if (hasWindow
                        && observedRect.Left == currentDisplayPlan.Bounds.Left
                        && observedRect.Top == currentDisplayPlan.Bounds.Top
                        && observedRect.Width == currentDisplayPlan.Bounds.Width
                        && observedRect.Height == currentDisplayPlan.Bounds.Height)
                    {
                        windowBoundsMatch = true;
                        bool wantsAim = ForeverControllerAim.Applies(appSettings, local, status.WowDir, currentDisplayPlan);
                        bool matchesAim = wantsAim == paddedAim || (wantsAim && ForeverControllerAim.TryBounds(currentDisplayPlan, out aimBounds) && aimBounds == currentDisplayPlan.Bounds);
                        if (matchesAim && !trialOnHold && !spannedPids.Contains(proc.Id) && !restoredPids.Contains(proc.Id))
                        {
                            spannedPids.Add(proc.Id);
                            clientSelection.Pin();
                            AddLog(Loc.T("Detected an existing WoW span and resumed display-loss protection for this client."));
                        }
                    }
                }
                UpdateControllerAimControl(local, status.WowDir, currentDisplayPlan, paddedAim, clientRunning: true);
                // Addon managers and local deployments replace the generated
                // bridge with the packaged placeholder. Repair only the layout
                // already applied to this window. Two plans can share bounds.
                bool selectedLayoutApplied = false;
                if (status.Installed && windowBoundsMatch && !restoredPids.Contains(proc.Id) && !trialOnHold)
                {
                    string layoutKey = CompanionTopologyBridge.LayoutKey(currentDisplayPlan, currentDisplays);
                    var bridge = CompanionTopologyBridge.Inspect(status.WowDir, currentDisplayPlan, currentDisplays);
                    AppliedTopology applied;
                    bool knownWindow = appliedTopologies.TryGetValue(proc.Id, out applied) && applied.Handle == observedHandle;

                    if (CompanionTopologyBridge.CanConfirmLayout(knownWindow ? applied.LayoutKey : null, layoutKey, bridge))
                    {
                        // On Companion restart, the existing generated bridge can
                        // attest to the exact layout. A placeholder cannot.
                        if (!knownWindow)
                            appliedTopologies[proc.Id] = new AppliedTopology { Handle = observedHandle, LayoutKey = layoutKey };
                        selectedLayoutApplied = bridge == CompanionTopologyBridge.BridgeMatch.Current;
                        if (!selectedLayoutApplied && spanVerificationTimer == null)
                        {
                            string topologyMessage;
                            selectedLayoutApplied = CompanionTopologyBridge.TryWrite(status.WowDir, currentDisplayPlan,
                                currentDisplays, out topologyMessage);
                            if (selectedLayoutApplied)
                            {
                                lastTopologyRepairFailure = null;
                                AddLog(Loc.T("Repaired the applied display layout. Use /reload once in WoW."));
                            }
                            else if (!string.Equals(lastTopologyRepairFailure, topologyMessage, StringComparison.Ordinal))
                            {
                                lastTopologyRepairFailure = topologyMessage;
                                AddLog(topologyMessage);
                            }
                        }
                    }
                }
                if (local && selectedLayoutApplied)
                    coaWindow.Observe(proc, clientSelection.Current, status.WowDir, currentDisplayPlan, null,
                        coaDisplayAction != null && coaDisplayAction.Owner.SameWindow(clientSelection.Current));
                else if (local && coaDisplayAction != null && coaDisplayAction.Owner.SameWindow(clientSelection.Current)
                    && coaDisplayAction.RestoredBounds.HasValue && restoredPids.Contains(proc.Id))
                    coaWindow.Observe(proc, clientSelection.Current, status.WowDir, coaDisplayAction.Plan, coaDisplayAction.RestoredBounds, true);
                else coaWindow.Clear();
                if (currentDisplayPlan != null)
                    lblDisplayInfo.Text = spanVerificationTimer != null ? CheckingSpan
                        : DescribeDashboardLayout(currentDisplayPlan, selectedLayoutApplied, restored: restoredPids.Contains(proc.Id));

                if (local) TryRecoverClassicSpan(proc, status, currentDisplayPlan, currentDisplays);

                bool missingOnThisPoll = isMonitoring && savedDisplayDisconnected && spannedPids.Contains(proc.Id) && !restoredPids.Contains(proc.Id);
                if (missingMonitor.Settled(clientSelection.Current, missingOnThisPoll ? currentDisplays : null)
                    && (!retryAfter.ContainsKey(proc.Id) || DateTime.Now >= retryAfter[proc.Id]))
                {
                    retryAfter[proc.Id] = DateTime.Now.AddSeconds(10);
                    AddLog(Loc.T("A saved display disconnected while WoW was spanned. Restoring WoW to the surviving Mainhand display..."));
                    if (InvokeRestoreWindow(false, true))
                        AddLog(Loc.T("Missing-monitor recovery filled the surviving Mainhand display. Reconnect the workspace display before spanning again."));
                }

                if (local && !GraphicsRecoveryTestBuild && AutoSpanAttemptPolicy.ShouldAttempt(isMonitoring, chkAutoSpan.Checked,
                    status.Installed, currentDisplayPlan != null,
                    spannedPids.Contains(proc.Id), restoredPids.Contains(proc.Id),
                    failedAutoSpanPids.Contains(proc.Id)))
                {
                    if (!retryAfter.ContainsKey(proc.Id) || DateTime.Now >= retryAfter[proc.Id])
                    {
                        if (!launchTimes.ContainsKey(proc.Id)) launchTimes[proc.Id] = DateTime.Now;
                        string savedDelay;
                        appSettings.TryGetValue("DelaySpan", out savedDelay);
                        double spanDelay = (double)CompanionTiming.AutoSpanDelay(clientSelection.Current.ProcessName, savedDelay);
                        if ((DateTime.Now - launchTimes[proc.Id]).TotalSeconds < spanDelay)
                        {
                            retryAfter[proc.Id] = DateTime.Now.AddSeconds(1);
                            proc.Dispose();
                            return;
                        }
                        if (clientSelection.PendingForever)
                        {
                            var expected = clientSelection.Current;
                            bool any;
                            RefreshClientSelection(out any);
                            if (!clientSelection.PendingForever || !expected.SameWindow(clientSelection.Current))
                            {
                                proc.Dispose();
                                return;
                            }
                        }
                        AddLog(string.Format(Loc.T("New WoW launch detected (PID: {0}). Preparing auto-span..."), proc.Id));
                        retryAfter[proc.Id] = DateTime.Now.AddSeconds(10);
                        if (!InvokeSpanWindow(false))
                        {
                            failedAutoSpanPids.Add(proc.Id);
                            AddLog(Loc.T("Automatic spanning is paused for this WoW launch. Use Span WoW Now when ready."));
                        }
                    }
                }
            }
            else
            {
                windowCoverage.Update(null, null, 0);
                coaWindow.Clear();
                UpdateClientStatus(null, anyWoWProcess);
                if (currentDisplayPlan != null)
                    lblDisplayInfo.Text = DescribeDashboardLayout(currentDisplayPlan, false, false);
                lastAddonDiagnostic = null;
                // The game window can disappear before the process finishes
                // flushing SavedVariables. Never read or replace the recovery
                // snapshot until every recognized WoW process has exited.
                if (!anyWoWProcess) RefreshForeverStateWhileStopped();
            }

            if (proc != null) proc.Dispose();

        }

        private void ObserveWindowCoverage(Process process, AddonStatus status, bool local,
            IList<MonitorSelection.Display> displays)
        {
            string geometry = null;
            if (local && isMonitoring && status.Installed && !string.IsNullOrEmpty(status.WowDir))
            {
                // Clients using the same addon folder also read the same Lua file.
                // A selection in Companion cannot identify which one is reloading.
                bool uniqueInstall = true;
                foreach (var other in knownClients)
                {
                    if (other.Pid == process.Id) continue;
                    using (var candidate = OpenLiveClient(other))
                    {
                        if (candidate == null) continue;
                        string otherPath = ProcessPathResolver.Get(candidate);
                        if (string.IsNullOrEmpty(otherPath)
                            || string.Equals(Path.GetDirectoryName(otherPath), status.WowDir, StringComparison.OrdinalIgnoreCase))
                        {
                            uniqueInstall = false;
                            break;
                        }
                    }
                }
                if (uniqueInstall) geometry = WindowCoverageBridge.ReadGeometry(GetWoWWindowHandle(process), displays);
            }
            long now = (long)(DateTime.UtcNow - new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc)).TotalSeconds;
            windowCoverage.Update(status.WowDir, geometry, now);
        }

        private List<WoWClientWindow> DiscoverClients(out int processCount, out List<WoWClientWindow> processes)
        {
            processCount = 0;
            var observed = new List<WoWClientWindow>();
            bool complete = true;
            var clients = new List<WoWClientWindow>();
            foreach (string processName in WoWClientWindow.ProcessNames)
            {
                Process[] candidates;
                try { candidates = Process.GetProcessesByName(processName); }
                catch (System.ComponentModel.Win32Exception) { complete = false; continue; }
                foreach (Process candidate in candidates)
                {
                    using (candidate)
                    {
                        try
                        {
                            if (candidate.SessionId != currentSessionId) continue;
                            // A process without a window still owns its SavedVariables.
                            processCount++;
                            long started = candidate.StartTime.ToUniversalTime().Ticks;
                            var previous = knownClients.Find(c => c.Pid == candidate.Id && c.StartedUtcTicks == started);
                            bool? wrathWindow = previous == null ? null : previous.WrathWindowMatch;
                            if (!wrathWindow.HasValue)
                                wrathWindow = WoWClientWindow.MatchWrathWindow(processName,
                                    processName == "Wow" ? ProcessPathResolver.Get(candidate) : null);
                            IntPtr handle = NativeMethods.GameWindowHandle(candidate, wrathWindow == true);
                            if (handle == IntPtr.Zero)
                            {
                                observed.Add(new WoWClientWindow(candidate.Id, started, handle, "", candidate.ProcessName, wrathWindow));
                                continue;
                            }
                            var client = new WoWClientWindow(candidate.Id, started,
                                handle, handle == candidate.MainWindowHandle ? candidate.MainWindowTitle : candidate.ProcessName,
                                candidate.ProcessName, wrathWindow);
                            if (IsLiveClient(candidate, client)) { clients.Add(client); observed.Add(client); }
                            else complete = false;
                        }
                        catch (InvalidOperationException) { complete = false; } // exited during enumeration
                        catch (System.ComponentModel.Win32Exception) { complete = false; } // unavailable to this user
                    }
                }
            }
            processes = complete ? observed : null;
            clients.Sort(delegate(WoWClientWindow a, WoWClientWindow b) {
                int order = a.StartedUtcTicks.CompareTo(b.StartedUtcTicks);
                return order != 0 ? order : a.Pid.CompareTo(b.Pid);
            });
            return clients;
        }

        private static bool IsLiveClient(Process process, WoWClientWindow client)
        {
            if (client == null || process == null || process.Id != client.Pid) return false;
            try
            {
                if (process.HasExited || process.StartTime.ToUniversalTime().Ticks != client.StartedUtcTicks) return false;
                process.Refresh();
                uint owner;
                return client.Handle != IntPtr.Zero && NativeMethods.GameWindowHandle(process, client.WrathWindow) == client.Handle &&
                    NativeMethods.GetWindowThreadProcessId(client.Handle, out owner) != 0 && owner == client.Pid;
            }
            catch (InvalidOperationException) { return false; }
            catch (System.ComponentModel.Win32Exception) { return false; }
        }

        private List<WoWClientWindow> RefreshClientSelection(out bool anyRecognizedProcess)
        {
            int processCount;
            List<WoWClientWindow> processes;
            var clients = DiscoverClients(out processCount, out processes);
            anyRecognizedProcess = processCount > 0 || processes == null;
            var selected = clientSelection.Resolve(clients, anyRecognizedProcess);
            bool watching = clientSelection.WatchingForever;
            bool pickerOnly = chkAutoSpan != null && !chkAutoSpan.Checked;
            if (clientSelection.FollowForeverRelaunch(processes,
                isMonitoring && chkAutoSpan != null && RemoteDesktop.Read() == RemoteDesktop.State.Local,
                selected != null && spannedPids.Contains(selected.Pid) && !restoredPids.Contains(selected.Pid), pickerOnly))
            {
                if (!pickerOnly) AddLog(Loc.T("Verified a new launch of the same Forever installation. Waiting for the auto-span delay."));
            }
            else if (!watching && clientSelection.WatchingForever)
                AddLog(Loc.T("Tracking the selected Forever window for a possible restart."));
            else if (watching && !clientSelection.WatchingForever && anyRecognizedProcess && clientSelection.Current == null)
                AddLog(Loc.T("Could not verify a unique Forever restart. Choose the WoW client before spanning."));
            selected = clientSelection.Current;
            // All of these caches belong to one particular process AND window. A recycled PID
            // must not inherit a previous client's original bounds or a pending auto-span.
            foreach (var previous in knownClients)
            {
                if (clients.Exists(previous.SameWindow)) continue;
                int pid = previous.Pid;
                if (remoteSpan != null && remoteSpan.ProcessId == pid) InvalidateRemoteSpan();
                spannedPids.Remove(pid);
                appliedTopologies.Remove(pid);
                restoredPids.Remove(pid);
                failedAutoSpanPids.Remove(pid);
                originalWindows.Remove(pid);
                classicRecovery.Remove(pid);
                launchTimes.Remove(pid);
                retryAfter.Remove(pid);
                if (layoutNoticeProcessId == pid) SetLayoutNotice(0, "");
            }
            selected = RecoverCoASelection(clients, selected);
            if (selected == null)
            {
                selected = clientSelection.FollowCoARelaunch(clients, processCount);
                if (selected != null) AddLog(Loc.T("Detected a new launch of the restored CoA client: ") + selected + ".");
            }
            knownClients = clients;
            RefreshClientPicker(clients, selected, anyRecognizedProcess);
            return clients;
        }

        private void SelectClient(WoWClientWindow choice)
        {
            bool any;
            var clients = RefreshClientSelection(out any);
            var prior = clientSelection.Current;
            if (prior != null && !prior.SameWindow(choice) && spannedPids.Contains(prior.Pid))
            {
                string message = Loc.T("Click Restore Window before selecting another WoW client.");
                SetLayoutNotice(prior.Pid, message);
                AddLog(message);
                return;
            }
            if (choice == null && prior == null)
            {
                RefreshClientPicker(clients, null, any);
                return;
            }
            var live = choice == null ? null : clients.Find(choice.SameWindow);
            if (choice != null && live == null)
            {
                AddLog(Loc.T("The chosen WoW window has closed or changed. Select a running client again."));
                if (coaDisplayAction != null && !coaDisplayAction.Owner.SameWindow(clientSelection.Current)) coaDisplayAction = null;
                RefreshClientPicker(clients, clientSelection.Current, any);
                return;
            }
            if (coaDisplayAction != null && !coaDisplayAction.Owner.SameWindow(live)) coaDisplayAction = null;
            clientSelection.Select(live);
            RefreshClientPicker(clients, live, any);
            if (live != null) AddLog(Loc.T("Selected WoW client: ") + live + ".");
            if (prior != null && !prior.SameWindow(live))
            {
                launchTimes.Remove(prior.Pid);
                SetLayoutNotice(0, "");
            }
        }

        private Process GetWoWProcess(out bool anyRecognizedProcess, bool requireSingleWindow = false)
        {
            var clients = RefreshClientSelection(out anyRecognizedProcess);
            if (requireSingleWindow && clients.Count != 1) return null;
            return OpenLiveClient(clientSelection.Current);
        }

        // The caller owns the returned process. A delayed operation may only reopen the window
        // it originally observed, even if discovery now lists another WoW instance first.
        internal static Process OpenLiveClient(WoWClientWindow selected)
        {
            if (selected == null) return null;
            Process process;
            try { process = Process.GetProcessById(selected.Pid); }
            catch (ArgumentException) { return null; }
            if (IsLiveClient(process, selected)) return process;
            process.Dispose();
            return null;
        }

        private Process GetWoWProcess()
        {
            bool anyRecognizedProcess;
            return GetWoWProcess(out anyRecognizedProcess);
        }

        private bool IsAnyWoWProcessRunning()
        {
            bool anyRecognizedProcess;
            Process process = GetWoWProcess(out anyRecognizedProcess);
            if (process != null) process.Dispose();
            return anyRecognizedProcess;
        }

        private AddonStatus TestOffhandAddonStatus(Process proc)
        {
            AddonStatus result = new AddonStatus { Installed = false, Reason = Loc.T("Select a running WoW client."),
                SetupHint = Loc.T("See the Activity Log for the addon check details.") };
            if (proc == null) return result;

            try
            {
                string processPathDiagnostic;
                string mainModule = ProcessPathResolver.Get(proc, out processPathDiagnostic);
                if (string.IsNullOrEmpty(mainModule))
                {
                    result.SetupHint = Loc.T("Restart WoW and Companion. On Wine, use the same prefix for both.");
                    result.Reason = Loc.T("Client path unavailable. Under Wine, start the Companion in WoW's WINEPREFIX.")
                        + (string.IsNullOrWhiteSpace(processPathDiagnostic)
                            ? "" : " " + processPathDiagnostic);
                    return result;
                }
                result.WowDir = Path.GetDirectoryName(mainModule);
                if (string.IsNullOrEmpty(result.WowDir))
                {
                    result.Reason = Loc.T("Client path unavailable.");
                    return result;
                }

                AddonInstallCheck install = AddonInstallation.Inspect(result.WowDir);
                result.Installed = install.Installed;
                result.Reason = install.Reason;
                result.ReleaseTag = install.ReleaseTag;
                result.Version = install.Version;
                result.SetupHint = install.SetupHint;
            }
            catch (Exception ex)
            {
                result.Reason = Loc.T("Cannot verify the addon installation for this client. ")
                    + ex.GetType().Name + ": " + ex.Message;
            }

            return result;
        }

        private IntPtr GetWoWWindowHandle(Process proc)
        {
            var target = clientSelection.Current;
            return IsLiveClient(proc, target) ? target.Handle : IntPtr.Zero;
        }

        private static string RecoveryPlanKey(MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays)
        {
            if (plan == null || displays == null) return null;
            var keys = new List<string>();
            foreach (var display in displays)
                keys.Add(display.DeviceName + "|" + display.StableId + "|" + display.Bounds.ToString());
            keys.Sort(StringComparer.Ordinal);
            return plan.MainhandBounds.ToString() + "|" + plan.WorkspaceBounds.ToString() + "|"
                + plan.SplitSingle + "|" + string.Join(";", keys.ToArray());
        }

        private static ClassicGraphicsRecovery.Observation ReadRecoveryObservation(IntPtr handle)
        {
            NativeMethods.RECT bounds;
            return NativeMethods.GetWindowRect(handle, out bounds) ? ReadRecoveryObservation(handle, bounds) : null;
        }

        private static ClassicGraphicsRecovery.Observation ReadRecoveryObservation(IntPtr handle, NativeMethods.RECT bounds)
        {
            NativeMethods.RECT client, box;
            if (!NativeMethods.GetClientRect(handle, out client)) return null;
            var result = new ClassicGraphicsRecovery.Observation {
                Handle = handle, Bounds = new Rectangle(bounds.Left, bounds.Top, bounds.Width, bounds.Height),
                Client = new Size(client.Width, client.Height), Style = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE),
                Usable = !NativeMethods.IsHungAppWindow(handle) && !NativeMethods.IsIconic(handle) && !NativeMethods.IsZoomed(handle)
            };
            IntPtr region = NativeMethods.CreateRectRgn(0, 0, 0, 0);
            if (region == IntPtr.Zero) return null;
            try {
                if (NativeMethods.GetWindowRgn(handle, region) > 0 && NativeMethods.GetRgnBox(region, out box) > 0)
                    result.Region = new Rectangle(box.Left, box.Top, box.Width, box.Height);
            } finally { NativeMethods.DeleteObject(region); }
            return result;
        }

        private void TryRecoverClassicSpan(Process process, AddonStatus status, MonitorSelection.Plan plan,
            IList<MonitorSelection.Display> displays)
        {
            if (!GraphicsRecoveryEnabled) return;
            ClassicGraphicsRecovery recovery;
            if (!classicRecovery.TryGetValue(process.Id, out recovery) || recovery.Spent) return;
            if (!isMonitoring || !status.Installed || clientSelection.Current.WrathWindow || !(recovery.RestoreToMainhand
                ? ClassicGraphicsRecovery.IsSupportedClient(status.WowDir, ClassicGraphicsRecovery.ClientScope.Forever)
                : IsRecoveryClient(status.WowDir, clientSelection.Current.WrathWindow))
                || restoredPids.Contains(process.Id) || !spannedPids.Contains(process.Id) || plan == null)
            { classicRecovery.Remove(process.Id); return; }
            if (spanVerificationTimer != null) return;
            try {
                var observed = ReadRecoveryObservation(GetWoWWindowHandle(process));
                bool wasConfirmed = recovery.Confirmed;
                bool wasRearming = recovery.Rearming;
                bool shouldRecover = recovery.Observe(observed, RecoveryPlanKey(plan, displays), DateTime.UtcNow, isMonitoring);
                if (!wasConfirmed && recovery.Confirmed)
                    AddLog(RecoveryScope + Loc.T(" span verified stable. Graphics-reset recovery is armed. Restore Window or Pause background monitoring in the tray menu cancels it."));
                if (wasRearming && !recovery.Rearming && !recovery.Spent)
                    AddLog(RecoveryScope + Loc.T(" recovery re-armed after verified stability and cooldown. Limit: 3 automatic recoveries per 5 minutes."));
                if (!shouldRecover)
                {
                    if (!wasConfirmed && recovery.Spent)
                        AddLog(RecoveryScope + Loc.T(" initial span did not remain valid. Recovery was not armed. Use Restore Window and retain the diagnostic capture."));
                    else if (recovery.Spent && (recovery.StopReason == "attempt limit" || recovery.StopReason == "stability check failed"))
                    {
                        AddLog(RecoveryScope + Loc.T(" automatic recovery paused: ") + recovery.StopReason + Loc.T(". Use Span WoW Now or Restore Window; no automatic retry will run."));
                        trayIcon.ShowBalloonTip(5000, Loc.T("Offhand recovery paused"),
                            Loc.T("Repeated resets or unstable graphics stopped automatic recovery. Use Span WoW Now or Restore Window."), ToolTipIcon.Info);
                    }
                    return;
                }
                if (recovery.RestoreToMainhand)
                {
                    recovery.Spent = true;
                    if (InvokeRestoreWindow(false, false, recovery))
                        SetLayoutNotice(process.Id, Loc.T("WoW reset the span. Your window is back on Mainhand. Click Span WoW Now when ready."));
                    return;
                }
                AddLog(RecoveryScope + Loc.T(" graphics reset detected: pre-span client size with stale span clipping. Attempting one recovery."));
                bool succeeded = InvokeSpanWindow(false, true);
                recovery.CompleteAttempt(succeeded, DateTime.UtcNow);
                if (succeeded)
                    AddLog(RecoveryScope + Loc.T(" graphics recovery requested. Verifying stability and waiting 10 seconds before re-arming."));
                else AddLog(RecoveryScope + Loc.T(" graphics recovery stopped. Use Span WoW Now or Restore Window; no automatic retry will run."));
            } catch (Exception ex) {
                recovery.Spent = true;
                AddLog(RecoveryScope + Loc.T(" graphics observation stopped: ") + ex.Message);
            }
        }

        private bool InvokeRestoreWindow(bool manual)
        {
            // A user-requested restore should return to the exact bordered bounds
            // captured before the first span. Forcing the complete Mainhand work
            // area creates an avoidable second renderer resize when WoW reapplies
            // its saved windowed client size, and can trigger D3D12 device recovery.
            return InvokeRestoreWindow(manual, false);
        }

        private bool InvokeRestoreWindow(bool manual, bool fillConnectedMainhand, ClassicGraphicsRecovery stranded = null)
        {
            if (spanInProgress && !isExplicitExit) return false;
            StopSpanVerification();
            Process proc = null;
            try
            {
                RemoteSpan activeRemoteSpan = remoteSpan;
                proc = manual ? GetWoWProcess() : OpenLiveClient(clientSelection.Current);
                if (proc == null) throw new InvalidOperationException(Loc.T("Select a running WoW client in the Companion before restoring its window."));
                classicRecovery.Remove(proc.Id);
                coaWindow.Clear();
                IntPtr handle = GetWoWWindowHandle(proc);
                if (handle == IntPtr.Zero) throw new Exception(Loc.T("WoW window is not ready."));
                if (activeRemoteSpan != null && (proc.Id != activeRemoteSpan.ProcessId || handle != activeRemoteSpan.Handle || proc.SessionId != currentSessionId))
                {
                    InvalidateRemoteSpan();
                    throw new InvalidOperationException(Loc.T("The original Remote Desktop WoW window changed. Retry Restore Window for the current window."));
                }

                int oldStyle = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE);
                WindowSnapshot snapshot;
                bool known = originalWindows.TryGetValue(proc.Id, out snapshot) && snapshot.Handle == handle;
                int newStyle = (known ? snapshot.Style : oldStyle) | NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME;
                Rectangle desired;
                Rectangle workArea;
                bool originalBorderless = false;
                if (fillConnectedMainhand)
                {
                    var connected = ReadDisplays();
                    if (RemoteDesktop.Read() != RemoteDesktop.State.Local || !HasStableIdentitySettings()
                        || MonitorSelection.InspectSavedDisplays(appSettings, connected) != MonitorSelection.SavedDisplayState.Disconnected
                        || !missingMonitor.Settled(clientSelection.Current, connected)) return false;
                    string mainhandIdentity, mainhandDevice;
                    appSettings.TryGetValue("MainhandIdentity", out mainhandIdentity);
                    appSettings.TryGetValue("MainhandDevice", out mainhandDevice);
                    MonitorSelection.Display recoveryDisplay = MonitorSelection.RecoveryDisplay(
                        HasStableIdentitySettings() ? mainhandIdentity : null,
                        HasStableIdentitySettings() ? mainhandDevice : null, connected);
                    if (recoveryDisplay == null) throw new Exception(Loc.T("Windows reports no surviving display for recovery."));
                    workArea = recoveryDisplay.WorkArea.Width > 0 && recoveryDisplay.WorkArea.Height > 0
                        ? recoveryDisplay.WorkArea : recoveryDisplay.Bounds;
                    desired = workArea;
                }
                else if (stranded != null)
                {
                    var displays = ReadDisplays();
                    var plan = MonitorSelection.CreatePlan(appSettings, displays);
                    if (!known || plan == null || !isMonitoring || activeRemoteSpan != null
                        || RemoteDesktop.Read() != RemoteDesktop.State.Local
                        || !stranded.Owns(handle, RecoveryPlanKey(plan, displays))
                        || !NativeMethods.IsWindowVisible(handle)
                        || !stranded.MatchesStrandedReset(ReadRecoveryObservation(handle))
                        || !SpanClipRegion.Matches(handle, plan, stranded.Span)) return false;
                    var mainhand = displays[plan.MainhandIndex];
                    workArea = mainhand.WorkArea.IsEmpty ? mainhand.Bounds : mainhand.WorkArea;
                    desired = snapshot.Bounds;
                }
                else
                {
                    desired = known ? snapshot.Bounds : new Rectangle(Screen.PrimaryScreen.WorkingArea.Location, new Size(1920, 1080));
                    var screen = Screen.FromRectangle(desired);
                    originalBorderless = known && (manual || recoveringCoADisplay) && activeRemoteSpan == null
                        && clientSelection.Current.WrathWindow
                        && snapshot.IsBorderlessOn(screen);
                    workArea = originalBorderless ? screen.Bounds : screen.WorkingArea;
                    if (originalBorderless) newStyle = snapshot.Style;
                }
                Rectangle target = RestoreGeometry.Fit(desired, workArea);
                
                if (GetWoWWindowHandle(proc) != handle)
                    throw new InvalidOperationException(Loc.T("The selected WoW window changed before it could be restored."));
                if (known && (manual || recoveringCoADisplay || stranded != null) && activeRemoteSpan == null && !fillConnectedMainhand
                    && RemoteDesktop.Read() == RemoteDesktop.State.Local)
                {
                    uint restoreOwner;
                    uint restoreThread = NativeMethods.GetWindowThreadProcessId(handle, out restoreOwner);
                    List<MonitorSelection.Display> displays = TryReadRestoreDisplays();
                    if (WindowRestore.Apply(handle, target, newStyle, null, NativeMethods.ReadWindowDpi, () =>
                        {
                            uint currentOwner;
                            return displays != null && restoreThread != 0 && restoreOwner == proc.Id
                                && RemoteDesktop.Read() == RemoteDesktop.State.Local
                                && MonitorSelection.SameDisplays(displays, TryReadRestoreDisplays())
                                && GetWoWWindowHandle(proc) == handle
                                && NativeMethods.GetWindowThreadProcessId(handle, out currentOwner) == restoreThread
                                && currentOwner == restoreOwner;
                        }))
                        AddLog(Loc.T("Exact window restore verified after the window DPI settled: ") + target + ".");
                }
                else
                    WindowRestore.Apply(handle, target, newStyle);
                SetTaskbarFullscreen(handle, originalBorderless);
                if (remoteSpan != null && remoteSpan.ProcessId == proc.Id) InvalidateRemoteSpan();
                
                spannedPids.Remove(proc.Id);
                bool manualLocalRestore = manual && !fillConnectedMainhand && activeRemoteSpan == null;
                clientSelection.OnWindowRestored(manualLocalRestore);
                appliedTopologies.Remove(proc.Id);
                restoredPids.Add(proc.Id);
                if (manualLocalRestore)
                    standardRestoreOwner = clientSelection.Current;
                if ((manual || recoveringCoADisplay) && !fillConnectedMainhand && activeRemoteSpan == null)
                    clientSelection.WatchCoARelaunch();
                if (layoutNoticeProcessId == proc.Id && !layoutNoticeIsFailure) SetLayoutNotice(0, "");
                var coa = coaDisplayAction;
                if (coa != null && coa.Owner.SameWindow(clientSelection.Current) && !fillConnectedMainhand && activeRemoteSpan == null)
                {
                    coa.RestoredBounds = target;
                    if (!recoveringCoADisplay) coa.Consumed = false;
                    coaWindow.Observe(proc, clientSelection.Current, coa.Root, coa.Plan, target, true);
                }
                if (originalBorderless) SetLayoutNotice(proc.Id, Loc.T("Window restored. Type /reload in WoW to return the HUD to one display."));
                if (manual && !NativeMethods.SetForegroundWindow(handle))
                    AddLog(Loc.T("WoW was restored, but Windows did not return keyboard focus automatically. Click the WoW window once to activate it."));
                AddLog(fillConnectedMainhand
                    ? Loc.T("Restored WoW across the selected or surviving Mainhand display. Auto-span paused until Span Now. On Forever, click Use Modern if Offhand prompts.")
                    : Loc.T("Restored WoW window. Auto-span paused for this client until Span Now or a new WoW launch."));
                return true;
            }
            catch (Exception ex)
            {
                AddLog(ex.Message);
                if (manual) MessageBox.Show(ex.Message, "Offhand", MessageBoxButtons.OK, MessageBoxIcon.Information);
                return false;
            }
            finally
            {
                if (proc != null) proc.Dispose();
            }
        }

        private bool InvokeSpanWindow(bool manual)
        {
            return InvokeSpanWindow(manual, false);
        }

        private static string CheckingSpan { get { return Loc.T("Checking whether WoW keeps the span…"); } }
        private int standardDisplayModeGeneration;
        private WoWClientWindow standardRestoreOwner;

        private void StopSpanVerification()
        {
            if (spanVerificationTimer == null) return;
            spanVerificationTimer.Dispose();
            spanVerificationTimer = null;
            pendingSpanRollback.Dispose();
            pendingSpanRollback = null;
            if (!IsDisposed && lblLayoutNotice.Text == CheckingSpan) SetLayoutNotice(0, "");
        }

        private void WatchSpan(WoWClientWindow client, MonitorSelection.Plan plan,
            IList<MonitorSelection.Display> displays, Size restoredClient, SpanRollback rollback,
            RemoteDesktop.State session, bool standardRespan, bool canRestore, Action confirmed)
        {
            // WoW can reapply its windowed size after SetWindowPos succeeds.
            // Keep the pre-span window and topology available until WoW settles.
            int processId = client.Pid;
            IntPtr handle = client.Handle;
            int generation = displaySelectionGeneration;
            int modeGeneration = standardDisplayModeGeneration;
            IntPtr foreground = NativeMethods.GetForegroundWindow();
            uint foregroundOwner;
            NativeMethods.GetWindowThreadProcessId(foreground, out foregroundOwner);
            canRestore = standardRespan && canRestore && (foregroundOwner == processId || foregroundOwner == currentProcessId);
            string colorModes = canRestore ? StandardRespanCheck.SelectedColorModes(plan, displays) : null;
            canRestore = canRestore && colorModes != null;
            var elapsed = Stopwatch.StartNew();
            var stability = new SpanStability();
            spanVerificationTimer = new Timer { Interval = 250 };
            pendingSpanRollback = rollback;
            spanVerificationTimer.Tick += (sender, args) =>
            {
                try
                {
                    uint owner;
                    NativeMethods.GetWindowThreadProcessId(handle, out owner);
                    if (IsDisposed || !client.SameWindow(clientSelection.Current) || owner != processId
                        || generation != displaySelectionGeneration || RemoteDesktop.Read() != session
                        || !spannedPids.Contains(processId))
                    {
                        AddLog(Loc.T("Span verification cancelled because the window, session or display selection changed."));
                        StopSpanVerification();
                        return;
                    }
                    var window = ReadRecoveryObservation(handle);
                    bool visible = NativeMethods.IsWindowVisible(handle);
                    if (NativeMethods.GetForegroundWindow() != foreground || standardDisplayModeGeneration != modeGeneration)
                        canRestore = false;
                    bool clipMatches = visible && SpanClipRegion.Matches(handle, plan, plan.Bounds);
                    bool reset = standardRespan && clipMatches
                        && StandardRespanCheck.MatchesReset(window, handle, plan.Bounds, restoredClient, SpanClipRegion.VisibleBounds(plan));
                    bool stable = stability.Observe(elapsed.ElapsedMilliseconds, visible, window, plan.Bounds, clipMatches);
                    if ((standardRespan || !stable) && StandardRespanCheck.Waiting(reset, canRestore, elapsed.ElapsedMilliseconds)) return;
                    using (Process process = OpenLiveClient(client))
                    {
                        if (process == null || process.Id != processId || GetWoWWindowHandle(process) != handle
                            || !MonitorSelection.SameDisplays(displays, ReadDisplays()))
                        {
                            AddLog(Loc.T("Span verification cancelled because the client or displays changed."));
                            StopSpanVerification();
                            return;
                        }
                    }
                    if (!visible || window == null || !window.Usable)
                    {
                        AddLog(Loc.T("Span check ended without a usable visible window."));
                        StopSpanVerification();
                        ReportSpanFailure(processId, false);
                        return;
                    }
                    if (stable)
                    {
                        rollback.Commit();
                        StopSpanVerification();
                        confirmed();
                        return;
                    }
                    bool restored = false;
                    string outcome = Loc.T("Skipped. The delayed change did not match the captured window reset.");
                    if (reset && (colorModes == null || !canRestore || colorModes != StandardRespanCheck.SelectedColorModes(plan, displays)))
                    {
                        canRestore = false;
                        outcome = Loc.T("Observed only. Automatic restoration requires the previous Restore Window baseline and unchanged focus and display mode.");
                    }
                    if (reset && canRestore)
                    {
                        // Recheck after validating ownership and the selected displays.
                        window = ReadRecoveryObservation(handle);
                        if (!NativeMethods.IsWindowVisible(handle)
                            || !StandardRespanCheck.MatchesReset(window, handle, plan.Bounds, restoredClient, SpanClipRegion.VisibleBounds(plan))
                            || !SpanClipRegion.Matches(handle, plan, plan.Bounds)) return;
                        string failure = rollback.Rollback();
                        if (failure != null) AddLog(failure);
                        restored = rollback.IsRestoredNormalWindow();
                        outcome = failure ?? (restored ? Loc.T("Restored the previous window.") : Loc.T("Previous window restoration could not be verified."));
                        if (restored)
                        {
                            SetTaskbarFullscreen(handle, false);
                            spannedPids.Remove(processId);
                            appliedTopologies.Remove(processId);
                            restoredPids.Add(processId);
                        }
                    }
                    string readback = "Delayed span check after " + elapsed.ElapsedMilliseconds
                        + " ms; pre-span client=" + restoredClient + "; visible=" + visible
                        + "; exact reset=" + reset + ". "
                        + WindowInteropDiagnostics.SpanReadback(plan.Bounds, window.Bounds, 0, window);
                    lastSpanBoundsFailure = WindowInteropDiagnostics.FailedSpan(DateTime.UtcNow, plan, readback, outcome);
                    AddLog(readback + " " + outcome);
                    StopSpanVerification();
                    ReportSpanFailure(processId, restored);
                }
                catch (Exception ex)
                {
                    StopSpanVerification();
                    AddLog(Loc.T("Could not verify the span: ") + ex.Message);
                    ReportSpanFailure(processId, false);
                }
            };
            spanVerificationTimer.Start();
        }

        private void ReportSpanFailure(int processId, bool restored)
        {
            classicRecovery.Remove(processId);
            failedAutoSpanPids.Add(processId);
            string notice = restored
                ? Loc.T("WoW shrank after spanning, so Companion restored your previous window. In WoW, type /reload and wait for it to finish. Then click Span WoW Now again.")
                : Loc.T("Could not verify the span. Check WoW and use Restore Window if needed.");
            if (SpanPreflight.Warn(SpanPreflight.Read()))
                notice = (restored ? Loc.T("Previous window restored. ") : Loc.T("Check WoW and restore the window if needed. ")) + SpanPreflight.LowMemoryAdvice;
            SetLayoutNotice(processId, notice, spanFailed: true);
            AddLog(Loc.T("Span failed. ") + notice);
            uint foregroundOwner;
            NativeMethods.GetWindowThreadProcessId(NativeMethods.GetForegroundWindow(), out foregroundOwner);
            if (!Visible || WindowState == FormWindowState.Minimized || foregroundOwner != currentProcessId)
            {
                trayIcon.ShowBalloonTip(8000, Loc.T("Offhand: Span failed"), notice, ToolTipIcon.Warning);
                AddLog(Loc.T("Requested the Windows span failure notification."));
            }
        }

        private void ReportSpanApplied(int processId, Rectangle bounds, bool manual, bool remote, bool custom)
        {
            if (remote) AddLog(string.Format(Loc.T("Remote Desktop span applied at {0}x{1}. {2} Keep Companion open for Restore Window."), bounds.Width, bounds.Height, ReloadLayoutInstruction));
            else AddLog(GraphicsRecoveryTestBuild
                ? string.Format(RecoveryScope + " span request applied at {0}x{1}; stable-window verification remains separate.", bounds.Width, bounds.Height)
                : string.Format(Loc.T("Spanned {0}x{1}. {2}"), bounds.Width, bounds.Height, ReloadLayoutInstruction));
            if (custom)
                AddLog(Loc.T("Custom window bounds applied. If Offhand Window Setup prompts, choose Use Companion. Use Span WoW Now after a graphics reset."));
            trayIcon.ShowBalloonTip(6000, GraphicsRecoveryTestBuild ? RecoveryScope + Loc.T(" span requested") : Loc.T("Span applied"),
                GraphicsRecoveryTestBuild ? "Wait for stable-span confirmation in the activity log before the VSync test."
                : ReloadLayoutInstruction + (remote ? Loc.T(" Keep Companion open for Restore Window.") : ""), ToolTipIcon.Info);
            if (manual && !GraphicsRecoveryTestBuild) SetLayoutNotice(processId, ReloadLayoutInstruction);
        }

        private void PreparePhysicalSpanSelection(bool manual, List<MonitorSelection.Display> displays)
        {
            if (!manual && (requiresDisplayIdentityConfirmation
                || MonitorSelection.InspectSavedDisplays(appSettings, displays) != MonitorSelection.SavedDisplayState.Available))
                throw new InvalidOperationException(Loc.T("Confirm the current display selection with Span WoW Now before automatic spanning."));
            Dictionary<string, string> originalSelection = null;
            if (manual)
            {
                if (!MonitorSelection.SameDisplays(uiDisplays, displays))
                {
                    RefreshDisplayControls(displays);
                    throw new InvalidOperationException(Loc.T("Windows display arrangement changed. Review the selected displays and Mainhand, then click Span WoW Now again."));
                }
                if (IsCustomSelection() && HasStableIdentitySettings()
                    && MonitorSelection.InspectSavedDisplays(appSettings, displays) != MonitorSelection.SavedDisplayState.Available)
                    throw new InvalidOperationException(MonitorSelection.ReviewCustomMirrorMessage);
                if (!IsCustomSelection())
                {
                    if (!displaySelectionEdited && MonitorSelection.InspectSavedDisplays(appSettings, displays) == MonitorSelection.SavedDisplayState.ReviewMirror)
                        throw new InvalidOperationException(MonitorSelection.ReviewMirrorMessage);
                    string savedIdentities, savedDevices;
                    appSettings.TryGetValue("MonitorIdentities", out savedIdentities);
                    appSettings.TryGetValue("MonitorDevices", out savedDevices);
                    if (!displaySelectionEdited && MonitorSelection.HasDisconnectedSavedDisplay(
                        MonitorSelection.HasSavedIdentitySettings(appSettings) ? savedIdentities : null, savedDevices, displays))
                        throw new InvalidOperationException(Loc.T("A saved display is disconnected or ambiguous. Reconnect it, or explicitly review and change the selected displays before spanning."));
                    originalSelection = appSettings;
                    appSettings = new Dictionary<string, string>(appSettings);
                }
            }

            try
            {
                if (RemoteDesktop.Read() != RemoteDesktop.State.Local)
                    throw new InvalidOperationException(Loc.T("The Windows session changed. Review the displays and click Span WoW Now again."));
                if (originalSelection != null) SaveDisplaySettingsFromControls(false);
                bool committed = ConfirmStableDisplayIdentity(manual);
                if (originalSelection != null && !committed) PreferenceFile.Write(configPath, appSettings);
            }
            catch
            {
                if (originalSelection != null) appSettings = originalSelection;
                throw;
            }
        }

        private void SetSpanConfirmation(bool enabled)
        {
            if (SpanPreflight.Ask(appSettings) == enabled) return;
            string previous;
            bool present = appSettings.TryGetValue(SpanPreflight.Setting, out previous);
            appSettings[SpanPreflight.Setting] = enabled.ToString();
            if (!SaveConfig())
            {
                if (present) appSettings[SpanPreflight.Setting] = previous;
                else appSettings.Remove(SpanPreflight.Setting);
                AddLog(Loc.T("Could not save the span reminder preference. The previous setting still applies."));
                return;
            }
            itemRestoreSpanPrompt.Enabled = !enabled;
            AddLog(enabled ? Loc.T("Span confirmation enabled. Auto-span will wait for a manual confirmation.")
                : Loc.T("Span confirmation disabled. Use Show span confirmation again in the tray menu to restore it."));
        }

        private DialogResult ShowSpanPrompt(SpanTestPrompt prompt)
        {
            if (Visible && WindowState != FormWindowState.Minimized) return prompt.ShowDialog(this);
            prompt.StartPosition = FormStartPosition.CenterScreen;
            prompt.ShowInTaskbar = true;
            return prompt.ShowDialog();
        }

        private void DeferAutomaticSpan(int pid, string reason)
        {
            failedAutoSpanPids.Add(pid);
            string message = reason + Loc.T(" Click Span WoW Now when ready.");
            AddLog(message);
            SetLayoutNotice(pid, message);
            trayIcon.ShowBalloonTip(6000, Loc.T("Offhand: Auto-span paused"), message, ToolTipIcon.Info);
        }

        private bool InvokeSpanWindow(bool manual, bool graphicsRecovery, bool trial = false)
        {
            if (spanVerificationTimer != null || spanInProgress) return false;
            spanInProgress = true;
            Process proc = null;
            SpanRollback rollback = null;
            bool coveragePaused = false;
            MonitorSelection.Plan plan = null;
            string failedBoundsReadback = null;
            DateTime failedBoundsAt = default(DateTime);
            try
            {
                RemoteDesktop.State session = RemoteDesktop.Read();
                bool remote = session == RemoteDesktop.State.Active;
                if (session != RemoteDesktop.State.Local && (!remote || !manual))
                    throw new InvalidOperationException(Loc.T("Remote Desktop spanning requires an active connection and a manual click on Span WoW Now."));
                bool anyWoWProcess;
                proc = manual ? GetWoWProcess(out anyWoWProcess, remote) : OpenLiveClient(clientSelection.Current);
                if (proc == null) throw new InvalidOperationException(remote
                    ? Loc.T("Keep one WoW window open for Remote Desktop and select it in the Companion.")
                    : Loc.T("Select a running WoW client in the Companion before spanning its window."));
                WoWClientWindow confirmedClient = clientSelection.Current;
                int confirmedGeneration = remoteGeneration;
                // Keep a queued launch timer from overriding a cancellation, including X or Escape.
                if (manual) failedAutoSpanPids.Add(proc.Id);
                bool skipNextTime = false;
                var readiness = SpanPreflight.BeforeSpan(appSettings, manual, graphicsRecovery || recoveringCoADisplay);
                if (readiness == SpanPreflight.Readiness.WaitForUser)
                {
                    DeferAutomaticSpan(proc.Id, Loc.T("Log in and follow /offhand guide for first-time setup."));
                    return false;
                }
                if (readiness == SpanPreflight.Readiness.Confirm)
                {
                    using (var ready = new SpanReadyDialog(confirmedClient, trial))
                    {
                        if (ShowSpanPrompt(ready) != DialogResult.OK) return false;
                        skipNextTime = ready.SkipNextTime;
                    }
                    if (isExplicitExit || IsDisposed || !confirmedClient.SameWindow(clientSelection.Current)
                        || !IsLiveClient(proc, confirmedClient) || RemoteDesktop.Read() != session
                        || confirmedGeneration != remoteGeneration)
                        throw new InvalidOperationException(Loc.T("The WoW window or session changed. Review your selection and try again."));
                }
                List<MonitorSelection.Display> displays = ReadDisplays();
                if (remote)
                {
                    plan = ConfirmRemotePlan(displays);
                    if (plan == null) return false;
                }
                else
                {
                    try { PreparePhysicalSpanSelection(manual, displays); }
                    catch (OperationCanceledException ex) { AddLog(ex.Message); return false; }
                    plan = null;
                }

                AddonStatus status = TestOffhandAddonStatus(proc);
                if (!status.Installed) throw new Exception(status.Reason);
                bool recoveryClient = IsRecoveryClient(status.WowDir, confirmedClient.WrathWindow);
                if (GraphicsRecoveryTestBuild && !recoveryClient)
                    throw new Exception("This test candidate spans only " + (RecoveryClientScope == ClassicGraphicsRecovery.ClientScope.Classic ? "Classic Era and Anniversary" : RecoveryScope) + ". Use the matching candidate for this client.");
                if (graphicsRecovery && !recoveryClient)
                    throw new Exception(Loc.T("Automatic recovery is not enabled for this client."));

                IntPtr handle = GetWoWWindowHandle(proc);
                if (handle == IntPtr.Zero) throw new Exception(Loc.T("WoW window is not ready. Retry after it opens."));

                if (!remote) plan = MonitorSelection.CreatePlan(appSettings, displays);
                string trialKey = remote ? null : AutoSpanAttemptPolicy.TrialHoldKey(plan, displays);
                if (!manual && trialKey != null && appSettings.ContainsKey(trialKey))
                    throw new InvalidOperationException(Loc.T("Automatic spanning is paused for this arrangement. Choose Test WoW Span or Span WoW Now to confirm it."));
                bool controllerAim = ForeverControllerAim.Applies(appSettings, !remote, status.WowDir, plan);
                bool paddedCoACanvas = false;
                if (controllerAim)
                {
                    Rectangle aimBounds;
                    if (!ForeverControllerAim.TryBounds(plan, out aimBounds))
                        throw new InvalidOperationException(Loc.T("Gamepad aim alignment exceeds the supported window size for these displays. Turn off Align Gamepad Aim in Setup or in the active workspace profile to use the ordinary span."));
                    plan.Bounds = aimBounds;
                    AddLog(Loc.T("Gamepad aim alignment, physical window bounds ") + aimBounds +
                        Loc.T(". Aim height is 60% from the bottom of Mainhand."));
                }
                if (!remote && CoACanvas.Applies(confirmedClient.WrathWindow, plan))
                {
                    WindowSnapshot originalWindow;
                    NativeMethods.RECT client;
                    Size baseline = Size.Empty;
                    if (originalWindows.TryGetValue(proc.Id, out originalWindow) && originalWindow.Handle == handle)
                        baseline = originalWindow.ClientSize;
                    else if (NativeMethods.GetClientRect(handle, out client))
                        baseline = new Size(client.Width, client.Height);
                    Rectangle visible = plan.Bounds;
                    plan.Bounds = CoACanvas.FitPlan(plan, CoACanvas.Resolution(status.WowDir, baseline));
                    paddedCoACanvas = plan.Bounds != visible;
                    if (paddedCoACanvas)
                        AddLog(string.Format(Loc.T("Wrath canvas {0} × {1}. Visible display bounds {2} × {3}."),
                            plan.Bounds.Width, plan.Bounds.Height, visible.Width, visible.Height));
                }
                string recordedCustom;
                appSettings.TryGetValue(CustomAutoSpan.SettingKey, out recordedCustom);
                string customRefusal = CustomAutoSpan.Refusal(plan.IsCustom, manual, graphicsRecovery, recordedCustom,
                    plan.IsCustom && !manual ? CustomAutoSpan.Fingerprint(plan, displays) : null);
                if (customRefusal != null) throw new InvalidOperationException(customRefusal);
                if (graphicsRecovery)
                {
                    ClassicGraphicsRecovery expected;
                    if (!classicRecovery.TryGetValue(proc.Id, out expected)
                        || !expected.Owns(handle, RecoveryPlanKey(plan, displays))
                        || NativeMethods.IsHungAppWindow(handle) || NativeMethods.IsIconic(handle) || NativeMethods.IsZoomed(handle))
                        throw new Exception(RecoveryScope + Loc.T(" recovery cancelled because the window or confirmed displays changed."));
                }
                RefreshColorStatus(displays, plan);
                Rectangle plannedBounds = plan.Bounds;
                Rectangle bounds = plannedBounds;
                if (bounds.Width <= 0 || bounds.Height <= 0) throw new Exception(Loc.T("Invalid virtual desktop dimensions."));
                if (trial)
                {
                    AppliedTopology previous;
                    if (trialKey != null && !(spannedPids.Contains(proc.Id) && appliedTopologies.TryGetValue(proc.Id, out previous)
                        && previous.Handle == handle && previous.LayoutKey == CompanionTopologyBridge.LayoutKey(plan, displays)))
                    {
                        appSettings[trialKey] = "True";
                        PreferenceFile.Write(configPath, appSettings);
                    }
                    NativeMethods.RECT current;
                    Size client = !NativeMethods.IsIconic(handle) && NativeMethods.GetClientRect(handle, out current)
                        ? new Size(current.Width, current.Height) : Size.Empty;
                    using (var review = new LayoutTrialReviewDialog(plan, client, !remote && ClassicGraphicsRecovery.IsSupportedClient(status.WowDir, ClassicGraphicsRecovery.ClientScope.Forever)))
                        if (review.ShowDialog(this) != DialogResult.OK) return false;
                    AddLog(MonitorSelection.CompareWindowPixels(plan, client));
                    if (confirmedGeneration != remoteGeneration || !MonitorSelection.SameDisplays(displays, ReadDisplays()))
                        throw new InvalidOperationException(Loc.T("The displays changed. Review the layout and try again."));
                }

                bool prompted = false;
                if (!SpanPreflight.AllowMemory(manual, () =>
                {
                    var current = SpanPreflight.Read();
                    if (!manual && current == SpanPreflight.Pressure.Low)
                        AddLog(Loc.T("Windows has less than 4 GiB of commit capacity left. The automatic span may be unstable."));
                    return current;
                }, pressure =>
                {
                    prompted = true;
                    using (var warning = new SpanMemoryDialog(pressure)) return ShowSpanPrompt(warning);
                }))
                {
                    if (!manual) DeferAutomaticSpan(proc.Id, SpanPreflight.LowMemoryAdvice);
                    return false;
                }
                if (prompted && (confirmedGeneration != remoteGeneration || !MonitorSelection.SameDisplays(displays, ReadDisplays())))
                    throw new InvalidOperationException(Loc.T("The displays changed. Review the layout and try again."));

                bool canRetryDpi = SpanDpiRetry.Allowed(GraphicsRecoveryTestBuild);
#if GRAININESS_TEST
                canRetryDpi = false;
#endif
                uint spanOwner;
                uint spanThread = NativeMethods.GetWindowThreadProcessId(handle, out spanOwner);
                if (spanThread == 0 || spanOwner != proc.Id)
                    throw new InvalidOperationException(Loc.T("The WoW window changed. Wait for the client to open and try Span WoW Now again."));
                if (isExplicitExit || IsDisposed) throw new OperationCanceledException(Loc.T("Companion is closing."));
                if (remote) ValidateRemoteConfirmation(confirmedGeneration, displays);
                else if (RemoteDesktop.Read() != RemoteDesktop.State.Local)
                    throw new InvalidOperationException(Loc.T("The Windows session changed. Review the displays and click Span WoW Now again."));
                if (!confirmedClient.SameWindow(clientSelection.Current) || !IsLiveClient(proc, confirmedClient))
                    throw new InvalidOperationException(Loc.T("The selected WoW window changed. Select the client again."));
                if (!remote && Array.Exists(plan.Indices, index => DisplayIdentity.IsMirror(displays[index].StableId))
                    && !MonitorSelection.SameDisplays(displays, ReadDisplays()))
                    throw new InvalidOperationException(Loc.T("Windows changed the mirrored displays. Review the current arrangement before spanning."));
                if (manual && !trial && !remote) classicRecovery.Remove(proc.Id);
                rollback = new SpanRollback(Path.Combine(status.WowDir, "Interface", "AddOns", "Offhand", "Core", "CompanionTopology.lua"), handle);
                string topologyUpdate = rollback.PrepareTopology(status.WowDir, plan, displays, trial);
                if (topologyUpdate != null) AddLog(topologyUpdate);
                if (trial)
                {
                    coveragePaused = windowCoverage.BeginSpanTest();
                    if (!coveragePaused)
                        throw new IOException(Loc.T("Could not clear the previous window coverage measurement. Wait for monitoring to refresh and test again."));
                }

                if (!IsLiveClient(proc, confirmedClient))
                    throw new InvalidOperationException(Loc.T("The selected WoW window closed before the span could be applied."));
                bool canRestoreStandard = manual && !remote && !trial && !plan.IsCustom && !plan.SplitSingle && restoredPids.Contains(proc.Id)
                    && confirmedClient.SameWindow(standardRestoreOwner)
                    && rollback.IsRestoredNormalWindow();

                NativeMethods.RECT oldRect;
                if (!NativeMethods.GetWindowRect(handle, out oldRect)) throw new Exception(Loc.T("Could not read WoW window bounds."));

                NativeMethods.RECT oldClient;
                Size oldClientSize = NativeMethods.GetClientRect(handle, out oldClient)
                    ? new Size(oldClient.Width, oldClient.Height) : Size.Empty;

                int oldStyle = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE);
                Rectangle preSpanBounds = new Rectangle(oldRect.Left, oldRect.Top, oldRect.Width, oldRect.Height);
                Rectangle monitorBounds = Screen.FromRectangle(preSpanBounds).Bounds;
                if (!graphicsRecovery && WindowedModeGuard.ShouldBlockFullscreenWindowed(
                    confirmedClient.WrathWindow, spannedPids.Contains(proc.Id), plan.SplitSingle,
                    preSpanBounds, oldClientSize, oldStyle, bounds, monitorBounds))
                {
                    throw new InvalidOperationException(WindowedModeGuard.FullscreenWindowedError);
                }

                rollback.WindowChanged = true;
                if (NativeMethods.IsZoomed(handle) || NativeMethods.IsIconic(handle))
                {
                    NativeMethods.ShowWindow(handle, NativeMethods.SW_RESTORE);
                    if (!NativeMethods.GetWindowRect(handle, out oldRect)) throw new Exception(Loc.T("Could not read WoW window bounds."));
                    oldClientSize = NativeMethods.GetClientRect(handle, out oldClient)
                        ? new Size(oldClient.Width, oldClient.Height) : Size.Empty;
                    oldStyle = NativeMethods.GetWindowLong(handle, NativeMethods.GWL_STYLE);
                }
                uint beforeDpi = canRetryDpi ? NativeMethods.ReadWindowDpi(handle) : 0;
                int newStyle = oldStyle & ~(NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME);
                // An overlapped CoA window can be limited to the virtual desktop's
                // maximum tracking width. Restore retains the original style.
                if (paddedCoACanvas)
                    newStyle |= NativeMethods.WS_POPUP;
                if (controllerAim) newStyle |= NativeMethods.WS_POPUP;
#if GRAININESS_TEST
                AddLog(SpanPresentationTest.Describe(handle, "Before span"));
                if (SpanPresentationTest.KeepBorders)
                    newStyle = oldStyle | NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME;
                bounds = SpanPresentationTest.OuterBounds(handle, plannedBounds, newStyle);
                AddLog("Target client=" + plannedBounds + "; target outer=" + bounds);
#endif
                if (newStyle != oldStyle)
                {
                    NativeMethods.SetLastError(0);
                    int res = NativeMethods.SetWindowLong(handle, NativeMethods.GWL_STYLE, newStyle);
                    int styleError = Marshal.GetLastWin32Error();
                    if (res == 0 && styleError != 0)
                    {
                        throw new Exception(WindowInteropDiagnostics.StyleFailure(
                            Loc.T("Could not remove WoW window borders"), styleError));
                    }
                }

                try
                {
#if GRAININESS_TEST
                    if (!SpanPresentationTest.Clip)
                    {
                        if (NativeMethods.SetWindowRgn(handle, IntPtr.Zero, true) == 0)
                            throw new Exception("Could not clear WoW clipping region.");
                    }
                    else
                    {
#endif
                    IntPtr combinedRgn = IntPtr.Zero;
                    IntPtr previousDpi = NativeMethods.SetThreadDpiAwarenessContext((IntPtr)(-4));
                    try
                    {
                        combinedRgn = SpanClipRegion.Create(plan, bounds);
                        if (NativeMethods.SetWindowRgn(handle, combinedRgn, true) == 0) throw new Exception(Loc.T("Could not apply monitor clipping region."));
                        combinedRgn = IntPtr.Zero; // Windows owns the region after success.
                    }
                    finally
                    {
                        if (combinedRgn != IntPtr.Zero) NativeMethods.DeleteObject(combinedRgn);
                        if (previousDpi != IntPtr.Zero) NativeMethods.SetThreadDpiAwarenessContext(previousDpi);
                    }
#if GRAININESS_TEST
                    }
#endif

                    uint flags = NativeMethods.SWP_NOZORDER | NativeMethods.SWP_NOACTIVATE | NativeMethods.SWP_FRAMECHANGED | NativeMethods.SWP_SHOWWINDOW;
                    if (!NativeMethods.SetWindowPos(handle, IntPtr.Zero, bounds.X, bounds.Y, bounds.Width, bounds.Height, flags))
                    {
                        throw new Exception(Loc.T("Windows rejected the requested span."));
                    }

                    // Experimental graininess comparison only. Ordinary and
                    // recovery builds omit this sequence because its presentation
                    // benefit and initial-span stability remain unverified together.
                    Rectangle intermediate = RenderResizeHandshake.IntermediateBounds(bounds);
                    bool renderResizeHandshake = RenderResizeHandshake.Allowed(GraphicsRecoveryEnabled) && intermediate != bounds
#if GRAININESS_TEST
                        && SpanPresentationTest.Resize
#endif
                        && NativeMethods.SetWindowPos(handle, IntPtr.Zero,
                            intermediate.X, intermediate.Y,
                            intermediate.Width, intermediate.Height, flags);
                    if (renderResizeHandshake)
                    {
                        System.Threading.Thread.Sleep(50);
                        if (!NativeMethods.SetWindowPos(handle, IntPtr.Zero,
                            bounds.X, bounds.Y, bounds.Width, bounds.Height, flags))
                        {
                            throw new Exception(Loc.T("WoW did not return to the exact span after the render resize handshake."));
                        }
                        AddLog(Loc.T("Render resize handshake applied; exact display bounds restored."));
                    }

                    if (GraphicsRecoveryEnabled)
                    {
                        var observation = ReadRecoveryObservation(handle);
                        if (observation != null)
                            AddLog(RecoveryScope + " " + WindowInteropDiagnostics.SpanReadback(bounds, observation.Bounds, 0, observation));
                    }

                    NativeMethods.RECT actual;
                    NativeMethods.SetLastError(0);
                    bool boundsRead = NativeMethods.GetWindowRect(handle, out actual);
                    int readError = boundsRead ? 0 : Marshal.GetLastWin32Error();
                    Rectangle? observedBounds = boundsRead
                        ? new Rectangle(actual.Left, actual.Top, actual.Width, actual.Height) : (Rectangle?)null;
                    if (observedBounds != bounds)
                    {
                        var observation = boundsRead ? ReadRecoveryObservation(handle, actual) : null;
                        failedBoundsReadback = WindowInteropDiagnostics.SpanReadback(bounds, observedBounds, readError, observation);
                        if (canRetryDpi)
                        {
                            uint afterDpi = NativeMethods.ReadWindowDpi(handle);
                            failedBoundsReadback += " Window DPI before/after span: " + beforeDpi + "/" + afterDpi + ".";
                            uint currentOwner;
                            List<MonitorSelection.Display> nowDisplays = ReadDisplays();
                            RemoteDesktop.State nowSession = RemoteDesktop.Read();
                            if (SpanDpiRetry.Matches(bounds, observation, beforeDpi, afterDpi)
                                && SpanDpiRetry.SameSession(remote, nowSession,
                                    remote && RemoteDesktop.SameConnection(nowSession, remoteWatcher.Registered,
                                        confirmedGeneration, remoteGeneration, displays, nowDisplays),
                                    MonitorSelection.SameDisplays(displays, nowDisplays))
                                && GetWoWWindowHandle(proc) == handle
                                && NativeMethods.GetWindowThreadProcessId(handle, out currentOwner) == spanThread
                                && spanOwner == currentOwner
                                && SpanClipRegion.Matches(handle, plan, bounds))
                            {
                                AddLog(failedBoundsReadback + Loc.T(" Retrying the exact span once after the DPI change."));
                                NativeMethods.SetLastError(0);
                                bool resized = NativeMethods.SetWindowPos(handle, IntPtr.Zero, bounds.X, bounds.Y,
                                    bounds.Width, bounds.Height, flags);
                                int resizeError = resized ? 0 : Marshal.GetLastWin32Error();
                                var afterRetry = ReadRecoveryObservation(handle);
                                uint retryDpi = NativeMethods.ReadWindowDpi(handle);
                                bool recovered = resized && SpanDpiRetry.IsExact(bounds, afterRetry, observation.Style)
                                    && retryDpi == afterDpi && GetWoWWindowHandle(proc) == handle
                                    && NativeMethods.GetWindowThreadProcessId(handle, out currentOwner) == spanThread
                                    && spanOwner == currentOwner && SpanClipRegion.Matches(handle, plan, bounds);
                                failedBoundsReadback += " DPI retry: " + WindowInteropDiagnostics.SpanReadback(bounds,
                                    afterRetry == null ? (Rectangle?)null : afterRetry.Bounds, 0, afterRetry)
                                    + " Window DPI after retry: " + retryDpi + ".";
                                if (!resized) failedBoundsReadback += Loc.T(" SetWindowPos Windows error ") + resizeError + ".";
                                if (recovered)
                                {
                                    AddLog(Loc.T("Exact span verified after the window DPI settled."));
                                    failedBoundsReadback = null;
                                }
                            }
                        }
                    }
                    if (failedBoundsReadback != null)
                    {
                        failedBoundsAt = DateTime.UtcNow;
                        AddLog("Failed " + failedBoundsReadback);
                        string reason = boundsRead ? Loc.T("WoW did not retain the requested window bounds.")
                            : Loc.T("Companion could not read WoW's window bounds after spanning.");
                        throw new Exception(reason + Loc.T(" Use Copy Display Diagnostics to capture the failure. Select Windowed mode before trying again."));
                    }
                    if (graphicsRecovery)
                    {
                        var verified = ReadRecoveryObservation(handle);
                        if (verified == null || !verified.Usable || verified.Client != bounds.Size
                            || verified.Region != new Rectangle(Point.Empty, bounds.Size)
                            || (verified.Style & (NativeMethods.WS_CAPTION | NativeMethods.WS_THICKFRAME)) != 0)
                            throw new Exception(RecoveryScope + Loc.T(" graphics recovery could not verify borderless client bounds and clipping. Automatic retries are stopped."));
                    }
#if GRAININESS_TEST
                    // Bordered and borderless modes compare the same drawable area.
                    // No backbuffer or process memory is inspected or changed.
                    Rectangle measuredClient = SpanPresentationTest.ClientBounds(handle);
                    AddLog(SpanPresentationTest.Describe(handle, "After span"));
                    if (measuredClient != plannedBounds)
                        throw new Exception("Drawable client bounds differ from the plan. Test is invalid; window restored. See log.");
#endif
                }
                catch
                {
                    // The operation-level snapshot restores the exact prior
                    // file, clipping region, style, bounds and show state.
                    throw;
                }

                if (remote) ValidateRemoteConfirmation(confirmedGeneration, displays);
                if (controllerAim && !ForeverControllerAim.Matches(handle, plan, bounds))
                    throw new InvalidOperationException(Loc.T("WoW did not accept the full gamepad aim window and visible areas. Restoring the previous span."));
                if (trial)
                {
                    Func<bool> layoutCurrent = () =>
                    {
                        NativeMethods.RECT current;
                        return !isExplicitExit && !IsDisposed && confirmedGeneration == remoteGeneration
                            && RemoteDesktop.Read() == session && confirmedClient.SameWindow(clientSelection.Current)
                            && IsLiveClient(proc, confirmedClient) && MonitorSelection.SameDisplays(displays, ReadDisplays())
                            && NativeMethods.GetWindowRect(handle, out current)
                            && (!controllerAim || ForeverControllerAim.Matches(handle, plan, bounds))
                            && current.Left == bounds.Left && current.Top == bounds.Top
                            && current.Width == bounds.Width && current.Height == bounds.Height;
                    };
                    if (!ConfirmLayoutTrial(rollback, layoutCurrent)) return false;
                    AddLog(rollback.PublishTopology(status.WowDir, plan, displays));
                    classicRecovery.Remove(proc.Id);
                }
                WindowSnapshot original;
                if (!originalWindows.TryGetValue(proc.Id, out original) || original.Handle != handle)
                {
                    original = new WindowSnapshot { Handle = handle, Style = oldStyle, ClientSize = oldClientSize,
                        Bounds = new Rectangle(oldRect.Left, oldRect.Top, oldRect.Width, oldRect.Height) };
                    originalWindows[proc.Id] = original;
                }
                if (!remote && !plan.IsCustom && !graphicsRecovery && recoveryClient)
                {
                    WindowSnapshot first = originalWindows[proc.Id];
                    if (CanArmRecovery(status.WowDir, isMonitoring, graphicsRecovery, handle, first.ClientSize, bounds.Size))
                    {
                        classicRecovery[proc.Id] = new ClassicGraphicsRecovery(handle, bounds, first.ClientSize,
                            RecoveryPlanKey(plan, displays));
                        AddLog(RecoveryScope + Loc.T(" span requested. Waiting for stable bounds, client size, borderless style and clipping before arming recovery."));
                    }
                    else AddLog(RecoveryScope + Loc.T(" recovery not armed: monitoring is paused or no distinct pre-span client size was recorded. Resume monitoring, Restore Window, then span again."));
                }
                bool checkStandardRespan = StandardRespanCheck.ShouldWatch(manual, remote, trial,
                    !confirmedClient.WrathWindow && ClassicGraphicsRecovery.IsSupportedClient(status.WowDir, ClassicGraphicsRecovery.ClientScope.Forever),
                    plan, oldClientSize);
                // In the public Forever client, a later graphics Apply can shrink
                // the window at the span origin. Rescue a confirmed owned span once.
                if (GraphicsRecoveryEnabled && !GraphicsRecoveryTestBuild && !remote && !trial && !graphicsRecovery
                    && isMonitoring && status.Installed && !confirmedClient.WrathWindow && !plan.SplitSingle
                    && ClassicGraphicsRecovery.IsSupportedClient(status.WowDir, ClassicGraphicsRecovery.ClientScope.Forever)
                    && !plan.MainhandBounds.Contains(plan.Bounds.Location)
                    && oldClientSize.Width > 0 && oldClientSize.Height > 0 && oldClientSize != bounds.Size)
                    classicRecovery[proc.Id] = new ClassicGraphicsRecovery(handle, bounds, oldClientSize,
                        RecoveryPlanKey(plan, displays), true, SpanClipRegion.VisibleBounds(plan));
#if GRAININESS_TEST
                checkStandardRespan = checkStandardRespan && SpanPresentationTest.Mode == SpanTestMode.Baseline;
#endif
                restoredPids.Remove(proc.Id);
                failedAutoSpanPids.Remove(proc.Id);
                spannedPids.Add(proc.Id);
                clientSelection.Pin();
#if GRAININESS_TEST
                // Bound read-only sampling to one minute and cancel superseded runs.
                int generation = ++spanTestGeneration;
                int samplePid = proc.Id;
                int remaining = 30;
                Timer evidenceTimer = new Timer { Interval = 2000 };
                evidenceTimer.Tick += (sender, args) =>
                {
                    if (IsDisposed || generation != spanTestGeneration || !spannedPids.Contains(samplePid)
                        || remaining-- <= 0)
                    {
                        evidenceTimer.Stop(); evidenceTimer.Dispose(); return;
                    }
                    AddLog(SpanPresentationTest.Describe(handle, "Settled sample"));
                };
                evidenceTimer.Start();
#endif
                appliedTopologies[proc.Id] = new AppliedTopology {
                    Handle = handle, LayoutKey = CompanionTopologyBridge.LayoutKey(plan, displays)
                };
                if (!remote && status.Installed)
                {
                    TrackCoASpan(status.WowDir, plan, displays, original);
                    coaWindow.Observe(proc, confirmedClient, status.WowDir, plan, null, coaDisplayAction != null);
                }
                if (remote)
                    remoteSpan = new RemoteSpan { ProcessId = proc.Id, Handle = handle, Displays = displays, Topology = rollback.Topology };
                SetTaskbarFullscreen(handle, true);
                bool showCoAHint = manual && !remote && string.Equals(proc.ProcessName, "Ascension", StringComparison.OrdinalIgnoreCase)
                        && !File.Exists(Path.Combine(status.WowDir, "Interface", "AddOns", "Offhand", "Core", "CoAWindowConfirm.lua"))
                        && plan.TopologySchema == 1 && !plan.SplitSingle
                        && original.IsBorderlessOn(Screen.FromRectangle(original.Bounds));
                int pid = proc.Id;
                Action confirmed = () =>
                {
                    if (skipNextTime) SetSpanConfirmation(false);
                    ReportSpanApplied(pid, bounds, manual, remote, plan.IsCustom);
                    if (manual && !remote && !graphicsRecovery) RememberManualSpan(pid, plan, displays, trialKey);
                    if (showCoAHint)
                        SetLayoutNotice(pid, Loc.T("Type /reload in WoW. If the world still stretches across both displays, type /offhand coaspan."));
                };
#if GRAININESS_TEST
                // Bordered experiments have their own drawable-area validation.
                if (SpanPresentationTest.Mode != SpanTestMode.Baseline)
                {
                    rollback.Commit();
                    confirmed();
                    return true;
                }
#endif
                SetLayoutNotice(pid, CheckingSpan);
                WatchSpan(confirmedClient, plan, displays, oldClientSize, rollback, session,
                    checkStandardRespan, canRestoreStandard, confirmed);
                rollback = null;
                return true;
            }
            catch (Exception ex)
            {
                string rollbackFailure = rollback == null ? null : rollback.Rollback();
                if (rollbackFailure != null) AddLog(rollbackFailure);
                if (failedBoundsReadback != null)
                    lastSpanBoundsFailure = WindowInteropDiagnostics.FailedSpan(failedBoundsAt, plan, failedBoundsReadback, rollbackFailure);
                string message = ex.Message;
                if (rollback != null && rollback.WindowChanged && SpanPreflight.Warn(SpanPreflight.Read()))
                {
                    message += " " + SpanPreflight.LowMemoryAdvice;
                    if (!manual) DeferAutomaticSpan(proc.Id, SpanPreflight.LowMemoryAdvice);
                }
                AddLog(message);
                if (manual) MessageBox.Show(message, "Offhand", MessageBoxButtons.OK, MessageBoxIcon.Information);
                return false;
            }
            finally
            {
                if (rollback != null) rollback.Dispose();
                if (coveragePaused) windowCoverage.EndSpanTest();
                if (proc != null) proc.Dispose();
                spanInProgress = false;
            }
        }

        private void RememberManualSpan(int processId, MonitorSelection.Plan plan, IList<MonitorSelection.Display> displays,
            string trialKey = null)
        {
            string failure;
            try
            {
                if (AutoSpanAttemptPolicy.SaveManualConfirmation(configPath, appSettings, plan, displays, trialKey) && chkAutoSpan.Checked)
                    AddLog(Loc.T("Auto-span will use this custom layout on later WoW launches."));
                return;
            }
            catch (IOException ex) { failure = ex.Message; }
            catch (UnauthorizedAccessException ex) { failure = ex.Message; }
            string notice = Loc.T("WoW kept this window layout, but Companion could not save confirmation for later launches. Use Span WoW Now again after settings are writable.");
            AddLog(notice + " " + failure);
            SetLayoutNotice(processId, notice);
        }

        private bool ConfirmLayoutTrial(SpanRollback rollback, Func<bool> layoutCurrent)
        {
            var elapsed = Stopwatch.StartNew();
            Action<string> restore = reason =>
            {
                string failure = rollback.Rollback();
                if (!IsDisposed && !Disposing)
                {
                    if (reason != null) AddLog(reason);
                    AddLog(failure ?? Loc.T("Span test ended. WoW returned to its previous window."));
                }
            };
            using (var dialog = new LayoutTrialDialog(layoutCurrent, () => elapsed.Elapsed, restore))
            {
                cancelLayoutTrial = dialog.Undo;
                try { return dialog.Confirm(this); }
                finally { cancelLayoutTrial = null; }
            }
        }

        private void SetTaskbarFullscreen(IntPtr handle, bool fullscreen)
        {
            string failure;
            if (!TaskbarPresentation.TrySetFullscreen(handle, fullscreen, out failure))
                AddLog(Loc.T("Windows taskbar fullscreen notification was unavailable: ") + failure);
        }

        private static bool WithInstanceMutex(string name, Func<bool> run)
        {
            System.Threading.Mutex mutex;
            try { mutex = new System.Threading.Mutex(false, name); }
            catch (UnauthorizedAccessException) { return false; }
            using (mutex)
            {
                try
                {
                    if (!mutex.WaitOne(0)) return false;
                }
                catch (System.Threading.AbandonedMutexException)
                {
                    // Windows grants ownership when the previous holder exits unexpectedly.
                }
                try { return run(); }
                finally { mutex.ReleaseMutex(); }
            }
        }

        internal static bool TryRunAsOnlyInstance(string releaseMutex, string legacyPreviewMutex, Action run)
        {
            // Hold both names for the whole session. Older previews used a separate
            // name even though they wrote to the same add-on layout file.
            return WithInstanceMutex(releaseMutex, () => WithInstanceMutex(legacyPreviewMutex, () =>
            {
                run();
                return true;
            }));
        }

        [STAThread]
        public static void Main()
        {
            if (TryRunAsOnlyInstance(@"Local\OffhandCompanion", @"Local\OffhandCompanionDashboardPreview", () =>
            {
#if GRAININESS_TEST
                try
                {
                    SpanPresentationTest.Initialize(Environment.GetCommandLineArgs().Length > 1
                        ? new System.Collections.Generic.List<string>(Environment.GetCommandLineArgs()).GetRange(1,
                            Environment.GetCommandLineArgs().Length - 1).ToArray() : new string[0]);
                    SpanPresentationTest.ImportConfig();
                }
                catch (Exception ex)
                {
                    MessageBox.Show(ex.Message, "Offhand Graininess Test2");
                    return;
                }
#endif
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.Run(new CompanionForm());
            })) return;

            CompanionForm.LoadLanguageForDuplicateLaunch();
            MessageBox.Show(Loc.T("Offhand Companion is already running. To use this version, choose Exit Companion in the running app. It may be in the Windows notification area."),
                "Offhand Companion", MessageBoxButtons.OK, MessageBoxIcon.Information);
        }
    }
}











