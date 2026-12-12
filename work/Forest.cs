using System;

// Presentation only. The host and the player still use TerrainGen for every solid block.
partial class Grove {
    static readonly double[] sunbeams = new double[1280];
    static readonly double[] canopy = CanopyLight();
    static double rain, flame;
    static double tintR, tintG, tintB, twilight, twilightBlue, skyTime;
    static double zenithR, zenithG, zenithB, sunX, sunY, sunZ;
    static int drift;
    static double driftFraction;
    static readonly byte[] cloudField = Clouds();
    struct Star {
        public double x, y, z, offset;
        public int color;
    }
    static readonly Star[] stars = NightSky();

    // Tileable, softly layered cloud silhouettes. Build once for cheap per-ray sampling.
    static byte[] Clouds() {
        var shape = new double[256 * 256];
        var random = new Random(1288);
        for (int size = 32; size >= 2; size >>= 1) {
            int cells = 256 / size;
            var knots = new double[cells * cells];
            for (int j = 0; j < knots.Length; j++) knots[j] = random.NextDouble() - .5;
            double amplitude = 210 * Math.Pow(size / 32.0, .72);
            for (int y = 0; y < 256; y++) for (int x = 0; x < 256; x++) {
                int row = y / size * cells, row2 = (row + cells) % knots.Length;
                int a = x / size, b = (a + 1) % cells;
                double u = (x % size) / (double)size, v = (y % size) / (double)size;
                u *= u * (3 - 2 * u); v *= v * (3 - 2 * v);
                shape[x + y * 256] += amplitude * Mix(Mix(knots[row+a], knots[row+b], u),
                                                      Mix(knots[row2+a], knots[row2+b], u), v);
            }
        }
        var result = new byte[shape.Length];
        for (int i = 0; i < shape.Length; i++)
            result[i] = (byte)Math.Min(255, Math.Max(0, 128 + shape[i]));
        return result;
    }

