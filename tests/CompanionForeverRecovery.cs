using System;
using System.Diagnostics;
using System.IO;

namespace Offhand.Companion
{
    internal static class ForeverRecoveryTest
    {
        private delegate bool RefreshBridge(string directory, out string message);

        private static void Check(bool condition, string message)
        {
            if (!condition) throw new Exception(message);
        }

        private static string LuaString(string value)
        {
            return "\"" + value.Replace("\\", "\\\\").Replace("\"", "\\\"") + "\"";
        }

        private static void Write(string path, string value)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            File.WriteAllText(path, value);
        }

        private static void RunLua(string lua, string driver, string expected)
        {
            var start = new ProcessStartInfo(lua, "\"" + driver + "\"")
            { UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true, RedirectStandardError = true };
            using (var process = Process.Start(start))
            {
                string output = process.StandardOutput.ReadToEnd();
                string error = process.StandardError.ReadToEnd();
                process.WaitForExit();
                Check(process.ExitCode == 0 && output.Contains(expected),
                    "Generated Lua recovery failed for " + expected + ": " + output + error);
                Console.Write(output);
            }
        }

        private static string Character(string name)
        {
            return "OffhandCharDB = { characterGUID = 'Player-" + name + "', activeProfile = '" + name + "' }\n"
                + "OffhandLayoutDB = { guid = 'Player-" + name + "', marker = '" + name + "' }\n";
        }

