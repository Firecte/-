#!/usr/bin/env python3
"""불씨의 숲 2.1 소리 만들기.

행동마다 알맞은 효과음(여러 변형)과 배경 음악 6곡을 수식으로 합성해
v2/audio/ 아래 WAV(효과음·환경음)와 OGG(음악)로 저장한다. 외부 음원은 쓰지 않는다.
실행: python3 tools/make_audio.py  (numpy, ffmpeg 필요)
"""
import json
import os
import subprocess
import sys
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(ROOT, "audio", "sfx")
MUS_DIR = os.path.join(ROOT, "audio", "music")
SR = 32000
RNG = np.random.default_rng(2101)


# ── 기본 도구 ─────────────────────────────────────────

def t_axis(sec):
    return np.arange(int(sec * SR)) / SR


def noise(sec):
    return RNG.standard_normal(int(sec * SR))


def env_ad(n, attack, decay, curve=4.0):
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    d = np.exp(-np.maximum(t - attack, 0) * curve / max(decay, 1e-4))
    return a * d


def band(x, lo, hi, soft=0.15):
    """FFT 대역 통과(부드러운 경계)."""
    n = len(x)
    if n == 0:
        return x
    f = np.fft.rfftfreq(n, 1 / SR)
    X = np.fft.rfft(x)
    g = np.ones_like(f)
    if lo > 0:
        g *= 1 / (1 + (lo / np.maximum(f, 1e-3)) ** (2 / soft * 0.1 + 2))
    if hi < SR / 2:
        g *= 1 / (1 + (f / hi) ** (2 / soft * 0.1 + 2))
    return np.fft.irfft(X * g, n)


def lowpass(x, hi):
    return band(x, 0, hi)


def highpass(x, lo):
    return band(x, lo, SR / 2)


def sweep(f0, f1, sec, shape=1.0):
    t = t_axis(sec)
    k = (t / max(sec, 1e-4)) ** shape
    f = f0 + (f1 - f0) * k
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def modal(freqs, decays, amps, sec, jitter=0.0):
    """두드림 소리: 여러 고유 진동수가 각자 다른 빠르기로 사라진다(나무, 돌, 쇠)."""
    t = t_axis(sec)
    out = np.zeros_like(t)
    for f, d, a in zip(freqs, decays, amps):
        f = f * (1 + RNG.uniform(-jitter, jitter))
        out += a * np.sin(2 * np.pi * f * t + RNG.uniform(0, 6.28)) * np.exp(-t / d)
    return out


def pad_to(x, sec):
    n = int(sec * SR)
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros(n - len(x))])


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def at(x, offset_sec, total_sec):
    out = np.zeros(int(total_sec * SR))
    o = int(offset_sec * SR)
    end = min(len(out), o + len(x))
    if end > o:
        out[o:end] += x[: end - o]
    return out


def fade(x, fin=0.002, fout=0.02):
    n = len(x)
    a = min(int(fin * SR), n)
    b = min(int(fout * SR), n)
    if a > 0:
        x[:a] *= np.linspace(0, 1, a)
    if b > 0:
        x[n - b:] *= np.linspace(1, 0, b)
    return x


def norm(x, peak=0.89):
    m = np.max(np.abs(x)) if len(x) else 0
    return x * (peak / m) if m > 1e-9 else x


