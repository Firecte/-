using System;

// Both the host and the renderer use elapsed seconds. Physics, travel bonuses
// and creature timers keep running in real time even when the sky slows down.
static class SunCycle {
    public const int Day = 12 * 60;
    public const int Period = Day + 8 * 60;
    public static bool IsNight(double seconds) { return seconds % Period >= Day; }

    public static double Phase(double seconds) {
        double t = seconds % Period;
        return t < Day ? t * 110 / Day : 110 + (t - Day) * 70 / (Period - Day);
    }

    public static double FromLegacy(double seconds) {
        double t = seconds % 180;
        return Math.Floor(seconds / 180) * Period +
            (t < 110 ? t * Day / 110 : Day + (t - 110) * (Period - Day) / 70);
    }

    static double Ease(double u) {
        u = Math.Max(0, Math.Min(1, u));
        return u * u * (3 - 2 * u);
    }

    public static double Light(double seconds) {
        double t = seconds % Period;
        if (t >= Period - 62) t -= Period;
        return Ease((t + 62) / 81) * (1 - Ease((t - Day + 64) / 96));
    }

    public static string Status(double seconds) {
        double t = seconds % Period;
        bool night = t >= Day;
        int remaining = (int)Math.Ceiling((night ? Period : Day) - t);
        return ((int)(seconds / Period) + 1) + "일차   " +
            (night ? "밤   ·   아침까지 " : "낮   ·   밤까지 ") +
            (remaining / 60).ToString("00") + ":" + (remaining % 60).ToString("00");
    }
}
