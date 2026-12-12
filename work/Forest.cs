using System;

// Presentation only. The host and the player still use TerrainGen for every solid block.
partial class Grove {
    static readonly double[] sunbeams = new double[1280];
    static readonly double[] canopy = CanopyLight();
    static double rain, flame;

    static double[] CanopyLight() {
        // Periodic, world-space pools of light under the canopy.
        var table = new double[256 * 256];
        for (int z = 0; z < 256; z++) for (int x = 0; x < 256; x++) {
            double u = x * Math.PI / 128, v = z * Math.PI / 128;
            double n = .42 * Math.Sin(5 * u + 3 * v) + .33 * Math.Sin(9 * v - 6 * u) +
                       .18 * Math.Cos(15 * u + 11 * v) + .13 * Math.Sin(19 * v - 16 * u);
            table[x + 256 * z] = .65 + .82 * Math.Max(0, n + .19);
        }
        return table;
    }

    static void ForestLight() {
        rain = Wet;
        flame = 1 + .055 * Math.Sin(Clock * 8) + .04 * Math.Sin(Clock * 17);
        skyR = (int)(19 + day * (100 - 34 * rain));
        skyG = (int)(43 + day * (153 - 34 * rain));
        skyB = (int)(74 + day * (145 - 28 * rain));
        for (int i = 0; i < W; i++) {
            double a = angle + Math.Atan((i - W * .5) * 1.65 / W);
            double sun = Math.Max(0, Math.Cos(a + .24));
            double beam = .44 * Math.Sin(31 * a) + .28 * Math.Cos(69 * a) + .18 * Math.Sin(141 * a);
            sunbeams[i] = (.86 + .34 * sun * sun * sun + .20 * Math.Max(0, beam)) * (.94 + rain * .06);
        }
    }

    // Low contrast in the distance, cool sky light in the shade and warm fire light nearby.
    static int ForestColor(int col, double light, double glow, double distance, int column) {
        double density = distance * (.042 + .012 * rain);
        double transmit = 1 / (1 + density * density);
        double fog = (1 - transmit) * sunbeams[column];
        light *= transmit;
        glow *= flame * transmit;
        return RGB((col >> 16) * (light * (.82 - .27 * rain) + .19 * glow) + skyR * fog + 51 * glow,
                   ((col >> 8) & 255) * (light * (.95 - .15 * rain) + .09 * glow) + skyG * fog + 19 * glow,
                   (col & 255) * (light * 1.05 + .035 * glow) + skyB * fog + 8 * transmit + 4 * glow);
    }

    static int BonfireColor(int side, int u, int v, int noise) {
        int edge = Math.Min(u, 15 - u);
        if (side == 1) {
            int rim = Math.Min(edge, Math.Min(v, 15 - v));
            return rim == 0 ? 0x713c30 : rim <= 2 ? 0xd25c29 : rim <= 4 ? 0xffb02f : 0xffec92;
        }
        if (v < 4) return v == 3 || v == 0 ? 0x482937 : u % 5 == 0 ? 0x754037 : 0x9b492c;
        if (edge == 0 || v == 15) return 0x74362e;
        int height = v + Math.Abs(u - 8) / 2 + noise % 4;
        return height < 11 ? 0xffed8a : height < 15 ? 0xffb42e : 0xf26027;
    }

    static int Blend(int a, int b, int opacity) {
        int left = 256 - opacity;
        return (int)((((uint)(a & 0xff00ff) * left + (uint)(b & 0xff00ff) * opacity) >> 8) & 0xff00ff)
             | ((((a & 0xff00) * left + (b & 0xff00) * opacity) >> 8) & 0xff00);
    }

    // Distant silhouettes fade out before entering the interactive part of the forest.
    // Project each horizontal slice at its actual height, also when looking up or down.
    static void ForestBackdrop() {
        int gx = (int)Math.Floor(eyeX / 14), gz = (int)Math.Floor(eyeZ / 14);
        double scale = W / 1.65;
        for (int i = gx - 7; i <= gx + 7; i++) for (int k = gz - 7; k <= gz + 7; k++) {
            int h = Hash(i, k);
            double x = i * 14 + (h & 255) * .049, z = k * 14 + ((h >> 8) & 255) * .049;
            double dx = x - eyeX, dz = z - eyeZ, distance = Math.Sqrt(dx * dx + dz * dz);
            double ahead = dx * si + dz * co, across = dx * co - dz * si;
            if (ahead < 6 || distance < 22 || distance > 96 || Math.Abs(across) > ahead + 22) continue;
            double floor = Terrain((int)Math.Floor(x), (int)Math.Floor(z));
            double height = 46 + ((h >> 19) & 31), radius = 1.25 + ((h >> 16) & 7) * .34;
            double opacity = Math.Min(1, (distance - 22) / 13) * (1 - (distance - 22) / 76);
            int bark = RGB(skyR * .2, skyG * .32, skyB * .43);
            for (int j = 0; j < B; j++) {
                double v = (B * .5 - j) / scale, forward = cp - sp * v;
                if (forward <= .06) continue;
                double d = ahead / forward, y = eyeY + d * (sp + v * cp) - floor;
                if (y < 0 || y > height) continue;
                double root = Math.Max(0, 1 - y / 7);
                double r = radius * (1 - .47 * y / height + .65 * root * root) * scale / d;
                double center = W * .5 + (across + y * ((h % 9) - 4) * .012) * scale / d;
                int start = Math.Max(0, (int)(center - r)), end = Math.Min(W - 1, (int)(center + r));
                int alpha = (int)(opacity * 240 * Math.Min(1, Math.Min(y / 6, (height - y) / 5)));
                for (int u = start; u <= end; u++) {
                    int id = j * W + u;
                    if (depth[id] <= d) continue;
                    int a = u < center - r * .65 ? alpha * 3 / 4 : alpha;
                    pixels[id] = Blend(pixels[id], bark, a);
                }
            }
        }
    }