def write_wav(path, x, sr=SR, stereo=False):
    x = np.clip(x, -1, 1)
    data = (x * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(2 if stereo else 1)
        w.setsampwidth(2)
        w.setframerate(sr)
        if stereo:
            w.writeframes(data.T.reshape(-1).tobytes() if data.ndim == 2 and data.shape[0] == 2 else data.tobytes())
        else:
            w.writeframes(data.tobytes())


def reverb_ir(sec, decay, bright=4000, seed=0):
    r = np.random.default_rng(seed)
    t = t_axis(sec)
    ir = r.standard_normal(len(t)) * np.exp(-t * 6.9 / decay)
    ir = lowpass(ir, bright)
    ir[:int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
    return ir / np.sqrt(np.sum(ir ** 2))


def convolve(x, ir):
    n = len(x) + len(ir) - 1
    size = 1 << (n - 1).bit_length()
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:n]
    return y


def loopify(x, sec):
    """꼬리를 앞쪽에 겹쳐 이음매 없이 도는 고리로 만든다."""
    n = int(sec * SR)
    out = x[:n].copy()
    tail = x[n:]
    k = min(len(tail), n)
    out[:k] += tail[:k]
    return out


def crossloop(x, overlap=0.5):
    """앞뒤를 엇갈려 겹쳐 고리 소리(바람, 비)가 끊기지 않게 한다."""
    k = int(overlap * SR)
    head = x[:k]
    body = x[k:].copy()
    ramp = np.linspace(0, 1, k)
    body[-k:] = body[-k:] * (1 - ramp) + head * ramp
    return body


# ── 효과음 ───────────────────────────────────────────

SFX = {}


def sfx(name, variants=1):
    def deco(fn):
        SFX[name] = (fn, variants)
        return fn
    return deco


def footstep(kind):
    sec = 0.22
    t = t_axis(sec)
    if kind == "grass":
        x = band(noise(sec), 700, 5200) * env_ad(len(t), 0.004, 0.09, 5)
        x += band(noise(sec), 150, 600) * env_ad(len(t), 0.002, 0.05, 6) * 0.6
    elif kind == "leaves":
        crunch = band(noise(sec), 1200, 7000) * (RNG.random(len(t)) < 0.12)
        x = crunch * env_ad(len(t), 0.003, 0.12, 4) * 2.0 + band(noise(sec), 200, 900) * env_ad(len(t), 0.002, 0.05, 6) * 0.5
    elif kind == "sand":
        x = band(noise(sec), 1800, 9000) * env_ad(len(t), 0.01, 0.13, 3) * 0.9
        x += band(noise(sec), 120, 400) * env_ad(len(t), 0.003, 0.05, 6) * 0.4
    elif kind == "stone":
        x = modal([1800, 2900, 4100], [0.015, 0.01, 0.008], [0.6, 0.4, 0.3], sec, 0.1)
        x += band(noise(sec), 300, 2500) * env_ad(len(t), 0.001, 0.035, 6) * 0.7
    else:  # water
        x = band(noise(sec + 0.1), 300, 3000)[: len(t)] * env_ad(len(t), 0.015, 0.16, 3)
        x += sweep(500, 900, sec) * env_ad(len(t), 0.005, 0.06, 5) * 0.3
    return fade(x)


for _k in ["grass", "leaves", "sand", "stone", "water"]:
    SFX["step_" + _k] = ((lambda k: (lambda: footstep(k)))(_k), 4)


@sfx("swim", 3)
def _swim():
    sec = 0.5
    x = band(noise(sec), 300, 2500) * env_ad(int(sec * SR), 0.08, 0.35, 3)
    return fade(x + sweep(300, 600, sec) * env_ad(int(sec * SR), 0.05, 0.2, 4) * 0.15)


@sfx("jump")
def _jump():
    sec = 0.18
    return fade(band(noise(sec), 400, 3000) * env_ad(int(sec * SR), 0.01, 0.12, 4) * 0.6)


@sfx("equip", 2)
def _equip():
    sec = 0.25
    x = band(noise(sec), 2000, 8000) * env_ad(int(sec * SR), 0.02, 0.15, 4) * 0.5
    x += modal([900, 1500], [0.04, 0.03], [0.3, 0.2], sec, 0.1)
    return fade(x)


@sfx("swish", 3)
def _swish():
    sec = 0.3
    n = int(sec * SR)
    t = t_axis(sec)
    e = np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 2
    x = band(noise(sec), 500 + RNG.uniform(0, 300), 3500) * e
    return fade(x)


@sfx("punch", 3)
def _punch():
    sec = 0.2
    n = int(sec * SR)
    x = sweep(160, 60, sec, 0.5) * env_ad(n, 0.002, 0.08, 5)
    x += band(noise(sec), 200, 1800) * env_ad(n, 0.001, 0.04, 6) * 0.7
    return fade(x)


@sfx("thump", 2)
def _thump():
    sec = 0.25
    n = int(sec * SR)
    x = sweep(120, 50, sec, 0.4) * env_ad(n, 0.002, 0.12, 5)
    x += band(noise(sec), 100, 700) * env_ad(n, 0.002, 0.06, 6) * 0.5
    return fade(x)


@sfx("hit", 3)
def _hit():
    sec = 0.25
    n = int(sec * SR)
    x = sweep(220, 80, sec, 0.5) * env_ad(n, 0.002, 0.1, 5)
    x += band(noise(sec), 300, 2500) * env_ad(n, 0.001, 0.05, 6) * 0.8
    return fade(x)


@sfx("chop_wood", 4)
def _chop_wood():
    sec = 0.45
    n = int(sec * SR)
    base = RNG.uniform(380, 460)
    x = modal([base, base * 2.32, base * 3.9, base * 5.2], [0.09, 0.05, 0.03, 0.02], [0.8, 0.5, 0.35, 0.2], sec, 0.04)
    x += band(noise(sec), 1500, 7000) * env_ad(n, 0.0005, 0.03, 6) * 0.9
    x += sweep(140, 70, sec, 0.3) * env_ad(n, 0.001, 0.07, 5) * 0.6
    return fade(x)


@sfx("chop_log", 3)
def _chop_log():
    sec = 0.4
    n = int(sec * SR)
    base = RNG.uniform(250, 320)
    x = modal([base, base * 2.1, base * 3.5], [0.12, 0.06, 0.03], [0.8, 0.5, 0.3], sec, 0.05)
    x += band(noise(sec), 900, 5000) * env_ad(n, 0.0005, 0.04, 6) * 0.8
    return fade(x)


@sfx("creak")
def _creak():
    sec = 1.6
    t = t_axis(sec)
    n = len(t)
    f = 95 + 40 * np.sin(2 * np.pi * 0.7 * t) + 25 * (t / sec)
    phase = np.cumsum(f) / SR
    saw = 2 * (phase % 1) - 1
    grit = (RNG.random(n) < 0.02).astype(float)
    x = band(saw, 150, 2500) * (0.6 + 0.4 * np.sin(2 * np.pi * 3.0 * t) ** 2)
    x = x * env_ad(n, 0.3, 1.2, 2) + band(grit, 800, 4000) * 0.5
    return fade(x, 0.05, 0.2)


@sfx("tree_fall")
def _tree_fall():
    sec = 2.2
    t = t_axis(sec)
    n = len(t)
    e = np.clip(t / sec, 0, 1) ** 1.5
    leaves = band(noise(sec), 1500, 8000) * e * 0.8
    whoosh = band(noise(sec), 200, 900) * e ** 2 * 0.9
    cracks = band((RNG.random(n) < 0.015).astype(float) * RNG.standard_normal(n), 600, 5000) * (1 - e) * 2.5
    return fade(leaves + whoosh + cracks, 0.1, 0.1)


@sfx("tree_crash")
def _tree_crash():
    sec = 2.4
    t = t_axis(sec)
    n = len(t)
    boom = sweep(70, 32, sec, 0.3) * env_ad(n, 0.004, 0.6, 3) * 1.2
    body = band(noise(sec), 60, 400) * env_ad(n, 0.002, 0.5, 3)
    branches = band(noise(sec), 1200, 8000) * env_ad(n, 0.01, 1.4, 2.5) * 0.7
    snaps = band((RNG.random(n) < 0.03).astype(float) * RNG.standard_normal(n), 900, 6000) * env_ad(n, 0.01, 0.9, 2) * 2
    return fade(boom + body + branches + snaps, 0.001, 0.3)


@sfx("log_split")
def _log_split():
    sec = 0.9
    n = int(sec * SR)
    x = modal([180, 410, 760], [0.2, 0.1, 0.06], [0.9, 0.5, 0.3], sec, 0.05)
    x += band(noise(sec), 700, 6000) * env_ad(n, 0.001, 0.12, 4)
    x += at(modal([300, 640], [0.08, 0.05], [0.5, 0.3], 0.4), 0.22, sec)
    return fade(x)


@sfx("snap_branch", 3)
def _snap_branch():
    sec = 0.3
    n = int(sec * SR)
    x = band(noise(sec), 1500, 9000) * env_ad(n, 0.0005, 0.03, 6) * 1.2
    x += modal([900, 1700, 2600], [0.03, 0.02, 0.015], [0.5, 0.4, 0.3], sec, 0.1)
    x += at(band(noise(0.15), 2000, 7000) * env_ad(int(0.15 * SR), 0.01, 0.1, 4) * 0.4, 0.05, sec)
    return fade(x)


@sfx("rustle", 3)
def _rustle():
    sec = 0.45
    n = int(sec * SR)
    x = band(noise(sec), 1200, 7000) * env_ad(n, 0.04, 0.3, 3) * (0.6 + 0.4 * (RNG.random(n) < 0.3))
    return fade(x)


@sfx("pickup", 3)
def _pickup():
    sec = 0.22
    n = int(sec * SR)
    x = band(noise(sec), 900, 5000) * env_ad(n, 0.005, 0.1, 5) * 0.6
    x += sweep(500, 800, sec) * env_ad(n, 0.005, 0.08, 5) * 0.25
    return fade(x)


@sfx("pickup_stick", 3)
def _pickup_stick():
    sec = 0.3
    x = modal([700, 1300, 2100], [0.04, 0.03, 0.02], [0.5, 0.35, 0.2], sec, 0.1)
    x += at(modal([800, 1500], [0.03, 0.02], [0.35, 0.2], 0.2), 0.06, sec)
    return fade(x)


@sfx("pickup_stone", 3)
def _pickup_stone():
    sec = 0.3
    x = modal([2100, 3300, 4700], [0.02, 0.015, 0.01], [0.6, 0.4, 0.3], sec, 0.1)
    x += at(modal([1900, 3100], [0.02, 0.012], [0.4, 0.25], 0.2), 0.05, sec)
    return fade(x)


@sfx("pickup_grass", 3)
def _pickup_grass():
    sec = 0.35
    n = int(sec * SR)
    return fade(band(noise(sec), 1500, 8000) * env_ad(n, 0.03, 0.22, 3) * 0.8)


@sfx("pick_berry", 3)
def _pick_berry():
    sec = 0.25
    n = int(sec * SR)
    x = sweep(900, 600, sec) * env_ad(n, 0.002, 0.05, 6) * 0.4
    x += band(noise(sec), 1500, 6000) * env_ad(n, 0.01, 0.12, 4) * 0.5
    return fade(x)


@sfx("pickup_scrap", 3)
def _pickup_scrap():
    sec = 0.5
    x = modal([620, 1490, 2730, 3980], [0.2, 0.12, 0.08, 0.05], [0.4, 0.3, 0.25, 0.15], sec, 0.08)
    x += at(modal([800, 1900], [0.1, 0.06], [0.3, 0.2], 0.3), 0.07, sec)
    return fade(x)


@sfx("pickup_log", 2)
def _pickup_log():
    sec = 0.4
    n = int(sec * SR)
    x = modal([160, 380, 700], [0.1, 0.06, 0.03], [0.7, 0.4, 0.2], sec, 0.05)
    x += band(noise(sec), 300, 2000) * env_ad(n, 0.003, 0.06, 5) * 0.5
    return fade(x)


@sfx("pick_stone", 4)
def _pick_stone():
    sec = 0.35
    n = int(sec * SR)
    x = modal([1500, 2600, 3900, 5300], [0.05, 0.03, 0.02, 0.012], [0.7, 0.5, 0.35, 0.25], sec, 0.06)
    x += band(noise(sec), 2000, 9000) * env_ad(n, 0.0005, 0.03, 6) * 1.0
    return fade(x)


@sfx("rock_break")
def _rock_break():
    sec = 0.9
    n = int(sec * SR)
    x = sweep(90, 40, sec, 0.3) * env_ad(n, 0.002, 0.3, 4) * 0.8
    x += band(noise(sec), 400, 5000) * env_ad(n, 0.001, 0.25, 3)
    for k in range(6):
        x += at(modal([RNG.uniform(1200, 3000)], [0.02], [0.5], 0.1), 0.1 + k * RNG.uniform(0.05, 0.12), sec)
    return fade(x)


@sfx("ouch", 2)
def _ouch():
    sec = 0.35
    n = int(sec * SR)
    x = sweep(420, 260, sec, 0.6)
    x = band(x + 0.4 * np.sign(x) * 0.3, 200, 3000) * env_ad(n, 0.01, 0.25, 4) * 0.6
    return fade(x)


@sfx("feed", 2)
def _feed():
    sec = 0.8
    n = int(sec * SR)
    whoosh = band(noise(sec), 400, 3000) * env_ad(n, 0.05, 0.5, 3)
    crackle = band((RNG.random(n) < 0.02).astype(float) * RNG.standard_normal(n), 1500, 8000) * env_ad(n, 0.1, 0.6, 2) * 2
    return fade(whoosh * 0.7 + crackle)


@sfx("feed_fire", 2)
def _feed_fire():
    sec = 1.0
    n = int(sec * SR)
    x = band(noise(sec), 200, 2500) * env_ad(n, 0.08, 0.7, 3) * 0.7
    x += band((RNG.random(n) < 0.03).astype(float) * RNG.standard_normal(n), 1500, 9000) * env_ad(n, 0.15, 0.8, 2) * 2
    x += modal([500, 1100], [0.05, 0.03], [0.4, 0.2], sec, 0.1)
    return fade(x)


@sfx("log_drop")
def _log_drop():
    sec = 1.1
    n = int(sec * SR)
    x = modal([140, 330, 610], [0.15, 0.08, 0.05], [0.8, 0.4, 0.25], sec, 0.05)
    x += band(noise(sec), 300, 3000) * env_ad(n, 0.1, 0.8, 3) * 0.5
    x += band((RNG.random(n) < 0.03).astype(float) * RNG.standard_normal(n), 1500, 9000) * env_ad(n, 0.25, 0.8, 2) * 1.5
    return fade(x)


@sfx("ignite")
def _ignite():
    sec = 1.2
    n = int(sec * SR)
    t = t_axis(sec)
    x = band(noise(sec), 300, 4000) * np.clip(t / 0.15, 0, 1) * np.exp(-t * 2.5)
    x += sweep(80, 160, sec, 0.5) * env_ad(n, 0.05, 0.6, 3) * 0.4
    x += band((RNG.random(n) < 0.02).astype(float) * RNG.standard_normal(n), 2000, 9000) * env_ad(n, 0.2, 0.9, 2) * 1.5
    return fade(x)


@sfx("sizzle")
def _sizzle():
    sec = 1.6
    n = int(sec * SR)
    x = band(noise(sec), 2500, 10000) * env_ad(n, 0.05, 1.3, 2) * (0.7 + 0.3 * (RNG.random(n) < 0.2))
    x += band((RNG.random(n) < 0.02).astype(float) * RNG.standard_normal(n), 1500, 6000) * env_ad(n, 0.05, 1.2, 2)
    return fade(x)


@sfx("fire_out")
def _fire_out():
    sec = 1.5
    n = int(sec * SR)
    x = band(noise(sec), 1200, 8000) * env_ad(n, 0.02, 1.2, 3) * 0.9
    x += sweep(200, 60, sec) * env_ad(n, 0.01, 0.6, 3) * 0.3
    return fade(x)


@sfx("eat", 3)
def _eat():
    sec = 0.6
    n = int(sec * SR)
    x = np.zeros(n)
    for k in range(3):
        b = band(noise(0.08), 600, 4000) * env_ad(int(0.08 * SR), 0.005, 0.06, 5)
        x += at(b, 0.05 + k * 0.16, sec)[:n]
    return fade(x)


def chime(freqs, gap, sec, amp=0.5, decay=0.6):
    out = np.zeros(int(sec * SR))
    for i, f in enumerate(freqs):
        n = modal([f, f * 2.0, f * 3.01], [decay, decay * 0.5, decay * 0.3], [amp, amp * 0.3, amp * 0.12], sec - i * gap)
        out += at(n, i * gap, sec)
    return fade(out)


@sfx("craft")
def _craft():
    sec = 0.9
    x = mix(_pickup_stick(), at(modal([1500, 2600], [0.04, 0.03], [0.5, 0.3], 0.2), 0.18, sec))
    return fade(mix(x, chime([784, 1175], 0.12, sec, 0.25, 0.3)))


@sfx("repair")
def _repair():
    sec = 1.3
    x = np.zeros(int(sec * SR))
    for k in range(4):
        x += at(modal([620, 1490, 2730], [0.12, 0.08, 0.05], [0.5, 0.3, 0.2], 0.3), k * 0.18, sec)
    return fade(mix(x, at(chime([523, 659, 784], 0.08, 0.7, 0.3, 0.4), 0.6, sec)))


@sfx("objective")
def _objective():
    return chime([659, 880], 0.1, 0.9, 0.35, 0.5)


@sfx("ui", 2)
def _ui():
    sec = 0.12
    return fade(modal([1200, 2400], [0.03, 0.02], [0.4, 0.15], sec, 0.02))


@sfx("coin")
def _coin():
    return chime([1046, 1318, 1568], 0.06, 0.9, 0.35, 0.4)


@sfx("success")
def _success():
    return chime([523, 659, 784, 1046], 0.08, 1.2, 0.35, 0.5)


@sfx("fail")
def _fail():
    return chime([392, 330, 262], 0.12, 1.0, 0.35, 0.4)


@sfx("death")
def _death():
    sec = 3.0
    n = int(sec * SR)
    low = sweep(110, 55, sec, 0.5) * env_ad(n, 0.05, 2.5, 2) * 0.6
    wind = band(noise(sec), 300, 1500) * env_ad(n, 0.5, 2.4, 2) * 0.5
    return fade(mix(low, wind, chime([294, 277, 220], 0.4, sec, 0.3, 1.0)), 0.01, 0.5)


@sfx("beacon")
def _beacon():
    sec = 3.0
    n = int(sec * SR)
    roar = band(noise(sec), 100, 2000) * env_ad(n, 0.3, 2.5, 2) * 0.5
    return fade(mix(roar, chime([392, 523, 659, 784, 1046], 0.18, sec, 0.3, 1.2)), 0.01, 0.5)


@sfx("ending_chime")
def _ending_chime():
    return fade(chime([523, 659, 784, 1046, 1318, 1568], 0.22, 4.0, 0.3, 1.6), 0.01, 0.6)


@sfx("hurt", 3)
def _hurt():
    sec = 0.4
    n = int(sec * SR)
    x = sweep(180, 70, sec, 0.5) * env_ad(n, 0.003, 0.2, 4) * 0.8
    x += band(noise(sec), 200, 1500) * env_ad(n, 0.002, 0.1, 5) * 0.5
    return fade(x)


@sfx("frost")
def _frost():
    sec = 0.9
    n = int(sec * SR)
    x = band(noise(sec), 3000, 11000) * env_ad(n, 0.01, 0.7, 3) * 0.6
    for k in range(5):
        x += at(modal([RNG.uniform(2500, 5000)], [0.04], [0.3], 0.15), k * 0.1, sec)
    return fade(x)


@sfx("wraith_banish")
def _wraith_banish():
    sec = 1.4
    n = int(sec * SR)
    x = band(noise(sec), 500, 6000) * env_ad(n, 0.01, 1.0, 3) * 0.7
    x += sweep(900, 200, sec, 0.6) * env_ad(n, 0.01, 0.9, 3) * 0.3
    x += sweep(1300, 300, sec, 0.6) * env_ad(n, 0.01, 0.8, 3) * 0.2
    return fade(x)


@sfx("wraith_lunge")
def _wraith_lunge():
    sec = 0.8
    n = int(sec * SR)
    t = t_axis(sec)
    shriek = np.sin(2 * np.pi * np.cumsum(700 + 500 * np.sin(2 * np.pi * 7 * t)) / SR)
    x = band(shriek, 400, 4000) * env_ad(n, 0.05, 0.6, 3) * 0.5
    x += band(noise(sec), 800, 5000) * env_ad(n, 0.02, 0.5, 3) * 0.5
    return fade(x)


def animal_voice(f0, f1, sec, rough=0.3, formant=(600, 2400)):
    t = t_axis(sec)
    n = len(t)
    f = f0 + (f1 - f0) * (t / sec)
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1) - 1
    x = band(saw + rough * noise(sec), formant[0], formant[1]) * env_ad(n, 0.02, sec * 0.8, 3)
    return fade(x)


