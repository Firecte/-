using System;
using System.Collections.Generic;
using System.IO;

partial class Grove {
    const int LootMarker = 0x1458;
    const int LootBytes = 8 * sizeof(int) + sizeof(byte);
    static bool recoveredSave;

    static void Save() {
        try {
            Directory.CreateDirectory(Path.GetDirectoryName(save));
            string temp = save + ".tmp";
            using (var w = new BinaryWriter(File.Create(temp))) {
                // Version 104 keeps the 103 layout but uses the longer calendar.
                w.Write(104); w.Write(seed);
                w.Write(X); w.Write(Y); w.Write(Z); w.Write(angle); w.Write(pitch);
                w.Write(age); w.Write(life); w.Write(heat);
                w.Write(pim); w.Write(berries); w.Write(round); w.Write(offer); w.Write(next);
                foreach (int item in bag) w.Write(item);
                w.Write(gear); w.Write((byte)toolMode);
                w.Write(link == null ? edits.Count : 0);
                if (link == null) foreach (var edit in edits) {
                    w.Write(edit.Key);
                    w.Write(edit.Value);
                }
                w.Write(LootMarker); w.Write(goal);
                w.Write(rabbitMeat); w.Write(foxMeat); w.Write(fluff); w.Write(pelts);
                w.Write(roast); w.Write(stew); w.Write(lining); w.Write(quail); w.Write(skewers);
            }
            // The first replacement after recovery must not rotate a bad file over .bak.
            if (File.Exists(save)) File.Replace(temp, save, save + (recoveredSave ? ".damaged.bak" : ".bak"));
            else File.Move(temp, save);
            recoveredSave = false;
            saved = true;
        } catch (IOException) {
            Note("저장 실패 · 디스크 공간과 파일 사용 상태를 확인하세요");
        } catch (UnauthorizedAccessException) {
            Note("저장 실패 · 폴더 접근 권한을 확인하세요");
        }
    }

    enum RecordState { Missing, Invalid, Loaded }

    static RecordState ReadCandidate(string path) {
        try {
            ReadWorld(path);
            return RecordState.Loaded;
        } catch (FileNotFoundException) {
            return RecordState.Missing;
        } catch (DirectoryNotFoundException) {
            return RecordState.Missing;
        } catch (EndOfStreamException) {
            return RecordState.Invalid;
        } catch (InvalidDataException) {
            return RecordState.Invalid;
        }
    }

    static void LoadProgress() {
        RecordState primary = ReadCandidate(save);
        if (primary == RecordState.Loaded) return;
        RecordState backup = ReadCandidate(save + ".bak");
        if (backup == RecordState.Loaded) {
            recoveredSave = true;
            Note("백업에서 개인 기록을 복구했습니다.");
        } else if (primary != RecordState.Missing || backup != RecordState.Missing) {
            throw new InvalidDataException("개인 기록을 열 수 없습니다. 원본과 .bak을 보관하고 별도 백업을 확인하세요.");
        }
    }

    static void RequireRecord(bool valid) {
        if (!valid) throw new InvalidDataException();
    }

    static int ReadCount(BinaryReader r) {
        int value = r.ReadInt32();
        RequireRecord(value >= 0);
        return value;
    }

    static bool ReadFlag(BinaryReader r) {
        byte value = r.ReadByte();
        RequireRecord(value <= 1);
        return value == 1;
    }

    static void ReadWorld(string path) {
        using (var r = new BinaryReader(File.OpenRead(path))) {
            // Parse into locals. A rejected 102 record must not contaminate a 101 fallback.
            int version = r.ReadInt32();
            RequireRecord(version == 101 || version == 102 || version == 103 || version == 104);
            int worldSeed = r.ReadInt32();
            RequireRecord(link == null || worldSeed == 4589 + link.realm * 1417);
            double x = r.ReadDouble(), y = r.ReadDouble(), z = r.ReadDouble();
            double heading = r.ReadDouble(), tilt = r.ReadDouble(), time = r.ReadDouble();
            double health = r.ReadDouble(), warmth = r.ReadDouble();
            RequireRecord(Math.Abs(x) <= 1000000 && Math.Abs(z) <= 1000000 && y >= 0 && y <= 78.25);
            RequireRecord(Math.Abs(heading) <= double.MaxValue && Math.Abs(tilt) <= 1.52);
            RequireRecord(time >= 0 && time <= int.MaxValue && health >= 0 && health <= 100 &&
                          warmth >= 0 && warmth <= 100);

            int balance = ReadCount(r), fruit = ReadCount(r), turns = ReadCount(r);
            bool available = ReadFlag(r);
            double bonus = r.ReadDouble();
            RequireRecord(bonus >= 0 && bonus <= int.MaxValue);
            int[] items = new int[7];
            for (int i = 0; i < (version == 101 ? 6 : 7); i++) items[i] = ReadCount(r);
            byte tools = 0, selected = 0;
            if (version >= 102) {
                tools = r.ReadByte();
                selected = r.ReadByte();
                RequireRecord(tools <= 3 && selected <= 3);
            }

            int count = ReadCount(r);
            RequireRecord(link == null || count == 0);
            long remaining = r.BaseStream.Length - r.BaseStream.Position - count * 9L;
            // 1.2 and 1.3 end at the edits. 1.4 always writes the complete loot section.
            RequireRecord(version>=103 ? remaining==LootBytes+8 : remaining==0 || (version==102 && remaining==LootBytes));
            var changes = new Dictionary<long, byte>();
            for (int i = 0; i < count; i++) {
                long key = r.ReadInt64();
                byte material = r.ReadByte();
                int a = (int)(key >> 32) - 2000000, c = (int)((key >> 8) & 0xffffff) - 2000000;
                RequireRecord(Block.ValidEdit(a, (byte)key, c, material) && !changes.ContainsKey(key));
                changes.Add(key, material);
            }
            int tracked = -1;
            int bird = 0, sticks = 0;
            int rabbit = 0, fox = 0, fur = 0, leather = 0, cooked = 0, soup = 0;
            bool insulated = false;
            if (remaining != 0) {
                RequireRecord(r.ReadInt32() == LootMarker);
                tracked = r.ReadInt32();
                RequireRecord(tracked >= -1 && tracked < recipes.Length);
                rabbit = ReadCount(r); fox = ReadCount(r); fur = ReadCount(r);
                leather = ReadCount(r); cooked = ReadCount(r); soup = ReadCount(r);
                insulated = ReadFlag(r);
                if(version>=103){bird=ReadCount(r);sticks=ReadCount(r);}
            }

            if(version<104){
                double remainingBonus=Math.Max(0,bonus-time);
                time=SunCycle.FromLegacy(time);
                bonus=time+remainingBonus;
                RequireRecord(time<=int.MaxValue&&bonus<=int.MaxValue);
            }
            if (version == 101 && !File.Exists(save + ".v12")) File.Copy(path, save + ".v12");
            seed = worldSeed; X = x; Y = y; Z = z; angle = heading; pitch = tilt;
            age = time; life = health; heat = warmth;
            pim = balance; berries = fruit; round = turns; offer = available; next = bonus;
            bag = items; gear = tools; toolMode = selected; goal = tracked;
            EmptyLoot();
            quail=bird;skewers=sticks;
            rabbitMeat = rabbit; foxMeat = fox; fluff = fur; pelts = leather;
            roast = cooked; stew = soup; lining = insulated;
            if (Dead) LosePossessions();
            edits = changes;
            FreshWild();
            saved = true;
            cx = int.MinValue;
        }
    }
}
