using System;
using System.IO;

partial class Grove {
    // Write the released layouts independently of the current writer.
    static void LegacyRecord(string path, int version) {
        using (var w = new BinaryWriter(File.Create(path))) {
            w.Write(version);
            w.Write(4589);
            foreach (double value in new[] { .5, 25, .5, 0, 0, 11, 95, 93 }) w.Write(value);
            w.Write(164);
            w.Write(6);
            w.Write(0);
            w.Write(false);
            w.Write(30.0);
            foreach (int count in new[] { 0, 12, 10, 7, 1, 2 }) w.Write(count);
            if (version == 102) {
                w.Write(1);
                w.Write((byte)2);
                w.Write((byte)2);
            }
            w.Write(1);
            w.Write(Key(-2, 25, 3));
            w.Write((byte)0);
        }
    }

    static void RecoveryTests() {
        string original = folder;
        try {
            folder = Path.Combine(original, "recovery");
            Directory.CreateDirectory(folder);
            link = null;
            ResetPlay();
            string backup = save + ".bak";
            LegacyRecord(backup, 101);
            Join(null);
            Check(saved && bag[3] == 7 && gear == 0 && File.Exists(save + ".v12"),
                  "missing primary recovers 1.2 and keeps migration copy");

            LegacyRecord(save, 102);
            Join(null);
            Check(gear == 2 && toolMode == 2 && bag[6] == 1 && goal == -1 && !lining,
                  "1.3 record without loot loads");
            bag[3] = 14;
            goal = 3;
            stew = 2;
            lining = true;
            Save();
            byte[] good = File.ReadAllBytes(save);
            bag[3] = 25;
            Save();
            byte[] broken = File.ReadAllBytes(save);
            Array.Resize(ref broken, broken.Length - 1);
            File.WriteAllBytes(save, broken);

            Join(null);
            Check(bag[3] == 14 && goal == 3 && stew == 2 && lining && edits.Count == 1,
                  "incomplete 1.4 loot falls back to complete record");
            bag[3]++;
            Save();
            Check(Net.Hex(File.ReadAllBytes(backup)) == Net.Hex(good) &&
                  Net.Hex(File.ReadAllBytes(save + ".damaged.bak")) == Net.Hex(broken),
                  "first save keeps known good backup and damaged original");
            Join(null);
            Check(bag[3] == 15 && lining && stew == 2, "repaired primary can be reopened");
            Save();
            Join(null);
            Check(bag[3] == 15 && lining, "normal backup rotation resumes");

            // A bad primary must never leak its tool, bag or loot into a 101 backup.
            LegacyRecord(backup, 101);
            File.WriteAllBytes(save, broken);
            Join(null);
            Check(gear == 0 && toolMode == 0 && bag[6] == 0 && stew == 0 && !lining && goal == -1,
                  "1.2 fallback has no partial 1.4 state");

            byte[] invalid = (byte[])good.Clone();
            Array.Copy(BitConverter.GetBytes(double.NaN), 0, invalid, 8, 8);
            File.WriteAllBytes(save, invalid);
            Join(null);
            Check(X == .5 && bag[3] == 7, "non-finite position rejected before rendering");

            // The final edit precedes the 33-byte 1.4 extension.
            invalid = (byte[])good.Clone();
            invalid[invalid.Length - 34] = 255;
            File.WriteAllBytes(save, invalid);
            Join(null);
            Check(gear == 0 && vox[I(-2, 25, 3)] == 0, "invalid block rejected before streaming");
            invalid = (byte[])good.Clone();
            invalid[invalid.Length - 42] = 80;
            File.WriteAllBytes(save, invalid);
            Join(null);
            Check(gear == 0 && bag[3] == 7, "invalid edit height rejected");
            File.WriteAllBytes(backup, broken);
            bool refused = false;
            try { Join(null); } catch (InvalidDataException) { refused = true; }
            Check(refused && !saved && edits.Count == 0 && gear == 0 && bag[3] == 0 &&
                  Net.Hex(File.ReadAllBytes(save)) == Net.Hex(invalid) &&
                  Net.Hex(File.ReadAllBytes(backup)) == Net.Hex(broken),
                  "two invalid records stop entry without changing either file or game state");
        } finally {
            folder = original;
            ResetPlay();
        }
    }
}
