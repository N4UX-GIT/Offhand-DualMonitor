using System;
using System.IO;
using System.Reflection;
using System.Reflection.Emit;

namespace Offhand.Companion
{
    internal static class ClientExecutableFixture
    {
        // The resolver reads the Windows version resource without launching the file.
        internal static void Write(string directory, string filename, Version version, string fileVersion = null)
        {
            var name = new AssemblyName("Fixture" + Guid.NewGuid().ToString("N")) { Version = version };
            var assembly = AppDomain.CurrentDomain.DefineDynamicAssembly(name, AssemblyBuilderAccess.Save, directory);
            assembly.DefineDynamicModule(name.Name, filename);
            if (fileVersion != null)
            {
                var constructor = typeof(AssemblyFileVersionAttribute).GetConstructor(new[] { typeof(string) });
                assembly.SetCustomAttribute(new CustomAttributeBuilder(constructor, new object[] { fileVersion }));
            }
            assembly.DefineVersionInfoResource();
            assembly.Save(filename);
            if (fileVersion == null) return;

            // Reflection.Emit derives the fixed fields from the display string.
            // Reproduce the independent VS_FIXEDFILEINFO carried by Blizzard's PE.
            string path = Path.Combine(directory, filename);
            byte[] bytes = File.ReadAllBytes(path);
            for (int offset = 0; offset <= bytes.Length - 52; offset += 4)
            {
                if (BitConverter.ToUInt32(bytes, offset) != 0xFEEF04BD) continue;
                BitConverter.GetBytes(version.Major << 16 | version.Minor).CopyTo(bytes, offset + 8);
                BitConverter.GetBytes(version.Build << 16 | version.Revision).CopyTo(bytes, offset + 12);
                File.WriteAllBytes(path, bytes);
                return;
            }
            throw new InvalidDataException("Fixture has no fixed version resource");
        }
    }
}
