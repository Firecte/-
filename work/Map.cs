using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Threading.Tasks;

partial class Grove {
    const int MapRadius = 240, MapSize = MapRadius * 2 + 1;
    static Bitmap terrainMap;
    static int mapX, mapZ, mapSeed;

    // A tile per world column. Only immutable terrain is cached, never the live markers.
    static void PrepareMap() {
        int x = (int)Math.Floor(X), z = (int)Math.Floor(Z);
        if (terrainMap != null && x == mapX && z == mapZ && mapSeed == seed) return;
        const int stride = MapSize + 2;
        var heights = new int[stride * stride];
        var rgb = new int[MapSize * MapSize];
        Parallel.For(0, stride, row => {
            for (int col = 0; col < stride; col++)
                heights[row * stride + col] = Terrain(x + col - MapRadius - 1, z + MapRadius + 1 - row);
        });
        for (int row = 0; row < MapSize; row++) for (int col = 0; col < MapSize; col++) {
            int i = (row + 1) * stride + col + 1, h = heights[i];
            int slope = heights[i + 1] - heights[i - 1] + heights[i + stride] - heights[i - stride];
            double light = 1 + Math.Max(-.36, Math.Min(.3, slope * .064));
            if (h > 17 && h % 5 == 0 && (heights[i - 1] < h || heights[i - stride] < h)) light *= .82;
            double snow = Math.Min(1, Math.Max(0, (h - 32) / 13.0));
            rgb[row * MapSize + col] = h <= 16 ? RGB(15, 50 + h * 3, 85 + h * 4) :
                h == 17 ? 0x9bac85 : RGB((15 + h * 1.4 + snow * 142) * light,
                    (58 + h * 2.15 + snow * 68) * light, (64 + h * 1.55 + snow * 87) * light);
        }
        if (terrainMap == null) terrainMap = new Bitmap(MapSize, MapSize, PixelFormat.Format32bppRgb);
        var data = terrainMap.LockBits(new Rectangle(0, 0, MapSize, MapSize),
            ImageLockMode.WriteOnly, PixelFormat.Format32bppRgb);
        try { Marshal.Copy(rgb, 0, data.Scan0, rgb.Length); }
        finally { terrainMap.UnlockBits(data); }
        mapX = x; mapZ = z; mapSeed = seed;
    }

    static void MapPage(Graphics g) {
        PrepareMap();
        Box(g, dark, 300, 40, 680, 640);
        Box(g, teal, 300, 40, 680, 4);
        TextAt(g, "주변 지도", 340, 60, 24, white);
        TextAt(g, "X " + mapX + "    Z " + mapZ + "      +Z ↑", 635, 66, 17, teal);
        TextAt(g, "M  닫기", 862, 66, 17, gold);
        Box(g, slate, 396, 106, 489, 489);
        g.DrawImage(terrainMap, 400, 110, MapSize, MapSize);
        using (var pen = new Pen(Color.FromArgb(32, white))) {
            for (int d = -180; d <= 180; d += 60) {
                g.DrawLine(pen, 640 + d, 110, 640 + d, 590);
                g.DrawLine(pen, 400, 350 + d, 880, 350 + d);
            }
        }
        for (int x = 10 + 256 * ((mapX - 10) >> 8); x <= mapX + MapRadius; x += 256)
        for (int z = 28 + 256 * ((mapZ - 28) >> 8); z <= mapZ + MapRadius; z += 256) {
            if (x < mapX - MapRadius || z < mapZ - MapRadius) continue;
            int u = 640 + x - mapX, v = 350 - z + mapZ;
            Box(g, dark, u - 5, v - 5, 11, 11);
            Box(g, Color.Salmon, u - 3, v - 3, 7, 7);
        }
        foreach (var entry in edits) if (entry.Value == 5) {
            int x = (int)(entry.Key >> 32) - 2000000 - mapX;
            int z = (int)((entry.Key >> 8) & 0xffffff) - 2000000 - mapZ;
            if (Math.Abs(x) <= MapRadius && Math.Abs(z) <= MapRadius) {
                Box(g, dark, 636 + x, 346 - z, 9, 9);
                Box(g, Color.Orange, 638 + x, 348 - z, 5, 5);
            }
        }
        Friends(g);
        Box(g, dark, 634, 344, 13, 13);
        Box(g, white, 637, 347, 7, 7);
        using (var pen = new Pen(white, 2)) g.DrawLine(pen, 640, 350, 640 + (float)Math.Sin(angle) * 16,
            350 - (float)Math.Cos(angle) * 16);
        string[] legends = { "내 위치", "동료", "전망탑", "모닥불" };
        Color[] markers = { white, Color.Aquamarine, Color.Salmon, Color.Orange };
        for (int i = 0; i < legends.Length; i++) {
            Box(g, markers[i], 406 + i * 126, 629, 9, 9);
            TextAt(g, legends[i], 422 + i * 126, 620, 17, white);
        }
    }
}