    static Star[] NightSky() {
        var random = new Random(40607);
        var field = new Star[1350];
        for (int i = 0; i < field.Length; i++) {
            double a = random.NextDouble() * Math.PI * 2, y = .06 + .94 * random.NextDouble();
            double r = Math.Sqrt(1 - y * y);
            field[i] = new Star {x = r * Math.Sin(a), z = r * Math.Cos(a), y = y,
                color = i % 6 == 0 ? 0xffd5ac : i % 5 == 0 ? 0x96ccff : 0xe3f2ff,
                offset = 6.28 * random.NextDouble()};
        }
        return field;
    }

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
        skyTime = Clock;
        rain = Wet;
        double t = skyTime % SunCycle.Period;
        double arc = Math.PI * (t < SunCycle.Day ? t / SunCycle.Day :
            1 + (t - SunCycle.Day) / (SunCycle.Period - SunCycle.Day)) + .12;
        double east = Math.Cos(arc), pole = Math.Sin(arc);
        // Tilt the orbit off the zenith. The moon is on the opposite side of this arc.
        sunX = -.28 * east + .5184 * pole;
        sunY = Math.Sqrt(1 - .54 * .54) * pole;
        sunZ = .96 * east + .1512 * pole;
        double progress = (skyTime * 1.3) % 256;
        drift = (int)progress;
        driftFraction = progress - drift;
        double untilHorizon = Math.Min(Math.Min(t, SunCycle.Period - t), Math.Abs(t - SunCycle.Day));
        twilight = Math.Max(0, 1 - untilHorizon / (t < SunCycle.Day ? 108 : 52));
        twilight *= twilight * (3 - 2 * twilight);
        twilightBlue = twilight * (1 - .63 * day);
        flame = (1.09 + .41 * (1 - day)) * (1 + .067 * Math.Sin(skyTime * 8) + .045 * Math.Sin(skyTime * 17));
        // Light from the sky, directional scattering and the fire each have their own tint.
        tintR = .61 + .37 * day - .31 * rain + .24 * twilight;
        tintG = .85 + .18 * day - .17 * rain - .14 * twilight;
        tintB = 1.53 - .57 * day + .08 * rain - .19 * twilight;
        skyR = (int)Mix(27 + day * 139 - 42 * rain, 251, twilight);
        skyG = (int)Mix(47 + day * 176 - 70 * rain, 132, twilight);
        skyB = (int)Mix(89 + day * 160 - 65 * rain, 85, twilight);
        zenithR = 5 + day * 40 + rain * 41 + 38 * twilightBlue;
        zenithG = 10 + day * 128 - 7 * rain - 10 * twilight;
        zenithB = 39 + day * 177 - 45 * rain;
        for (int i = 0; i < W; i++) {
            double a = angle + Math.Atan((i - W * .5) * 1.65 / W);
            double sun = Math.Max(0, Math.Sin(a) * sunX + Math.Cos(a) * sunZ);
            double beam = .44 * Math.Sin(31 * a) + .28 * Math.Cos(69 * a) + .18 * Math.Sin(141 * a);
            sunbeams[i] = .81 + .07 * day + .17 * sun * sun * sun + .13 * day * Math.Max(0, beam);
        }
    }

    static int CloudAt(double x, double y, double z) {
        double horizon = 70 / (y + .048);
        int u = (int)Math.Floor(x * horizon) + drift;
        int v = (int)Math.Floor(z * horizon);
        int row = (v & 255) << 8;
        return (int)Mix(cloudField[(u & 255)+row],cloudField[((u+1) & 255)+row],driftFraction);
    }

    static int SkyColor(double dx, double dy, double dz, int column) {
        double q = 1 / Math.Sqrt(dx * dx + dy * dy + dz * dz);
        double x = dx * q, y = Math.Max(0, dy * q), z = dz * q;
        double elevation = y * (2 - y);
        double r = Mix(skyR, zenithR, elevation), g = Mix(skyG, zenithG, elevation),
               b = Mix(skyB, zenithB, elevation);
        double violet = twilight * elevation * (1 - elevation);
        r += 69 * violet; b += 138 * violet;
        double axis = x * sunX + dy * q * sunY + z * sunZ;
        double gap = Math.Max(0, 1 - Math.Abs(axis));
        bool sun = axis > 0;
        double halo = 1 / (1 + 96 * gap) + .32 / (1 + 8 * gap);
        if (sun) {
            halo *= 1 - .65 * rain;
            r += 119 * halo; g += 74 * halo; b += 27 * halo;
            if (gap < .00135) { r = 255; g = 252; b = 212; }
        } else {
            r += 42 * halo; g += 67 * halo; b += 98 * halo;
            if (gap < .00164) {
                // A few soft lunar seas in the same fixed world-space texture as the sky.
                int tile = ((int)((x + z * .6) * 110) & 15) + 256 * ((int)((y - z * .48) * 116) & 15);
                int crater = cloudField[tile + 127 * 256 + 78] > 128 ? 23 : 0;
                r = 226 - crater; g = 248 - crater; b = 255 - crater / 2;
            }
        }
        if (y > .025) {
            int cloud = CloudAt(x,y,z);
            double depthInCloud = cloud - 159 + 52 * rain;
            if (depthInCloud > 0) {
                double cover = Math.Min(.88, depthInCloud / 41) * Math.Min(1, (y - .025) * 7)
                    * (.63 + .37 * day) * Math.Min(1, .24 + 45 * gap);
                double rim = Math.Max(0, 1 - depthInCloud / 54);
                r = Mix(r, 34 + 193 * day + 33 * rim + twilight * 89 - 59 * rain, cover);
                g = Mix(g, 46 + 188 * day + 22 * rim + twilight * 24 - 58 * rain, cover);
                b = Mix(b, 85 + 157 * day + 15 * rim + twilight * 8 - 48 * rain, cover);
            }
        }
        return RGB(r,g,b);
    }

    static void Starlight() {
        if (day > .65) return;
        double night = 1 - day / .65;
        for (int i = 0; i < stars.Length; i++) {
            Star s = stars[i];
            if (s.x * sunX + s.y * sunY + s.z * sunZ < -.998) continue;
            P3 p = ScreenAt(eyeX + s.x * 160, eyeY + s.y * 160, eyeZ + s.z * 160);
            int px = (int)p.x, py = (int)p.y;
            if (p.d < 1 || px < 1 || py < 1 || px >= W-1 || py >= B-1) continue;
            int at = py * W + px;
            if (depth[at] < 998) continue;
            double light = night * (.75 + .23 * Math.Sin(skyTime * 1.42 + s.offset))
                * Math.Min(1,s.y*4) * (CloudAt(s.x,s.y,s.z) > 166 ? .19 : 1);
            pixels[at] = Blend(pixels[at],s.color,(int)(224 * light));
            if (i % 4 != 0) continue;
            for (int k = -1; k <= 1; k += 2) {
                if (depth[at+k] > 998) pixels[at+k] = Blend(pixels[at+k],s.color,(int)(148 * light));
                if (depth[at+k*W] > 998) pixels[at+k*W] = Blend(pixels[at+k*W],s.color,(int)(148 * light));
                if (i%20==0 && px>2&&px<W-3&&py>2&&py<B-3) {
                    if (depth[at+2*k] > 998) pixels[at+2*k] = Blend(pixels[at+2*k],s.color,(int)(77 * light));
                    if (depth[at+2*k*W] > 998) pixels[at+2*k*W] = Blend(pixels[at+2*k*W],s.color,(int)(77 * light));
                }
            }
        }
    }

    // Low contrast in the distance, cool sky light in the shade and warm fire light nearby.
    static int ForestColor(int col, double light, double glow, double distance, int column) {
        double density = distance * (.031 + .016 * rain + .007 * (1 - day));
        double transmit = 1 / (1 + density * density);
        double fog = (1 - transmit) * sunbeams[column];
        light *= transmit;
        glow *= flame * transmit;
        return RGB((col >> 16) * (light * tintR + .19 * glow) + skyR * fog + 51 * glow,
                   ((col >> 8) & 255) * (light * tintG + .09 * glow) + skyG * fog + 22 * glow,
                   (col & 255) * (light * tintB + .035 * glow) + skyB * fog + 7 * transmit + 5 * glow);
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
        Starlight();
        int gx = (int)Math.Floor(eyeX / 14), gz = (int)Math.Floor(eyeZ / 14);
        double scale = W / 1.65;
        for (int i = gx - 7; i <= gx + 7; i++) for (int k = gz - 7; k <= gz + 7; k++) {
            int h = Hash(i, k);
            double x = i * 14 + (h & 255) * .049, z = k * 14 + ((h >> 8) & 255) * .049;
            double dx = x - eyeX, dz = z - eyeZ, distance = Math.Sqrt(dx * dx + dz * dz);
            double ahead = dx * si + dz * co, across = dx * co - dz * si;
            if (ahead < 6 || distance < 22 || distance > 96 || Math.Abs(across) > ahead + 22) continue;
            double floor = Terrain((int)Math.Floor(x), (int)Math.Floor(z));
            if (floor < 16) continue;
            double height = 12 + ((h >> 19) & 31) * .43, radius = 2.2 + ((h >> 16) & 7) * .33;
            double opacity = Math.Min(1, (distance - 22) / 13) * (1 - (distance - 22) / 76);
            int bark = RGB(skyR * .26, skyG * .31, skyB * .38);
            int needles = RGB(skyR * .16, skyG * .39, skyB * .41);
            for (int j = 0; j < B; j++) {
                double v = (B * .5 - j) / scale, forward = cp - sp * v;
                if (forward <= .06) continue;
                double d = ahead / forward, y = eyeY + d * (sp + v * cp) - floor;
                if (y < 0 || y > height) continue;
                // Stacked, stepped evergreen boughs, in the same world coordinates as the silhouette.
                double f = 1 - y / height;
                double span = f < .15 ? .21 : f < .24 ? .41 : f < .35 ? .32 :
                              f < .44 ? .67 : f < .55 ? .43 : f < .67 ? .86 :
                              f < .75 ? .62 : f < .82 ? 1 : .15;
                int color = f < .82 ? needles : bark;
                double r = radius * span * scale / d;
                double center = W * .5 + across * scale / d;
                int start = Math.Max(0, (int)(center - r)), end = Math.Min(W - 1, (int)(center + r));
                int alpha = (int)(opacity * 243 * Math.Min(1, y / 2));
                for (int u = start; u <= end; u++) {
                    int id = j * W + u;
                    if (depth[id] <= d) continue;
                    int a = u < center - r * .65 ? alpha * 3 / 4 : alpha;
                    pixels[id] = Blend(pixels[id], color, a);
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
        double time = Clock, light = .22 + .78 * day;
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
                      (1.5 - 1.37 * day) * (1.15 + .8 * Math.Sin(phase * 2)));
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
                if (day < .68 && mesh <= 2 && n < 2 && size > 0) {
                    p.x += size * bend; p.y -= size;
                    Spark(p, Math.Max(1.4, size * .45), 0x54cdfa, (.68 - day) * (.91 + .2 * wind));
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
