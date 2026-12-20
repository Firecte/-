#!/usr/bin/env python3
"""불씨의 숲 출시 영상(30초) 마무리: 음악을 만들고, 찍은 프레임에서 쓸 구간만 이어 붙여 mp4로 만든다.

1) python3 tools/make_trailer.py render /tmp/trailer [godot 실행 파일] [대본 스크립트]
   - tests/trailer_video.gd(2.11 출시 영상)를 1920×1080, 30fps로 찍는다(xvfb-run 필요, 이 컨테이너에서 25분쯤).
   - 2.17 플레이 영상은 대본으로 res://tests/play_video_217.gd를 준다(같은 박자 틀이라 음악도 그대로 맞는다).
   - 무비 메이커는 --resolution을 따르지 않고 창 크기로 찍으므로, 찍는 동안만 v2/override.cfg에
     창 크기(window_width/height_override)를 적었다가 지운다. 화면 배치 기준(1280×720)은 그대로라 글자가 1.5배로 또렷해진다.
2) python3 tools/make_trailer.py build /tmp/trailer 출력.mp4
   - /tmp/trailer/trailer_cuts.json의 구간만 골라 이어 붙인다(장면 준비 프레임은 버린다).
   - 영상용 음악(100bpm, 50박 = 30초)을 make_audio.py의 악기로 새로 합성해 게임 소리 밑에 깐다.
     장면이 바뀌는 박(4 제목, 7 제작, 38 밤, 42 봉화대, 46 끝 화면)에 음악의 마디도 바뀐다.
   - 음악만 만들려면: python3 tools/make_trailer.py --music 음악.wav
외부 음원은 쓰지 않는다. numpy와 ffmpeg가 필요하다.
"""
import json
import os
import subprocess
import sys
import wave

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_audio as ma  # noqa: E402  (악기와 잔향을 그대로 쓴다)

BPM = 100
BEAT = 60.0 / BPM
BEATS = 50
LENGTH = BEATS * BEAT
ROOT = 50  # D3

# 4박마다 바뀌는 화음(라 단조 계열 대신 D 단조). 근음 기준 반음 수.
DM, BB, F, C, GM, A, D = (0, 3, 7), (-4, 0, 3), (3, 7, 10), (-2, 2, 5), (5, 8, 12), (7, 11, 14), (0, 4, 7)
GROOVE = [(7, DM), (11, BB), (15, F), (19, C), (23, DM), (27, BB), (31, F), (35, C)]


def chord_at(beat):
    if beat < 4:
        return DM
    if beat < 7:
        return BB
    if beat >= 46:
        return D
    if beat >= 42:
        return A
    if beat >= 38:
        return GM
    cur = DM
    for b, ch in GROOVE:
        if beat >= b:
            cur = ch
    return cur


def riser(sec, lo=300, hi=6000):
    """조금씩 커지며 높아지는 바람 소리(다음 장면으로 끌어올린다)."""
    n = int(sec * ma.SR)
    t = np.arange(n) / ma.SR
    x = np.zeros(n)
    parts = 8
    for k in range(parts):
        a, b = k * n // parts, (k + 1) * n // parts
        f0 = lo * (hi / lo) ** (k / parts)
        seg = ma.band(ma.RNG.standard_normal(b - a + 2000), f0, f0 * 2.2)[1000: 1000 + b - a]
        x[a:b] = seg
    env = (t / sec) ** 2.2
    tone = ma.sweep(120, 520, sec, 1.6) * 0.25
    return (x / (np.max(np.abs(x)) + 1e-9) + tone) * env


def impact(sec=2.4):
    """제목과 끝 화면의 '쿵': 낮은 북 + 짧은 잡음."""
    x = ma.drum(sec, 80, 34, 0.55, 0.7)
    x[: int(0.4 * ma.SR)] += ma.drum(0.4, 180, 60, 0.3, 0.12)[: int(0.4 * ma.SR)] * 0.6
    return x