@sfx("hurt_rabbit", 2)
def _hurt_rabbit():
    return animal_voice(1400, 900, 0.25, 0.2, (900, 5000))


@sfx("hurt_deer", 2)
def _hurt_deer():
    return animal_voice(520, 330, 0.5, 0.3, (400, 2500))


@sfx("hurt_boar", 2)
def _hurt_boar():
    return animal_voice(180, 120, 0.6, 0.8, (150, 1500))


@sfx("flee_rabbit", 2)
def _flee_rabbit():
    sec = 0.5
    x = np.zeros(int(sec * SR))
    for k in range(4):
        x += at(_thump() * 0.4, k * 0.11, sec)[: len(x)]
    return fade(x)


@sfx("flee_deer", 2)
def _flee_deer():
    sec = 0.9
    x = np.zeros(int(sec * SR))
    for k in range(6):
        x += at(footstep("leaves") * 0.6, k * 0.13, sec)[: len(x)]
    return fade(mix(x, animal_voice(700, 500, 0.3, 0.4, (500, 3000)) * 0.5))


@sfx("flee_boar")
def _flee_boar():
    return animal_voice(200, 150, 0.4, 0.8, (150, 1200))


@sfx("boar_snort", 2)
def _boar_snort():
    sec = 0.7
    n = int(sec * SR)
    x = np.zeros(n)
    for k in range(2):
        b = band(noise(0.2), 200, 1800) * env_ad(int(0.2 * SR), 0.01, 0.15, 4)
        x += at(b, k * 0.25, sec)[:n]
    return fade(mix(x, animal_voice(160, 140, 0.5, 0.9, (120, 900)) * 0.5))