    // A small depth-tested pool of light, with a bright center and a soft edge.
    static void Spark(P3 p, double radius, int color, double power) {
        int x = (int)p.x, y = (int)p.y;
        if (p.d <= .3 || x < 0 || y < 0 || x >= W || y >= B || depth[y * W + x] < p.d - .04) return;
        int r = (int)Math.Ceiling(radius);
        double inv = 1 / (radius * radius);
        for (int j = Math.Max(0, y - r); j <= Math.Min(B - 1, y + r); j++)
        for (int i = Math.Max(0, x - r); i <= Math.Min(W - 1, x + r); i++) {
            int id = j * W + i;
            if (depth[id] < p.d - .04) continue;
            double t = ((j - y) * (j - y) + (i - x) * (i - x)) * inv;
            if (t >= 1) continue;
            double f = power * (1 - t) * (1 - t) / (1 + 26 * t);
            int c = pixels[id];
            pixels[id] = RGB((c >> 16) + f * (color >> 16), ((c >> 8) & 255) + f * ((color >> 8) & 255),
                             (c & 255) + f * (color & 255));
        }
    }

    static void Meadow() {
        int originX = (int)Math.Floor(eyeX), originZ = (int)Math.Floor(eyeZ);
        double time = Clock, light = .28 + .72 * day;
        int grass = RGB(40 * light, 114 * light, 103 * light);
        int tip = RGB(81 * light, 177 * light, 155 * light);
        for (int x = originX - 15; x <= originX + 15; x++) for (int z = originZ - 15; z <= originZ + 15; z++) {
            double dx = x + .5 - eyeX, dz = z + .5 - eyeZ;
            if (dx * dx + dz * dz > 225 || dx * si + dz * co < -1) continue;
            int y = Terrain(x, z) + 1;
            if (vox[I(x, y - 1, z)] != 6 || vox[I(x, y, z)] != 0) continue;
            P3 center = ScreenAt(x + .5, y + .35, z + .5);
            if (center.d <= .15 || center.x < -W * .4 || center.x > W * 1.4) continue;
            int h = Hash(x, z), mesh = h % 7;
            double wind = Math.Sin(time * 1.7 + x * .65 + z * .7);
            if (mesh == 0) {
                double phase = time * .85 + h % 113;
                P3 fly = ScreenAt(x + .5 + Math.Sin(phase) * .54, y + .76 + Math.Sin(phase * 1.7) * .4,
                                  z + .5 + Math.Cos(phase) * .55);
                Spark(fly, Math.Max(2, Math.Min(W * .026, W * .054 / center.d)), 0xffdf68,
                      1.15 + .8 * Math.Sin(phase * 2));
            }
            double sway = .06 + .18 * wind;
            for (int n = 0; n < 14; n++) {
                int sample = Hash(h, n);
                P3 p = ScreenAt(x + (sample & 255) / 256.0, y, z + ((sample >> 8) & 255) / 256.0);
                if (p.d < .55 || p.x < 0 || p.x >= W || p.y < 0 || p.y > B * 1.25) continue;
                int size = (int)(W * (.035 + ((sample >> 16) & 7) * .011) / p.d);
                double bend = sway + (sample % 13 - 6) * .047;
                for (int j = 0; j < size; j++) {
                    int u = (int)(p.x + j * bend), v = (int)p.y - j;
                    if (u < 0 || u >= W || v < 0 || v >= B) continue;
                    int id = v * W + u;
                    if (depth[id] >= p.d - .04) pixels[id] = Blend(pixels[id], j > size * .7 ? tip : grass, 148);
                }
                if (mesh <= 2 && n < 3 && size > 0) {
                    p.x += size * bend; p.y -= size;
                    Spark(p, Math.Max(1.4, size * .45), 0x54cdfa, .8 + .18 * wind);
                }
            }
        }
        if (hasFire) for (int j = 0; j < 16; j++) {
            double t = (time * .64 + j * .39) % 1;
            var ember = ScreenAt(fx + .5 + Math.Sin(j * 3.8 + time) * .32, fy + .9 + t * 1.46,
                                 fz + .5 + Math.Cos(j * 1.9 + t) * .35);
            if (ember.d > .2) Spark(ember, Math.Max(2, Math.Min(.025 * W, W * .04 / ember.d)), 0xff9134, (1 - t) * 2);
        }
    }
}
