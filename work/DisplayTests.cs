using System;
using System.IO;
using System.Drawing;
using System.Windows.Forms;

partial class Grove {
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
        angle = -.22; pitch = -.064; age = 65; next = 90;
        third = true;
        Put(1, 25, 2, 5);
        Fire();
        Shot("grove-rain");
        bmp.Save("grove-landscape.png", ImageFormatForTest());
        age = 132; next = 150;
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