def compose():
    tr = ma.Track(LENGTH)
    put = tr.put
    at = lambda b: b * BEAT  # noqa: E731

    # 0~4박: 꺼진 불씨. 어둡게 깔린 화음과 끌어올리는 바람.
    put(ma.pad([ROOT - 12, ROOT - 9, ROOT - 5], 4 * BEAT + 0.6, 1.2, 0.4, 0.3), 0.0, 0.42)
    put(riser(2.2 * BEAT), at(1.8), 0.16)
    # 4박: 불씨가 되살아나며 제목. 쿵 + 종 + 따뜻한 화음.
    put(impact(), at(4), 0.9)
    for k, m in enumerate([74, 77, 81]):
        put(ma.bell(m, 3.0), at(4) + k * 0.03, 0.2, -0.3 + 0.3 * k)
    put(ma.pad([ROOT - 16, ROOT - 12, ROOT - 9, ROOT - 4], 3 * BEAT + 1.2, 0.08, 1.0, 0.45), at(4), 0.55)
    for k, m in enumerate([69, 74, 72]):
        put(ma.bell(m, 2.5), at(5 + k * 0.67), 0.1, 0.35)
    put(riser(1.0 * BEAT, 600, 7000), at(6), 0.1)

    # 7~38박: 장면이 빠르게 바뀌는 본편. 뜯는 화음, 낮은 줄, 북과 셰이커, 9박부터 피리 선율.
    for b in range(7, 38):
        ch = chord_at(b)
        lift = b >= 31
        if (b - 7) % 4 == 0 or b == 35:
            dur = (4 if b != 35 else 3) * BEAT
            put(ma.pad([ROOT - 12 + ch[0], ROOT + ch[1], ROOT + ch[2]], dur + 1.0, 0.25, 0.8, 0.45), at(b), 0.42)
        # 8분음표 아르페지오(높아지는 장면에서는 한 옥타브 위)
        arp = [ROOT + ch[0], ROOT + ch[1], ROOT + ch[2], ROOT + 12 + ch[0]]
        order = [0, 2, 1, 3] if b % 2 == 0 else [3, 1, 2, 0]
        for h in range(2):
            m = arp[order[h * 2 + (b % 2)]] + (12 if lift else 0)
            put(ma.pluck(m, 1.6, 0.75, 1.1), at(b + h * 0.5), 0.26, -0.3 + 0.2 * h)
        # 낮은 줄: 근음을 박마다
        put(ma.pluck(ROOT - 12 + ch[0], 1.2, 0.5, 0.9), at(b), 0.5, 0.0)
        # 북: 7~8박은 셰이커만, 9박부터 박마다 북, 짝수 박에 높은 북, 31박부터 엇박 북
        put(ma.shaker(), at(b + 0.5), 0.45 if not lift else 0.6, 0.45)
        if b >= 9:
            put(ma.drum(0.45, 105, 48, 0.12, 0.24), at(b), 0.5, 0.0)
            if b % 2 == 0:
                put(ma.drum(0.22, 420, 290, 0.55, 0.07), at(b), 0.28, 0.25)
        if lift:
            put(ma.drum(0.3, 150, 70, 0.25, 0.12), at(b + 0.5), 0.22, -0.2)
            put(ma.shaker(), at(b + 0.25), 0.3, -0.4)
            put(ma.shaker(), at(b + 0.75), 0.3, -0.4)
    # 피리 선율: 화음마다 짧은 구절(박 단위 길이)
    phrases = {
        DM: [(9, 74, 1), (10, 77, 1)],
        BB: [(0, 77, 1), (1, 74, 1), (2, 70, 1.5), (3.5, 72, 0.5)],
        F: [(0, 72, 1), (1, 76, 0.5), (1.5, 77, 0.5), (2, 81, 2)],
        C: [(0, 79, 1), (1, 76, 1), (2, 74, 1), (3, 72, 1)],
    }
    melody = [(9, 74, 1.0), (10, 77, 1.0)]
    for start, ch in GROOVE[1:]:
        span = 4 if start != 35 else 3
        for off, m, d in phrases.get(ch, [])[: 4]:
            if off < span:
                melody.append((start + off, m, min(d, span - off)))
    melody += [(23, 74, 1), (24, 77, 1), (25, 81, 1.5), (26.5, 79, 0.5)]
    for b, m, d in melody:
        if 9 <= b < 38:
            put(ma.flute(m, d * BEAT * 0.95 + 0.06), at(b), 0.2, 0.15)

    # 38~42박: 밤. 북을 빼고 어둡게, 심장처럼 낮게 뛴다.
    put(ma.pad([ROOT - 12 + GM[0], ROOT + GM[1], ROOT + GM[2]], 4 * BEAT + 1.0, 0.2, 1.0, 0.35), at(38), 0.5)
    for b in range(38, 42):
        put(ma.drum(0.5, 70, 40, 0.05, 0.3), at(b), 0.45)
        put(ma.drum(0.4, 70, 40, 0.05, 0.25), at(b + 0.28), 0.25)
        put(ma.pluck(ROOT + 12 + GM[[0, 2, 1, 2][b - 38]], 2.0, 0.6, 1.4), at(b + 0.5), 0.18, 0.3)
    put(ma.bell(86, 3.0), at(39), 0.07, -0.5)
    # 42~46박: 봉화대. 화음은 A로 올라가고 북이 점점 촘촘해진다.
    put(ma.pad([ROOT - 12 + A[0], ROOT + A[1], ROOT + A[2], ROOT + 12 + A[0]], 4 * BEAT + 0.4, 0.3, 0.2, 0.5), at(42), 0.5)
    for k in range(16):
        b = 42 + k * 0.25
        put(ma.drum(0.25, 140, 70, 0.3, 0.1), at(b), 0.12 + 0.3 * (k / 15) ** 1.5, 0.1 * ((-1) ** k))
    put(riser(4 * BEAT, 250, 7000), at(42), 0.2)
    put(ma.flute(81, 2 * BEAT), at(42), 0.16, 0.15)
    put(ma.flute(85, 2 * BEAT), at(44), 0.16, 0.15)
    # 46박~: 끝 화면. 마지막 쿵과 D장조 화음이 울리다 사라진다.
    put(impact(3.5), at(46), 1.0)
    put(ma.pad([ROOT - 12, ROOT + 4, ROOT + 7, ROOT + 12, ROOT + 16], 4.5, 0.05, 2.0, 0.5), at(46), 0.6)
    for k, m in enumerate([74, 78, 81, 86]):
        put(ma.bell(m, 3.5), at(46) + k * 0.04, 0.16, -0.45 + 0.3 * k)
    put(ma.flute(86, 1.6), at(46.5), 0.14, 0.1)

    st = tr.render(room=2.2, wet=0.3, loop=False)
    n = int(LENGTH * ma.SR)
    st = st[:, :n]
    f = int(0.8 * ma.SR)
    st[:, -f:] *= np.linspace(1.0, 0.0, f) ** 1.5
    return st