        public static void Main(string[] args)
        {
#if PACKAGED_COMPANION
            var assembly = System.Reflection.Assembly.LoadFrom(args[2]);
            var bridgeType = assembly.GetType("Offhand.Companion.ForeverStateBridge", true);
            var method = bridgeType.GetMethod("TryRefresh",
                System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static,
                null, new[] { typeof(string), typeof(string).MakeByRefType() }, null);
            var refresh = (RefreshBridge)
                Delegate.CreateDelegate(typeof(RefreshBridge), method);
#else
            RefreshBridge refresh = ForeverStateBridge.TryRefresh;
#endif
            string root = Path.Combine(Path.GetTempPath(), "Offhand-recovery-" + Guid.NewGuid().ToString("N"));
            try
            {
                string wow = Path.Combine(root, "wow");
                string core = Path.Combine(wow, "Interface", "AddOns", "Offhand", "Core");
                Directory.CreateDirectory(core);
                string account = Path.Combine(wow, "WTF", "Account", "TestAccount");
                string moon = Path.Combine(account, "Realm", "Moon", "SavedVariables", "Offhand.lua");
                string naux = Path.Combine(account, "Realm", "Naux", "SavedVariables", "Offhand.lua");
                Write(Path.Combine(account, "SavedVariables", "Offhand.lua"),
                    "OffhandDB = { foreverPersistenceRevision = 5, profiles = { Default = {}, Moon = {}, Naux = {} } }\n");
                Write(moon, "OffhandCharDB = { characterGUID = \"Player-Moon\", activeProfile = \"Moon\" }\n");
                Write(naux, "OffhandCharDB = { characterGUID = \"Player-Naux\", activeProfile = \"Naux\" }\n");
                File.SetLastWriteTimeUtc(naux, DateTime.UtcNow.AddMinutes(1));
                Write(Path.Combine(account, "Realm", "Invalid", "SavedVariables", "Offhand.lua"), "malformed fixture");
                Write(Path.Combine(account, "Realm", "InvalidType", "SavedVariables", "Offhand.lua"), "OffhandCharDB = false\n");
                Write(Path.Combine(account, "Nested", "Offhand.lua"), "OffhandCharDB = { marker = \"INVALID_DEPTH\" }");
                string otherAccount = Path.Combine(wow, "WTF", "Account", "OtherAccount", "SavedVariables", "Offhand.lua");
                Write(otherAccount, "OffhandDB = { marker = \"OTHER_ACCOUNT\" }");
                File.SetLastWriteTimeUtc(otherAccount, DateTime.UtcNow.AddDays(-1));
                Write(Path.Combine(wow, "WTF", "Account", "OtherAccount", "Realm", "Other", "SavedVariables", "Offhand.lua"),
                    "OffhandCharDB = { characterGUID = \"Player-Other\", marker = \"OTHER_CHARACTER\" }");

                string message;
                string bridgePath = Path.Combine(core, "ForeverState.lua");
                Write(bridgePath, "-- packaged placeholder");
                Write(Path.Combine(Path.GetDirectoryName(core), "Offhand_Forever.toc"), "## Interface: 16001");
                foreach (string candidate in new[] { null, "Ascension.exe", "Wow.exe", "WowClassic.exe", "WowB.exe1" })
                {
                    if (candidate != null)
                    {
                        Version version = new Version(12, 1, 5, 1234);
                        if (candidate == "Ascension.exe") version = new Version(3, 3, 5, 12340);
                        if (candidate == "WowClassic.exe") version = new Version(1, 15, 8, 1234);
                        if (candidate == "WowB.exe1") version = new Version(1, 60, 1, 1234);
                        ClientExecutableFixture.Write(wow, candidate, version);
                    }
                    Check(!refresh(wow, out message) && message.Contains("identified as Forever"), "Accepted " + candidate);
                    Check(File.ReadAllText(bridgePath) == "-- packaged placeholder" && !File.Exists(bridgePath + ".bak"),
                        "Modified a non-Forever installation");
                    if (candidate != null) File.Delete(Path.Combine(wow, candidate));
                }
                ClientExecutableFixture.Write(wow, "WowB.exe", new Version(160, 1, 7053, 2), "1.60.1.70532");
                var resource = FileVersionInfo.GetVersionInfo(Path.Combine(wow, "WowB.exe"));
                Check(resource.FileVersion == "1.60.1.70532" && resource.FileMajorPart == 160,
                    "Fixture did not reproduce the differing Forever version fields");
                ClientExecutableFixture.Write(wow, "Wow.exe", new Version(3, 3, 5, 12340));
                Check(!refresh(wow, out message), "Accepted conflicting client versions");
                File.Delete(Path.Combine(wow, "Wow.exe"));
                Check(refresh(wow, out message), message);
                string bridge = File.ReadAllText(bridgePath);
                // The same Windows fixture written by Beta 7. A different ID
                // would re-enable a snapshot that WoW had already consumed.
                const string legacyId = "203728b3aa903178f8128c406d990fb4797a554e53601fb7c2dcf9484525702e";
                Check(bridge.Contains("OffhandForeverStateBridgeVersion = \"" + legacyId + "\""),
                    "Changed Beta 7 recovery ID for unchanged input");
                Check(bridge.Contains("schema = 1") && bridge.Contains("local OffhandCharDB"), "Missing scoped payload");
                Check(bridge.Contains("Player-Moon") && bridge.Contains("Player-Naux"), "Lost a character record");
                Check(!bridge.Contains("OTHER_CHARACTER") && !bridge.Contains("OTHER_ACCOUNT")
                    && !bridge.Contains("INVALID_DEPTH"), "Recovery crossed the selected account or path boundary");
                Check(refresh(wow, out message) && message.Contains("current"), "Unchanged bridge rewritten");

                foreach (string name in new[] { "Moon", "Naux", "LateIdentity", "Unknown", "NoIdentity", "Consumed", "Retail" })
                {
                    string driver = Path.Combine(root, name + ".lua");
                    string identity = name == "NoIdentity" || name == "LateIdentity" ? "nil" : LuaString("Player-" + name);
                    string expected = name == "LateIdentity" ? "Moon" : name == "Moon" || name == "Naux" ? name : "Default";
                    File.WriteAllText(driver,
                        "local cvars = {}\n" +
                        "RegisterCVar = function(k,v) if cvars[k] == nil then cvars[k] = v end end\n" +
                        "SetCVar = function(k,v) cvars[k] = tostring(v) end\n" +
                        "GetCVar = function(k) " + (name == "Consumed" ? "if k == 'offhandForeverRecoveryVersion' then return OffhandForeverStateBridgeVersion end " : "") + "return cvars[k] end\n" +
                        "GetBuildInfo = function() return '1.60.1', '70959', '', " + (name == "Retail" ? "120000" : "16001") + " end\n" +
                        "UnitGUID = function() return " + identity + " end\n" +
                        "UnitName = function() return " + LuaString(name) + " end\n" +
                        "OffhandCharDB = { activeProfile = 'Default' }; local disk = OffhandCharDB\n" +
                        "OffhandDB = {}; Offhand = { isForever = " + (name == "Retail" ? "false" : "true") + ", foreverDiskSavedVariables = { account = OffhandDB, character = disk } }\n" +
                        "assert(loadfile(" + LuaString(bridgePath) + "))()\n" +
                        (name == "LateIdentity" ? "UnitGUID = function() return 'Player-Moon' end\n" : "") +
                        "assert(loadfile(" + LuaString(args[1]) + "))('Offhand', Offhand)\n" +
                        "Offhand:InitializeConfig()\n" +
                        "assert(OffhandCharDB.activeProfile == " + LuaString(expected) + ", 'wrong recovery profile')\n" +
                        (expected == "Default" ? "assert(OffhandCharDB == disk, 'discarded current disk character')\n" : "assert(OffhandCharDB.characterGUID == " + LuaString("Player-" + expected) + ")\n") +
                        (name != "Retail" ? "assert(OffhandForeverCharacterRecovery == nil, 'retained other characters in memory')\n" : "") +
                        "print('PASS: generated bridge " + name + "')\n");
                    RunLua(args[0], driver, "PASS: generated bridge " + name);
                }

                string previous = bridge;
                File.AppendAllText(moon, "-- changed character snapshot\n");
                Check(refresh(wow, out message), message);
                Check(File.ReadAllText(bridgePath) != previous && File.ReadAllText(bridgePath + ".bak") == previous,
                    "Changed character state did not update atomically with a backup");
                foreach (string scenario in new[] { "forward", "reverse", "mismatch", "noOwner", "noCharacter", "duplicate" })
                {
                    string first = Character(scenario == "reverse" ? "Naux" : "Moon");
                    if (scenario == "mismatch") first = first.Replace("guid = 'Player-Moon'", "guid = 'Player-Naux'");
                    if (scenario == "noOwner") first = first.Replace("guid = 'Player-Moon'", "guid = nil");
                    if (scenario == "noCharacter") first = first.Replace("characterGUID = 'Player-Moon'", "characterGUID = nil");
                    Write(moon, first);
                    Write(naux, Character(scenario == "reverse" || scenario == "duplicate" ? "Moon" : "Naux"));
                    Check(refresh(wow, out message), message);
                    string driver = Path.Combine(root, "layouts.lua");
                    File.WriteAllText(driver, "assert(loadfile(" + LuaString(args[args.Length - 1]) + "))("
                        + LuaString(bridgePath) + "," + LuaString(args[1]) + "," + LuaString(scenario) + ")\n");
                    RunLua(args[0], driver, "PASS: layout recovery " + scenario);
                }
                File.Delete(moon);
                File.Delete(naux);
                Check(refresh(wow, out message), "Account-only recovery failed");
                Check(!File.ReadAllText(bridgePath).Contains("Player-Moon"), "Removed character retained in new bridge");
                Console.WriteLine("PASS: multi-character Companion generation, Lua execution, account boundaries and atomic updates");
            }
            finally { if (Directory.Exists(root)) Directory.Delete(root, true); }
        }
    }
}