@sfx("boar_charge")
def _boar_charge():
    sec = 1.0
    x = animal_voice(150, 260, sec, 0.9, (150, 2000))
    hooves = np.zeros(int(sec * SR))
    for k in range(8):
        hooves += at(_thump() * 0.5, k * 0.12, sec)[: len(hooves)]
    return fade(mix(x, hooves))


@sfx("wings_crow")
def _wings_crow():
    sec = 1.4
    x = np.zeros(int(sec * SR))
    for k in range(10):
        b = band(noise(0.08), 300, 2500) * env_ad(int(0.08 * SR), 0.01, 0.06, 4)
        x += at(b * (1 - k / 12), k * 0.09 + RNG.uniform(0, 0.03), sec)[: len(x)]
    caw = animal_voice(900, 700, 0.3, 0.6, (500, 3000))
    x += at(caw * 0.6, 0.1, sec)[: len(x)]
    x += at(animal_voice(950, 720, 0.28, 0.6, (500, 3000)) * 0.5, 0.55, sec)[: len(x)]
    return fade(x)


@sfx("wings_duck")
def _wings_duck():
    sec = 1.3
    x = np.zeros(int(sec * SR))
    for k in range(12):
        b = band(noise(0.06), 400, 3000) * env_ad(int(0.06 * SR), 0.01, 0.05, 4)
        x += at(b * (1 - k / 14), k * 0.07, sec)[: len(x)]
    x += at(band(noise(0.4), 300, 3000) * env_ad(int(0.4 * SR), 0.01, 0.3, 3) * 0.6, 0.0, sec)[: len(x)]
    for k in range(2):
        x += at(animal_voice(600, 520, 0.18, 0.5, (400, 2600)) * 0.6, 0.2 + k * 0.25, sec)[: len(x)]
    return fade(x)


@sfx("bird_hit")
def _bird_hit():
    sec = 0.5
    n = int(sec * SR)
    x = band(noise(sec), 500, 4000) * env_ad(n, 0.002, 0.2, 4) * 0.6
    return fade(mix(x, animal_voice(1200, 700, 0.2, 0.5, (600, 4000)) * 0.5))


@sfx("spear_hit", 2)
def _spear_hit():
    sec = 0.3
    n = int(sec * SR)
    x = sweep(260, 90, sec, 0.4) * env_ad(n, 0.001, 0.08, 5)
    x += band(noise(sec), 400, 3000) * env_ad(n, 0.001, 0.06, 5) * 0.8
    return fade(x)


@sfx("spear_thunk", 2)
def _spear_thunk():
    sec = 0.6
    x = modal([300, 690, 1240], [0.12, 0.06, 0.03], [0.8, 0.4, 0.25], sec, 0.05)
    t = t_axis(sec)
    x += np.sin(2 * np.pi * 18 * t) * np.exp(-t * 6) * modal([600], [0.3], [0.2], sec)
    return fade(x)


@sfx("spear_stick", 2)
def _spear_stick():
    sec = 0.4
    n = int(sec * SR)
    x = band(noise(sec), 200, 1500) * env_ad(n, 0.002, 0.08, 5)
    x += sweep(150, 70, sec) * env_ad(n, 0.002, 0.1, 5) * 0.6
    return fade(x)


@sfx("throw", 2)
def _throw():
    sec = 0.45
    t = t_axis(sec)
    e = np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 3
    return fade(band(noise(sec), 300, 2500) * e)


@sfx("plop", 2)
def _plop():
    sec = 0.35
    n = int(sec * SR)
    x = sweep(350, 900, sec, 0.3) * env_ad(n, 0.002, 0.1, 5) * 0.6
    x += band(noise(sec), 500, 3000) * env_ad(n, 0.01, 0.15, 4) * 0.3
    return fade(x)


@sfx("splash", 2)
def _splash():
    sec = 0.9
    n = int(sec * SR)
    x = band(noise(sec), 400, 6000) * env_ad(n, 0.005, 0.6, 3)
    for k in range(5):
        x += at(sweep(RNG.uniform(500, 900), RNG.uniform(1200, 2000), 0.08) * env_ad(int(0.08 * SR), 0.002, 0.05, 5) * 0.3, RNG.uniform(0.05, 0.4), sec)[:n]
    return fade(x)


@sfx("gunshot", 2)
def _gunshot():
    sec = 2.2
    n = int(sec * SR)
    crack = band(noise(sec), 800, 12000) * env_ad(n, 0.0003, 0.04, 6) * 1.4
    boom = sweep(120, 40, sec, 0.25) * env_ad(n, 0.001, 0.35, 4) * 1.1
    body = band(noise(sec), 60, 900) * env_ad(n, 0.001, 0.3, 4) * 0.9
    echo = band(noise(sec), 100, 1500) * env_ad(n, 0.05, 1.8, 2.5) * 0.25
    hiss = band(noise(sec), 2000, 8000) * env_ad(n, 0.0, 0.08, 5) * 0.4
    return fade(crack + boom + body + echo + hiss, 0.0005, 0.3)


