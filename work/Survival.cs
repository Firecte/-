using System;
using System.Drawing;

partial class Grove {
    const int DeathMode = 7;
    static bool Dead { get { return life <= 0; } }
    static byte HealthPoints { get { return (byte)Math.Ceiling(Math.Max(0, life)); } }

    static void LosePossessions() {
        pim = berries = 0;
        Array.Clear(bag, 0, bag.Length);
        gear = 0;
        toolMode = 0;
        slot = 1;
        EmptyLoot();
        offer = false;
        result = hint = "";
    }

    static void Die() {
        life = 0;
        ClearTravel(); impacts.Clear();
        vy = swing = 0;
        dig = false;
        LosePossessions();
        // Still apply world updates from an in-flight poll, but never pay or debit a new life.
        pending = sent = null;
        requestedHunt = huntSent = 0;
        waitingHunt = false;
        outbound.Clear();
        Save();
    }

    void Respawn() {
        if (!Dead || mode != DeathMode) return;
        X = link == null ? .5 : link.spawn.x;
        Z = link == null ? .5 : link.spawn.z;
        Y = 25;
        life = heat = 100;
        vy = vxMove = vzMove = stepRise = huntAt = shiver = 0;
        ground = true;
        cameraDistance = -1;
        ClearMotion();
        if (link == null) {
            age = Math.Ceiling(age / SunCycle.Period) * SunCycle.Period;
            next = age + 30;
        }
        Stream();
        while (Y < 78 && Solid(X, Y, Z)) Y++;
        Fire();
        Wildlife(0);
        Render();
        Note("출발지에서 부활했습니다.");
        Save();
        Mode(1);
    }

    static void HealthBar(Graphics g, float x, float y, float w, float h, int value, int max) {
        Box(g, dark, x - 2, y - 2, w + 4, h + 4);
        Box(g, Color.FromArgb(78, 70, 71), x, y, w, h);
        if (value > 0) Box(g, value * 3 <= max ? Color.Salmon : teal, x, y, w * value / max, h);
        if (max <= 3) for (int i = 1; i < max; i++) Box(g, dark, x + w * i / max - 1, y, 2, h);
    }

    static void HuntPrompt(Graphics g) {
        string prompt = waitingHunt ? "판정 중" : age < huntAt ? "다음 공격 준비" : "좌클릭 사냥";
        Box(g, panel, 562, 379, 156, 36);
        TextAt(g, prompt, 582, 385, 17, gold);
    }

    static void AnimalHealth(Graphics g, Critter target) {
        foreach (Critter c in fauna) {
            int max = Critter.MaxHealth(c.kind);
            if (max == 0) continue;
            P3 body = ScreenAt(c.x, c.y + .4, c.z);
            if (body.d < .4 || body.d > 12 || body.x < 0 || body.x >= W || body.y < 0 || body.y >= B) continue;
            // Unaimed animals need a visible body pixel. Never reveal them through walls.
            if (c != target && actorPixels[(int)body.y * W + (int)body.x] != c.id) continue;
            P3 top = ScreenAt(c.x, c.y + 1.2, c.z);
            int width=c.kind==4?152:108;
            float x = (float)Math.Max(4, Math.Min(1276-width, top.x * 1280 / W - width/2));
            float y = (float)Math.Max(5, Math.Min(671, top.y * 720 / B - 44));
            if (aimU > x - 14 && aimU < x + 122 && aimV > y - 14 && aimV < y + 56)
                y = (float)Math.Max(5, aimV - 58);
            Box(g, panel, x, y, width, 42);
            TextAt(g, Species(c.kind) + "   " + c.health + " / " + max, x + 12, y + 3, 15,
                   c == target ? gold : white);
            HealthBar(g, x + 9, y + 28, width-18, 8, c.health, max);
        }
    }

    static readonly Rectangle ReviveButton = new Rectangle(398, 425, 233, 60);
    static readonly Rectangle LobbyButton = new Rectangle(649, 425, 233, 60);

    static void DeathScreen(Graphics g) {
        Box(g, Color.FromArgb(164, 9, 18, 28), 0, 0, 1280, 720);
        Box(g, dark, 354, 187, 572, 346);
        Box(g, Color.Salmon, 354, 187, 572, 5);
        TextAt(g, "사망    /    " + ((int)Clock / SunCycle.Period + 1) + "일차", 398, 218, 19, Color.Salmon);
        TextAt(g, "생명이 다했습니다", 395, 252, 39, white);
        TextAt(g, "생명  0 / 100", 398, 322, 17, white);
        HealthBar(g, 533, 331, 348, 10, 0, 100);
        TextAt(g, "PIM과 모든 소지품을 잃었습니다. 출발지에서 부활합니다.", 398, 367, 17, gold);
        Box(g, Color.FromArgb(26, 128, 111), ReviveButton.X, ReviveButton.Y, ReviveButton.Width, ReviveButton.Height);
        TextAt(g, "부활하기    Enter", 437, 441, 19, white);
        Box(g, slate, LobbyButton.X, LobbyButton.Y, LobbyButton.Width, LobbyButton.Height);
        TextAt(g, "입장 화면    L", 704, 441, 19, white);
    }
}