def write_music(path):
    st = compose()
    data = (np.clip(st, -1, 1) * 32767).astype(np.int16).T.copy()
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(ma.SR)
        w.writeframes(data.tobytes())


def loudness(path, filt=""):
    """통합 음량(LUFS)."""
    af = (filt + "," if filt else "") + "ebur128=framelog=quiet"
    out = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", af, "-f", "null", "-"],
                         capture_output=True, text=True).stderr
    for line in reversed(out.splitlines()):
        line = line.strip()
        if line.startswith("I:"):
            return float(line.split()[1])
    raise RuntimeError("음량을 잴 수 없습니다: " + path)


def assemble(src, out):
    cuts = json.load(open(os.path.join(src, "trailer_cuts.json")))
    fps = int(cuts["fps"])
    ranges = cuts["ranges"]
    names = sorted(f for f in os.listdir(src) if f.startswith("frame") and f.endswith(".png"))
    first = int(names[0][5:13])
    music = os.path.join(src, "trailer_music.wav")
    write_music(music)
    game = os.path.join(src, "frame.wav")

    # 1) 쓸 구간만 이어 붙인 영상과 게임 소리(이음매마다 아주 짧게 소리를 줄여 딸깍 소리를 막는다)
    parts = []
    labels = []
    for k, (a, b) in enumerate(ranges):
        s0, s1 = a - first, b - first + 1
        d = (b - a + 1) / fps
        parts.append("[0:v]trim=start_frame=%d:end_frame=%d,setpts=PTS-STARTPTS[v%d]" % (s0, s1, k))
        parts.append("[1:a]atrim=start=%.6f:end=%.6f,asetpts=PTS-STARTPTS,afade=t=in:d=0.006,afade=t=out:st=%.6f:d=0.006[a%d]"
                     % (a / fps, (b + 1) / fps, d - 0.006, k))
        labels.append("[v%d][a%d]" % (k, k))
    parts.append("".join(labels) + "concat=n=%d:v=1:a=1[v][a]" % len(ranges))
    joined = os.path.join(src, "trailer_joined.mkv")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(fps), "-start_number", str(first),
                    "-i", os.path.join(src, "frame%08d.png"), "-i", game, "-filter_complex", ";".join(parts),
                    "-map", "[v]", "-map", "[a]", "-c:v", "ffv1", "-c:a", "pcm_s16le", "-ar", "48000", joined], check=True)

    # 2) 음악과 게임 소리를 같은 크기(-19 LUFS)로 맞춰 섞는다.
    game_lufs = loudness(joined)
    music_lufs = loudness(music)
    g_game = -19.0 - game_lufs
    g_music = -19.0 - music_lufs
    mixed = os.path.join(src, "trailer_mix.wav")
    # 큰 효과음(도끼, 총소리, 봉화대 점화)이 날 때만 음악을 살짝 낮춘다.
    mix = ("[0:a]volume=%.2fdB,asplit=2[g][key];[1:a]aresample=48000,volume=%.2fdB[m0];"
           "[m0][key]sidechaincompress=threshold=0.1:ratio=3:attack=5:release=300[m];"
           "[g][m]amix=inputs=2:normalize=0:duration=first[a]") % (g_game, g_music)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", joined, "-i", music, "-filter_complex", mix,
                    "-map", "[a]", "-c:a", "pcm_s16le", mixed], check=True)
    # 3) 전체를 -16 LUFS로 올린다. 총소리 같은 순간음이 눌리지 않게 압축 대신 고르게 올리고 끝만 제한한다.
    gain = -16.0 - loudness(mixed)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", joined, "-i", mixed, "-map", "0:v", "-map", "1:a",
                    "-af", "volume=%.2fdB,alimiter=limit=0.8:level=false" % gain,
                    "-c:v", "libx264", "-preset", "slow", "-crf", "17", "-pix_fmt", "yuv420p", "-r", str(fps),
                    "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart", out], check=True)
    print("만듦:", out, "(게임 소리 %.1f LUFS → %+.1fdB, 음악 %.1f LUFS → %+.1fdB, 전체 %+.1fdB, 결과 %.1f LUFS)"
          % (game_lufs, g_game, music_lufs, g_music, gain, loudness(out)))