@sfx("reload")
def _reload():
    sec = 2.4
    x = np.zeros(int(sec * SR))
    x += at(band(noise(0.3), 1500, 8000) * env_ad(int(0.3 * SR), 0.05, 0.2, 3) * 0.5, 0.1, sec)[: len(x)]
    for k in range(3):
        x += at(modal([1800, 3200], [0.03, 0.02], [0.4, 0.2], 0.15), 0.7 + k * 0.32, sec)[: len(x)]
    x += at(modal([900, 2100, 3500], [0.06, 0.04, 0.02], [0.5, 0.3, 0.2], 0.3), 2.0, sec)[: len(x)]
    return fade(x)


@sfx("gun_ready")
def _gun_ready():
    return fade(modal([1400, 2600, 3900], [0.05, 0.03, 0.02], [0.5, 0.3, 0.2], 0.25, 0.02))


@sfx("ricochet", 2)
def _ricochet():
    sec = 0.6
    n = int(sec * SR)
    x = sweep(2600, 900, sec, 0.6) * env_ad(n, 0.002, 0.4, 3) * 0.4
    x += band(noise(sec), 1500, 8000) * env_ad(n, 0.001, 0.05, 6) * 0.6
    return fade(x)


@sfx("torch_whoosh", 2)
def _torch_whoosh():
    sec = 0.6
    t = t_axis(sec)
    e = np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 2
    x = band(noise(sec), 150, 1800) * e
    x += band((RNG.random(len(t)) < 0.03).astype(float) * RNG.standard_normal(len(t)), 2000, 9000) * e * 1.5
    return fade(x)


@sfx("engine_start", 2)
def _engine_start():
    sec = 1.4
    t = t_axis(sec)
    n = len(t)
    f = 30 + 25 * np.clip(t / 0.8, 0, 1)
    ph = np.cumsum(f) / SR
    puff = (np.sin(2 * np.pi * ph) > 0.7).astype(float)
    x = band(puff * noise(sec), 60, 1500) * env_ad(n, 0.1, 1.2, 2)
    return fade(mix(x, _ignite() * 0.6))


@sfx("thud", 2)
def _thud():
    sec = 0.5
    n = int(sec * SR)
    x = sweep(90, 40, sec, 0.3) * env_ad(n, 0.002, 0.25, 4)
    x += band(noise(sec), 100, 1200) * env_ad(n, 0.001, 0.12, 5) * 0.6
    x += modal([420, 980], [0.1, 0.05], [0.25, 0.15], sec, 0.1)
    return fade(x)


@sfx("door")
def _door():
    sec = 0.5
    x = modal([300, 700, 1500], [0.08, 0.05, 0.03], [0.5, 0.3, 0.2], sec, 0.05)
    return fade(mix(x, at(modal([500, 1200], [0.06, 0.03], [0.4, 0.2], 0.2), 0.12, sec)))


@sfx("whoosh")
def _whoosh():
    sec = 1.5
    t = t_axis(sec)
    e = np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 2
    return fade(band(noise(sec), 200, 2500) * e)


@sfx("thunder", 3)
def _thunder():
    sec = 5.0
    n = int(sec * SR)
    t = t_axis(sec)
    crack = band(noise(sec), 400, 6000) * env_ad(n, 0.005, 0.3, 4) * 0.8
    rumble = lowpass(noise(sec), 160) * (np.exp(-t * 0.8) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.9 * t + RNG.uniform(0, 6)) ** 2)) * 4
    return fade(crack + rumble, 0.002, 0.8)


@sfx("bellows", 2)
def _bellows():
    sec = 0.6
    t = t_axis(sec)
    e = np.sin(np.pi * np.clip(t / sec, 0, 1))
    return fade(band(noise(sec), 150, 1200) * e)


@sfx("tap", 3)
def _tap():
    sec = 0.15
    return fade(modal([1100, 2300], [0.03, 0.015], [0.5, 0.25], sec, 0.08))


@sfx("chop", 2)
def _chop():
    return _chop_wood()


@sfx("step", 3)
def _step():
    return footstep("grass")


# ── 2.16 소리 ────────────────────────────────────────
# 앞의 소리와 고리 소리가 그대로 나오도록, 새 소리는 저마다 따로 정한 씨앗의 RNG로 만든다.


def sfx216(name, variants=1, seed=0):
    def deco(fn):
        state = {"calls": 0}

        def run():
            global RNG
            saved = RNG
            RNG = np.random.default_rng(21600 + seed * 10 + state["calls"])
            state["calls"] += 1
            try:
                return fn()
            finally:
                RNG = saved

        SFX[name] = (run, variants)
        return fn
    return deco


def vibrato_voice(f0, f1, sec, vib_hz, vib_depth, rough, formant):
    t = t_axis(sec)
    n = len(t)
    f = f0 + (f1 - f0) * (t / sec) + vib_depth * np.sin(2 * np.pi * vib_hz * t)
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1) - 1
    x = band(saw + rough * noise(sec), formant[0], formant[1]) * env_ad(n, 0.03, sec * 0.85, 2.5)
    return fade(x)


def patter(count, gap, sec, vol=0.4):
    x = np.zeros(int(sec * SR))
    for k in range(count):
        x += at(_thump() * vol, k * gap + RNG.uniform(0, gap * 0.3), sec)[: len(x)]
    return x


@sfx216("hurt_badger", 2, 1)
def _hurt_badger():
    return animal_voice(460, 260, 0.35, 0.9, (300, 2600))


@sfx216("flee_badger", 1, 2)
def _flee_badger():
    return fade(patter(6, 0.07, 0.6, 0.35))


@sfx216("badger_growl", 2, 3)
def _badger_growl():
    sec = 0.8
    t = t_axis(sec)
    n = len(t)
    rattle = band(noise(sec), 150, 1100) * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 26 * t)))
    x = rattle * env_ad(n, 0.05, 0.7, 2) + animal_voice(170, 140, sec, 0.9, (120, 900)) * 0.6
    return fade(x)


@sfx216("badger_bite", 2, 4)
def _badger_bite():
    sec = 0.35
    n = int(sec * SR)
    snap = modal([1800, 3100], [0.01, 0.006], [0.6, 0.3], sec, 0.1)
    return fade(mix(snap, at(animal_voice(380, 250, 0.25, 0.9, (250, 2200)) * 0.7, 0.03, sec)[:n]))


@sfx216("hurt_turtle", 1, 5)
def _hurt_turtle():
    sec = 0.4
    n = int(sec * SR)
    return fade(band(noise(sec), 2000, 6500) * env_ad(n, 0.01, 0.3, 3) * 0.6)


@sfx216("flee_turtle", 1, 6)
def _flee_turtle():
    sec = 0.6
    n = int(sec * SR)
    return fade(band(noise(sec), 300, 1500) * env_ad(n, 0.05, 0.45, 2) * 0.4)


@sfx216("curl_turtle", 1, 7)
def _curl_turtle():
    sec = 0.4
    n = int(sec * SR)
    thunk = modal([260, 640, 1100], [0.07, 0.04, 0.02], [0.7, 0.3, 0.15], sec, 0.05)
    return fade(mix(thunk, band(noise(sec), 2500, 6000) * env_ad(n, 0.01, 0.2, 3) * 0.3))


@sfx216("curl_armadillo", 1, 8)
def _curl_armadillo():
    sec = 0.45
    x = np.zeros(int(sec * SR))
    for k in range(5):
        c = modal([1500 + k * 120, 2900], [0.012, 0.008], [0.5, 0.25], 0.05, 0.1)
        x += at(c, k * 0.045, sec)[: len(x)]
    return fade(x)


@sfx216("hurt_horse", 2, 9)
def _hurt_horse():
    return vibrato_voice(900, 520, 1.0, 9.0, 120, 0.35, (500, 3500))


