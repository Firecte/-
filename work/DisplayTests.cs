using System;
using System.IO;
using System.Drawing;
using System.Windows.Forms;

partial class Grove {
    static void SunCycleTests() {
        Check(SunCycle.Day == 720 && SunCycle.Period == 1200 &&
            !SunCycle.IsNight(719.99) && SunCycle.IsNight(720) &&
            SunCycle.IsNight(1199.99) && !SunCycle.IsNight(1200), "12-minute day and 8-minute night");
        Check(SunCycle.Status(0).EndsWith("12:00") && SunCycle.Status(720).EndsWith("08:00") &&
            SunCycle.Status(2400).StartsWith("3일차"), "period countdown and day rollover");
        Check(SunCycle.FromLegacy(110) == SunCycle.Day && SunCycle.FromLegacy(180) == SunCycle.Period &&
            Math.Abs(SunCycle.Phase(SunCycle.FromLegacy(180 + 152.5)) - 152.5) < .000001, "legacy day and night positions");
        Check(SunCycle.Light(240) == 1 && SunCycle.Light(900) == 0 &&
            SunCycle.Light(691) > SunCycle.Light(720) && SunCycle.Light(1180) < SunCycle.Light(1200) &&
            Math.Abs(SunCycle.Light(1199.999) - SunCycle.Light(1200)) < .001, "dusk and dawn blend into adjacent days");
        link = null; ResetPlay(); Stream(); mode = 1; SetPixels(1280);
        X = .5; Y = 36; Z = .5; angle = .15; pitch = .09;
        age = 58; next = 88; Shot("sunrise");
        age = 190; next = 220; Shot("sun-day");
        int clearDay = ForestColor(0x8799ac,1,0,2,W/2);
        angle = Math.PI - .13; pitch = .075; age = 675; next = 705; Shot("sunset");
        angle = .15; pitch = .09; age = SunCycle.Day + 39; next = age + 30; Shot("moon-night");
        int clearNight = ForestColor(0x8799ac,.215,0,2,W/2);
        int firelight = ForestColor(0x8799ac,.215,.9,2,W/2);
        Check((clearNight & 255) > (clearNight >> 16) &&
              (clearDay >> 16) > (clearNight >> 16) * 3 &&
              (firelight >> 16) > (clearNight >> 16) * 2, "bright ground, cool night and fire contrast");
        int brightPixels = 0;
        for (int j = 0; j < W*B; j++) if (depth[j] > 998 && (pixels[j] >> 16) > 155) brightPixels++;
        Check(brightPixels > 100, "moon and stars appear in clear sky");
        ResetPlay();
    }

    static void DisplayTests() {
        link = null;
        ResetPlay();
        mode = 1;
        Stream(); Wildlife(0);
        var rabbit = fauna.Find(c => c.kind == 1);
        AimAt(rabbit);
        using (var game = new Grove()) {
            game.Mode(6);
            for (int i = 1; i < Preferences.resolutions.Length; i++) {
                game.OptionDown(490 + i * 142, 551);
                int width = Preferences.resolutions[i];
                Check(W == width && B == width * 9 / 16 && bmp.Size == new Size(W, B) &&
                      Quarry() == rabbit && actorPixels.Length >= W * B && depth.Length >= W * B,
                      "aim and depth at " + W + "x" + B);
            }
            Shot("display");
            game.Adapt(1); game.Adapt(1);
            Check(W == 1280, "fixed resolution survives frame drops");
            Preferences.resolution = 0; Preferences.Load();
            Check(Preferences.resolution == 1280 && Preferences.values[4] == 72,
                  "graphics preference coexists with 1.4 audio settings");
            game.OptionDown(504, 550);
            Check(Preferences.resolution == 0 && W == 768, "adaptive mode starts at 768x432");
            game.Adapt(10); game.Adapt(10);
            Check(W == 640, "adaptive resolution steps down");
            for (int i = 0; i < 18; i++) game.Adapt(60);
            Check(W == 960, "adaptive resolution climbs above old ceiling");
            File.WriteAllText(Path.Combine(Net.root, "resolution.txt"), "999999");
            Preferences.Load();
            Check(Preferences.resolution == 0, "unsupported resolution falls back to auto");
            game.OptionDown(242, 614);
            Check(W == 768 && Preferences.resolution == 0, "reset display defaults");
        }
        SetPixels(1280);
        mode = 1;
        angle = -.22; pitch = -.064; age = SunCycle.FromLegacy(65); next = age + 25;
        third = true;
        Put(1, 25, 2, 5);
        Fire();
        Shot("grove-rain");
        bmp.Save("grove-landscape.png", ImageFormatForTest());
        age = SunCycle.FromLegacy(132); next = age + 18;
        Shot("grove-night");
        mode = 4;
        Put(-18, Terrain(-18, 57) + 1, 57, 5);
        Shot("grove-map");
        Bitmap cache = terrainMap;
        PrepareMap();
        Check(cache == terrainMap && terrainMap.Width == 481 && terrainMap.Height == 481 &&
              mapX == 0 && mapZ == 0, "detailed surrounding map");
        // The same terrain cell must keep its height shading when the player moves.
        Color summit = terrainMap.GetPixel(240 - 18, 240 - 57);
        Color lake = terrainMap.GetPixel(240, 240 - 30);
        Check(summit.R > lake.R && lake.B > lake.G, "map distinguishes the summit from the lake");
        X = -17.3; Z = 28.7;
        PrepareMap();
        Check(mapX == -18 && mapZ == 28 && terrainMap.GetPixel(240, 240 - 29) == summit,
              "map follows negative coordinates");
        ResetPlay();
    }
}