def render(dst, godot, script="res://tests/trailer_video.gd", width=1920, height=1080):
    v2 = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    override = os.path.join(v2, "override.cfg")
    if os.path.exists(override):
        raise SystemExit("v2/override.cfg가 이미 있습니다. 내 설정이면 옮겨 두고 다시 실행하세요.")
    os.makedirs(dst, exist_ok=True)
    with open(override, "w") as f:
        f.write("[display]\n\nwindow/size/window_width_override=%d\nwindow/size/window_height_override=%d\n" % (width, height))
    try:
        subprocess.run(["xvfb-run", "-a", "-s", "-screen 0 %dx%dx24" % (width, height), godot, "--path", v2,
                        "--fixed-fps", "30", "--write-movie", os.path.join(dst, "frame.png"),
                        "--script", script, "--", dst], check=True)
    finally:
        os.remove(override)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "render" and len(sys.argv) >= 3:
        render(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "godot",
               sys.argv[4] if len(sys.argv) > 4 else "res://tests/trailer_video.gd")
    elif cmd == "build" and len(sys.argv) >= 4:
        assemble(sys.argv[2], sys.argv[3])
    elif cmd == "--music" and len(sys.argv) >= 3:
        write_music(sys.argv[2])
        print("음악:", sys.argv[2], "%.1f초" % LENGTH)
    else:
        print(__doc__)