@sfx216("flee_horse", 2, 10)
def _flee_horse():
    sec = 1.3
    x = np.zeros(int(sec * SR))
    for k in range(4):
        for j, off in enumerate([0.0, 0.07, 0.14]):
            x += at(_thump() * (0.55 - j * 0.1), k * 0.32 + off, sec)[: len(x)]
    return fade(mix(x, vibrato_voice(700, 450, 0.5, 8.0, 60, 0.4, (450, 3000)) * 0.4))


@sfx216("hurt_elephant", 2, 11)
def _hurt_elephant():
    sec = 1.2
    t = t_axis(sec)
    n = len(t)
    f = 380 + 160 * np.sin(np.pi * np.clip(t / sec, 0, 1)) + 25 * np.sin(2 * np.pi * 6 * t)
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1) - 1
    x = band(saw + 0.5 * noise(sec), 300, 4200) * env_ad(n, 0.06, 1.0, 2)
    return fade(x, 0.01, 0.2)


@sfx216("flee_elephant", 1, 12)
def _flee_elephant():
    sec = 1.6
    x = np.zeros(int(sec * SR))
    for k in range(4):
        x += at(lowpass(_thump(), 160) * 1.4, k * 0.38, sec)[: len(x)]
    return fade(mix(x, at(_hurt_elephant() * 0.45, 0.2, sec)[: len(x)]))


@sfx216("hurt_armadillo", 1, 13)
def _hurt_armadillo():
    return animal_voice(1600, 1100, 0.18, 0.2, (1000, 5000))


@sfx216("flee_armadillo", 1, 14)
def _flee_armadillo():
    return fade(patter(8, 0.05, 0.5, 0.25))


def chatter(count, gap, sec):
    x = np.zeros(int(sec * SR))
    for k in range(count):
        x += at(animal_voice(1300, 1050, 0.08, 0.9, (900, 4500)) * 0.7, k * gap, sec)[: len(x)]
    return x


def flaps(count, gap, sec, lo, hi, length):
    x = np.zeros(int(sec * SR))
    for k in range(count):
        b = band(noise(length), lo, hi) * env_ad(int(length * SR), 0.01, length * 0.75, 4)
        x += at(b * (1 - k / (count + 2)), k * gap + RNG.uniform(0, 0.02), sec)[: len(x)]
    return x


@sfx216("wings_magpie", 1, 15)
def _wings_magpie():
    sec = 1.3
    return fade(mix(flaps(10, 0.08, sec, 400, 3000, 0.07), at(chatter(5, 0.11, 0.7), 0.15, sec)))


@sfx216("magpie_swoop", 2, 16)
def _magpie_swoop():
    sec = 0.8
    n = int(sec * SR)
    whoosh = band(noise(sec), 500, 3500) * np.sin(np.pi * np.clip(t_axis(sec) / sec, 0, 1)) ** 2 * 0.6
    return fade(mix(whoosh, at(chatter(3, 0.1, 0.4), 0.3, sec)[:n]))


@sfx216("wings_eagle", 1, 17)
def _wings_eagle():
    return fade(flaps(4, 0.32, 1.5, 120, 1200, 0.25))


@sfx216("eagle_cry", 2, 18)
def _eagle_cry():
    sec = 1.1
    x = vibrato_voice(2300, 1600, 0.75, 14.0, 90, 0.25, (1300, 6500))
    return fade(mix(pad_to(x, sec), at(vibrato_voice(2100, 1500, 0.3, 14.0, 80, 0.25, (1300, 6500)) * 0.6, 0.78, sec)))


@sfx216("door_open", 1, 19)
def _door_open():
    sec = 1.0
    n = int(sec * SR)
    latch = modal([1900, 3300], [0.015, 0.008], [0.5, 0.25], sec, 0.05)
    creak = pad_to(_creak()[: int(0.8 * SR)], sec)
    return fade(mix(latch, at(creak * 0.7, 0.08, sec)[:n]), 0.002, 0.15)


@sfx216("door_close", 1, 20)
def _door_close():
    sec = 0.6
    thud = modal([110, 240, 520], [0.12, 0.06, 0.03], [0.8, 0.4, 0.2], sec, 0.05)
    latch = modal([2100, 3500], [0.012, 0.006], [0.4, 0.2], sec, 0.05)
    return fade(mix(thud, at(latch, 0.05, sec)))


@sfx216("build", 2, 21)
def _build():
    sec = 1.0
    x = np.zeros(int(sec * SR))
    for k in range(3):
        knock = modal([420, 1050, 1800], [0.05, 0.025, 0.012], [0.7, 0.35, 0.15], 0.2, 0.08)
        x += at(knock, k * 0.28, sec)[: len(x)]
    return fade(x)


@sfx216("till", 2, 22)
def _till():
    sec = 0.6
    x = np.zeros(int(sec * SR))
    for k in range(2):
        b = band(noise(0.22), 150, 1800) * env_ad(int(0.22 * SR), 0.02, 0.18, 3)
        x += at(b, k * 0.26, sec)[: len(x)]
    return fade(x)


@sfx216("plant", 2, 23)
def _plant():
    sec = 0.35
    n = int(sec * SR)
    return fade(lowpass(noise(sec), 900) * env_ad(n, 0.01, 0.2, 4) * 0.8)


@sfx216("harvest", 2, 24)
def _harvest():
    sec = 0.6
    n = int(sec * SR)
    rustle = band(noise(sec), 1500, 6000) * env_ad(n, 0.02, 0.35, 3) * 0.4
    pop = at(modal([700, 1400], [0.03, 0.015], [0.6, 0.2], 0.1, 0.1), 0.25, sec)[:n]
    return fade(mix(rustle, pop))


@sfx216("chat", 1, 25)
def _chat():
    return chime([1320, 1760], 0.07, 0.35, 0.4, 0.25)


@sfx216("big_splash", 1, 26)
def _big_splash():
    sec = 1.2
    n = int(sec * SR)
    x = band(noise(sec), 200, 5000) * env_ad(n, 0.005, 0.9, 3)
    return fade(x + lowpass(noise(sec), 300) * env_ad(n, 0.005, 0.4, 4) * 1.5)


# ── 고리 소리(환경음, 엔진) ──────────────────────────

LOOPS = {}


def loop(name):
    def deco(fn):
        LOOPS[name] = fn
        return fn
    return deco


@loop("wind")
def _wind_loop():
    sec = 12.5
    t = t_axis(sec)
    x = lowpass(noise(sec), 700) * (0.6 + 0.4 * np.sin(2 * np.pi * t / 6.25) ** 2)
    x += band(noise(sec), 900, 2500) * 0.15 * (0.5 + 0.5 * np.sin(2 * np.pi * t / 3.125 + 1))
    return crossloop(x, 0.5)


@loop("gust")
def _gust_loop():
    sec = 8.5
    t = t_axis(sec)
    x = band(noise(sec), 250, 2200) * (0.3 + 0.7 * np.sin(np.pi * t / 4.0) ** 4)
    return crossloop(x, 0.5)


@loop("rain")
def _rain_loop():
    sec = 6.5
    n = int(sec * SR)
    x = band(noise(sec), 1500, 11000) * 0.7
    drops = band((RNG.random(n) < 0.004).astype(float) * RNG.standard_normal(n), 2000, 7000) * 2
    x += drops + lowpass(noise(sec), 400) * 0.2
    return crossloop(x, 0.5)


@loop("night")
def _night_loop():
    sec = 8.5
    t = t_axis(sec)
    n = len(t)
    x = np.zeros(n)
    for k in range(5):
        f = RNG.uniform(3800, 5200)
        rate = RNG.uniform(10, 18)
        gate = (np.sin(2 * np.pi * rate * t + RNG.uniform(0, 6)) > 0.3).astype(float)
        swell = 0.5 + 0.5 * np.sin(2 * np.pi * t / RNG.uniform(1.5, 3.2) + RNG.uniform(0, 6))
        x += np.sin(2 * np.pi * f * t) * gate * swell * 0.15
    x = lowpass(x, 7000) + lowpass(noise(sec), 300) * 0.05
    return crossloop(x, 0.5)


@loop("crackle")
def _crackle_loop():
    sec = 6.5
    n = int(sec * SR)
    pops = (RNG.random(n) < 0.0025).astype(float) * RNG.standard_normal(n) * 1.5
    x = band(pops, 800, 9000) + band(noise(sec), 100, 600) * 0.25
    return crossloop(x, 0.4)


@loop("whisper")
def _whisper_loop():
    sec = 6.5
    t = t_axis(sec)
    x = band(noise(sec), 1500, 6000) * (0.4 + 0.6 * np.sin(2 * np.pi * t * 0.6) ** 2)
    x += band(noise(sec), 300, 900) * 0.3 * np.sin(2 * np.pi * t * 0.31) ** 2
    return crossloop(x, 0.5)


@loop("ash_hiss")
def _ash_hiss_loop():
    sec = 6.5
    n = int(sec * SR)
    x = band(noise(sec), 2500, 9000) * 0.5
    x += band((RNG.random(n) < 0.004).astype(float) * RNG.standard_normal(n), 900, 6000)
    return crossloop(x, 0.5)


@loop("heartbeat")
def _heartbeat_loop():
    sec = 1.6
    n = int(sec * SR)
    beat = sweep(70, 40, 0.18, 0.3) * env_ad(int(0.18 * SR), 0.005, 0.12, 4)
    x = at(beat, 0.0, sec) + at(beat * 0.7, 0.28, sec)
    return x[:n]


def engine(f0, rough, sec=4.0):
    t = t_axis(sec)
    ph = f0 * t
    pulse = np.sin(2 * np.pi * ph) + 0.5 * np.sin(4 * np.pi * ph) + 0.3 * np.sin(6 * np.pi * ph)
    x = band(pulse + rough * noise(sec), 40, 2500)
    return x


@loop("engine_car")
def _engine_car():
    return engine(32.0, 0.6)


@loop("engine_boat")
def _engine_boat():
    x = engine(24.0, 0.3)
    sec = len(x) / SR
    return x + band(noise(sec), 300, 2500) * 0.4


@loop("engine_plane")
def _engine_plane():
    x = engine(62.0, 0.4)
    sec = len(x) / SR
    return x + band(noise(sec), 400, 4000) * 0.5


# ── 음악 ─────────────────────────────────────────────

MSR = 32000


def mt(sec):
    return np.arange(int(sec * MSR)) / MSR


def note_hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def pluck(midi, sec, bright=1.0, decay=1.2):
    t = mt(sec)
    f = note_hz(midi)
    out = np.zeros_like(t)
    for h in range(1, 9):
        if f * h > MSR / 2 - 500:
            break
        a = (1.0 / h ** 1.25) * bright ** (h - 1)
        out += a * np.sin(2 * np.pi * f * h * t * (1 + 0.0004 * h * h)) * np.exp(-t * (1.2 + h * 0.9) / decay)
    att = np.clip(t / 0.004, 0, 1)
    return out * att


def bell(midi, sec):
    t = mt(sec)
    f = note_hz(midi)
    out = np.zeros_like(t)
    for ratio, amp, d in [(1, 1, 2.5), (2.76, 0.5, 1.2), (5.4, 0.25, 0.6), (8.9, 0.12, 0.3)]:
        out += amp * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t / d)
    return out * np.clip(t / 0.003, 0, 1)


def pad(midis, sec, attack=1.5, release=1.5, bright=0.5):
    t = mt(sec)
    out = np.zeros_like(t)
    for m in midis:
        f = note_hz(m)
        for det in (-0.004, 0.0, 0.005):
            for h in range(1, 6):
                out += (bright ** (h - 1) / h) * np.sin(2 * np.pi * f * (1 + det) * h * t + RNG.uniform(0, 6))
    e = np.clip(t / attack, 0, 1) * np.clip((sec - t) / release, 0, 1)
    return out * e / (len(midis) * 3)


def flute(midi, sec, vib=5.0):
    t = mt(sec)
    f = note_hz(midi) * (1 + 0.006 * np.sin(2 * np.pi * vib * t) * np.clip(t / 0.3, 0, 1))
    ph = np.cumsum(f) / MSR
    x = np.sin(2 * np.pi * ph) + 0.25 * np.sin(4 * np.pi * ph) + 0.08 * np.sin(6 * np.pi * ph)
    breath = RNG.standard_normal(len(t)) * 0.03
    e = np.clip(t / 0.06, 0, 1) * np.clip((sec - t) / 0.12, 0, 1)
    return (x + breath) * e


def drum(sec, f0=110, f1=55, noise_amt=0.3, decay=0.25):
    t = mt(sec)
    ph = np.cumsum(f0 + (f1 - f0) * np.clip(t / 0.08, 0, 1)) / MSR
    x = np.sin(2 * np.pi * ph) * np.exp(-t / decay)
    x += RNG.standard_normal(len(t)) * noise_amt * np.exp(-t / 0.03)
    return x


def shaker(sec=0.12):
    t = mt(sec)
    n = RNG.standard_normal(len(t))
    n = np.diff(np.concatenate([[0], n]))
    return n * np.exp(-t / 0.035) * 0.3


class Track:
    def __init__(self, sec):
        self.sec = sec
        self.n = int(sec * MSR) + int(6 * MSR)
        self.L = np.zeros(self.n)
        self.R = np.zeros(self.n)

    def put(self, x, start, gain=1.0, pan=0.0):
        s = int(start * MSR)
        if s >= self.n:
            return
        e = min(self.n, s + len(x))
        seg = x[: e - s] * gain
        self.L[s:e] += seg * np.sqrt(0.5 * (1 - pan))
        self.R[s:e] += seg * np.sqrt(0.5 * (1 + pan))

    def render(self, room=2.2, wet=0.28, loop=True):
        irl = reverb_ir_m(room, 1)
        irr = reverb_ir_m(room, 2)
        L = self.L + convolve(self.L, irl)[: self.n] * wet
        R = self.R + convolve(self.R, irr)[: self.n] * wet
        n = int(self.sec * MSR)
        if loop:
            L = loopify_m(L, n)
            R = loopify_m(R, n)
        else:
            L = L[: n + int(3 * MSR)]
            R = R[: n + int(3 * MSR)]
            f = int(3 * MSR)
            L[-f:] *= np.linspace(1, 0, f)
            R[-f:] *= np.linspace(1, 0, f)
        m = max(np.max(np.abs(L)), np.max(np.abs(R)))
        return np.stack([L, R]) * (0.8 / m)


def reverb_ir_m(sec, seed):
    r = np.random.default_rng(seed)
    t = mt(sec)
    ir = r.standard_normal(len(t)) * np.exp(-t * 6.9 / sec)
    f = np.fft.rfftfreq(len(ir), 1 / MSR)
    ir = np.fft.irfft(np.fft.rfft(ir) / (1 + (f / 3500) ** 2), len(ir))
    ir[: int(0.015 * MSR)] = 0
    return ir / np.sqrt(np.sum(ir ** 2))


def loopify_m(x, n):
    out = x[:n].copy()
    tail = x[n:]
    k = min(len(tail), n)
    out[:k] += tail[:k]
    return out


def scale_notes(root, steps, octaves=3):
    out = []
    for o in range(octaves):
        for s in steps:
            out.append(root + o * 12 + s)
    return out


def compose(name, bpm, root, steps, chords, bars, lead="flute", perc=True, mood="calm", seed=1):
    rng = np.random.default_rng(seed)
    beat = 60.0 / bpm
    bar = beat * 4
    sec = bar * bars
    tr = Track(sec)
    sc = scale_notes(root + 12, steps, 3)
    melody_prev = len(sc) // 2
    for b in range(bars):
        chord = chords[b % len(chords)]
        start = b * bar
        # 바탕 화음
        tr.put(pad([root - 12 + chord[0], root + chord[1], root + chord[2]], bar + 1.6, 1.2, 1.2, 0.45), start, 0.55 if mood != "night" else 0.7, 0.0)
        # 아르페지오(뜯는 소리)
        arp = [root + chord[0], root + chord[1], root + chord[2], root + 12 + chord[0]]
        pattern = [0, 1, 2, 3, 2, 1, 0, 2] if mood != "night" else [0, 2, 3, 2]
        step_len = bar / len(pattern)
        for i, k in enumerate(pattern):
            if mood == "night" and rng.random() < 0.4:
                continue
            tr.put(pluck(arp[k], 2.5, 0.7 if mood != "desert" else 0.85, 1.4), start + i * step_len, 0.32, -0.35 + 0.1 * k)
        # 선율: 4마디마다 한 구절, 마지막 구절은 쉼
        if (b // 2) % 4 != 3 or mood == "ending":
            pos = 0.0
            while pos < bar - 0.01:
                dur = rng.choice([beat, beat, beat * 2, beat * 0.5]) if mood != "night" else rng.choice([beat * 2, beat * 3])
                dur = min(dur, bar - pos)
                if rng.random() < (0.82 if mood != "night" else 0.55):
                    move = int(rng.choice([-2, -1, -1, 0, 1, 1, 2, 3, -3]))
                    melody_prev = int(np.clip(melody_prev + move, 3, len(sc) - 3))
                    if pos == 0.0:
                        targets = [i for i, m in enumerate(sc) if (m - root - chord[0]) % 12 in (0, (chord[1] - chord[0]) % 12, (chord[2] - chord[0]) % 12)]
                        melody_prev = min(targets, key=lambda i: abs(i - melody_prev))
                    m = sc[melody_prev]
                    if lead == "flute":
                        tr.put(flute(m, dur * 0.95 + 0.05), start + pos, 0.22, 0.15)
                    elif lead == "bell":
                        tr.put(bell(m, 3.0), start + pos, 0.2, 0.25)
                    else:
                        tr.put(pluck(m, 2.0, 0.9, 1.0), start + pos, 0.3, 0.2)
                pos += dur
        # 타악
        if perc:
            for i in range(4):
                t0 = start + i * beat
                if mood == "desert":
                    tr.put(drum(0.4, 140, 70, 0.2, 0.2), t0, 0.45 if i % 2 == 0 else 0.25, -0.1)
                    if i % 2 == 1:
                        tr.put(drum(0.2, 400, 300, 0.5, 0.06), t0 + beat * 0.5, 0.2, 0.3)
                elif mood == "camp":
                    tr.put(drum(0.35, 120, 60, 0.15, 0.18), t0, 0.35 if i in (0, 2) else 0.18, 0.0)
                    tr.put(shaker(), t0 + beat * 0.5, 0.5, 0.4)
                else:
                    if i in (0, 2):
                        tr.put(drum(0.4, 100, 50, 0.1, 0.25), t0, 0.3, 0.0)
                    tr.put(shaker(), t0 + beat * 0.5, 0.35, 0.45)
    if mood == "night":
        for k in range(int(sec / 6)):
            tr.put(bell(root + 24 + int(rng.choice(steps)), 4.0), k * 6 + rng.uniform(0, 3), 0.12, rng.uniform(-0.7, 0.7))
    return tr, sec


SONGS = {
    "title": dict(bpm=68, root=53, steps=[0, 2, 4, 6, 7, 9, 11], chords=[(0, 4, 7), (2, 6, 9), (7, 11, 14), (4, 7, 11)], bars=18, lead="flute", perc=False, mood="calm", seed=11),
    "forest": dict(bpm=92, root=50, steps=[0, 2, 3, 5, 7, 9, 10], chords=[(0, 3, 7), (5, 9, 12), (10, 14, 17), (7, 10, 14)], bars=28, lead="flute", perc=True, mood="calm", seed=12),
    "night": dict(bpm=58, root=45, steps=[0, 2, 3, 5, 7, 8, 10], chords=[(0, 3, 7), (8, 12, 15), (5, 8, 12), (7, 10, 14)], bars=16, lead="bell", perc=False, mood="night", seed=13),
    "campfire": dict(bpm=84, root=55, steps=[0, 2, 4, 5, 7, 9, 10], chords=[(0, 4, 7), (10, 14, 17), (5, 9, 12), (0, 4, 7)], bars=22, lead="pluck", perc=True, mood="camp", seed=14),
    "desert": dict(bpm=96, root=52, steps=[0, 1, 4, 5, 7, 8, 10], chords=[(0, 4, 7), (1, 5, 8), (0, 4, 7), (10, 13, 17)], bars=26, lead="pluck", perc=True, mood="desert", seed=15),
    "ending": dict(bpm=74, root=48, steps=[0, 2, 4, 5, 7, 9, 11], chords=[(0, 4, 7), (5, 9, 12), (9, 12, 16), (7, 11, 14), (0, 4, 7), (5, 9, 12), (7, 11, 14), (0, 4, 7)], bars=16, lead="flute", perc=True, mood="ending", seed=16),
}


def build_music():
    os.makedirs(MUS_DIR, exist_ok=True)
    for name, cfg in SONGS.items():
        tr, sec = compose(name, **cfg)
        loop = name != "ending"
        st = tr.render(room=2.6 if name in ("night", "title") else 2.0, wet=0.35 if name in ("night", "title") else 0.25, loop=loop)
        tmp = os.path.join("/tmp", "eg_%s.wav" % name)
        data = (np.clip(st, -1, 1) * 32767).astype(np.int16).T.copy()
        with wave.open(tmp, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(MSR)
            w.writeframes(data.tobytes())
        out = os.path.join(MUS_DIR, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "3", out], check=True)
        os.remove(tmp)
        print("music", name, "%.1fs" % sec)


def build_sfx():
    os.makedirs(SFX_DIR, exist_ok=True)
    manifest = {}
    for name, (fn, variants) in SFX.items():
        files = []
        for v in range(variants):
            x = fn()
            x = norm(np.asarray(x, dtype=float), 0.89)
            fname = "%s_%d.wav" % (name, v + 1) if variants > 1 else "%s.wav" % name
            write_wav(os.path.join(SFX_DIR, fname), x)
            files.append("res://audio/sfx/" + fname)
        manifest[name] = files
    loops = {}
    for name, fn in LOOPS.items():
        x = norm(np.asarray(fn(), dtype=float), 0.7)
        fname = "loop_%s.wav" % name
        write_wav(os.path.join(SFX_DIR, fname), x)
        loops[name] = "res://audio/sfx/" + fname
    return manifest, loops


def write_manifest(manifest, loops):
    path = os.path.join(ROOT, "scripts", "audio", "sound_manifest.gd")
    with open(path, "w", encoding="utf-8") as f:
        f.write("class_name SoundManifest\nextends RefCounted\n")
        f.write("## tools/make_audio.py가 만든 소리 목록. 손으로 고치지 말고 스크립트를 다시 돌린다.\n\n")
        f.write("const SFX := " + json.dumps(manifest, ensure_ascii=False, indent="\t") + "\n\n")
        f.write("const LOOPS := " + json.dumps(loops, ensure_ascii=False, indent="\t") + "\n\n")
        music = {k: "res://audio/music/%s.ogg" % k for k in SONGS}
        f.write("const MUSIC := " + json.dumps(music, ensure_ascii=False, indent="\t") + "\n")


if __name__ == "__main__":
    only = sys.argv[1] if len(sys.argv) > 1 else "all"
    m, l = build_sfx() if only in ("all", "sfx") else ({}, {})
    if only in ("all", "sfx"):
        write_manifest(m, l)
        print("sfx", sum(len(v) for v in m.values()), "files,", len(l), "loops")
    if only in ("all", "music"):
        build_music()
