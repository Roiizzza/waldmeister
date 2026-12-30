"""Erzeugt alle Klänge selbst (keine fremden Aufnahmen). python3 toene.py"""
import numpy as np, wave, os
R = 22050
rng = np.random.default_rng(5)
HIER = os.path.dirname(os.path.abspath(__file__))
def t(s): return np.arange(int(R * s)) / R
def schreib(name, x, laut=0.8):
    x = x / (np.abs(x).max() + 1e-9) * laut
    with wave.open(os.path.join(HIER, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((x * 32767).astype("<i2").tobytes())
def tief(x, k):
    y = np.convolve(x, np.ones(k) / k, mode="same"); return y
def nahtlos(x, n=4000):
    a = np.linspace(0, 1, n); y = x[:-n].copy(); y[:n] = x[:n] * a + x[-n:] * (1 - a); return y
def ton(f, s, ober=(1, .4, .15), abkling=3.0):
    x = t(s); y = sum(a * np.sin(2 * np.pi * f * (i + 1) * x) for i, a in enumerate(ober))
    return y * np.exp(-x * abkling) * np.minimum(1, x * 90)
def mische(ziel, teil, bei):
    i = int(bei * R); n = min(len(teil), len(ziel) - i)
    if n > 0: ziel[i:i + n] += teil[:n]

x = t(8); w = tief(rng.standard_normal(len(x)), 24) * (0.7 + 0.3 * np.sin(2 * np.pi * x / 4) * np.sin(2 * np.pi * x / 2.7))
schreib("wind", nahtlos(w), 0.6)
r = rng.standard_normal(R * 5); r = r - tief(r, 6)
for i in rng.integers(0, len(r) - 300, 900): r[i:i + 120] += rng.standard_normal(120) * np.exp(-np.arange(120) / 25) * 2.5
schreib("regen", nahtlos(r), 0.5)
# Vogelgezwitscher
v = np.zeros(R * 12)
for k in range(26):
    start = rng.uniform(0, 11.3); f0 = rng.uniform(2400, 4200)
    for n in range(rng.integers(2, 6)):
        x = t(0.09); f = f0 + 900 * np.sin(x * 70) + rng.uniform(-200, 500) * x * 8
        mische(v, np.sin(2 * np.pi * np.cumsum(f) / R) * np.sin(np.pi * x / 0.09) ** 2 * rng.uniform(.3, 1), start + n * 0.12)
schreib("voegel", v, 0.35)
# Kuhglocke: unharmonische Teiltöne
def glocke(f, s=0.9):
    x = t(s); return sum(a * np.sin(2 * np.pi * f * m * x) * np.exp(-x * d) for m, a, d in [(1, 1, 4), (1.48, .7, 5), (2.09, .5, 7), (2.77, .3, 9)])
g = np.zeros(R * 9)
for k in range(34): mische(g, glocke(rng.choice([520, 587, 660, 740])) * rng.uniform(.2, 1), rng.uniform(0, 8))
schreib("glocken", g, 0.4)
r_ = np.zeros(int(R * 1.3))
for k, f in enumerate([660, 660, 784]): mische(r_, glocke(f, 0.7), k * 0.22)
schreib("ruf", r_, 0.7)
# Muh: Sägezahn mit wandernden Formanten
x = t(1.3); f = 130 - 28 * x / 1.3 + 14 * np.sin(np.pi * x / 1.3)
ph = np.cumsum(f) / R; saege = 2 * (ph % 1) - 1
m = tief(saege, 14) + 0.5 * np.sin(2 * np.pi * ph * 2) * np.sin(np.pi * x / 1.3)
schreib("muh", m * np.sin(np.pi * x / 1.3) ** 0.6, 0.7)
def wau(s=0.16):
    x = t(s); f = 520 - 2000 * x; ph = np.cumsum(f) / R
    return (tief(2 * (ph % 1) - 1, 5) + 0.3 * rng.standard_normal(len(x))) * np.sin(np.pi * x / s) ** 0.5
b = np.zeros(int(R * 0.55)); mische(b, wau(), 0); mische(b, wau(), 0.26); schreib("wau", b, 0.6)
x = t(0.35); s = rng.standard_normal(len(x)); s = s - tief(s, 4)
schreib("sense", s * np.sin(np.pi * x / 0.35) ** 2 * np.linspace(.4, 1, len(x)), 0.45)
y = np.zeros(int(R * 0.6))
for k, f in enumerate([988, 1319]): mische(y, ton(f, 0.45, abkling=7), k * 0.09)
schreib("muenze", y, 0.6)
x = t(0.16); schreib("plopp", np.sin(2 * np.pi * np.cumsum(300 + 2500 * x) / R) * np.exp(-x * 22), 0.6)
y = np.zeros(int(R * 1.6))
for k, f in enumerate([523, 659, 784, 1047]): mische(y, ton(f, 1.0, abkling=3.5), k * 0.13)
schreib("fanfare", y, 0.65)
x = t(2.6); d = tief(rng.standard_normal(len(x)), 90) * np.exp(-x * 1.4) * (1 + 0.6 * np.sin(x * 23)); d[:R // 20] *= 3
schreib("donner", d, 0.9)
x = t(2.0); wh = np.sin(2 * np.pi * np.cumsum(330 + 240 * np.sin(np.pi * np.minimum(x / 1.6, 1))) / R)
schreib("wolf", wh * np.sin(np.pi * x / 2.0) ** 0.7, 0.5)
x = t(1.5); schreib("bahn", nahtlos(np.sin(2 * np.pi * 82 * x) + 0.4 * np.sin(2 * np.pi * 164 * x) + tief(rng.standard_normal(len(x)), 8) * (1 + np.sin(2 * np.pi * 9 * x)), 2000), 0.4)
# Musik: eigener Ländler im Dreivierteltakt
schlag = 0.36
akk = {"C": (130.8, [262, 330, 392]), "F": (174.6, [262, 349, 440]), "G": (196.0, [247, 294, 392]), "a": (110.0, [262, 330, 440])}
folge = ["C", "C", "G", "C", "F", "C", "G", "C", "a", "F", "G", "C", "F", "C", "G", "C"]
skala = {"C": [523, 659, 784, 1047], "F": [698, 880, 1047, 587], "G": [587, 784, 988, 698], "a": [880, 659, 1047, 523]}
mel = np.zeros(int(R * schlag * 3 * len(folge)) + R)
mr = np.random.default_rng(11)
for i, a in enumerate(folge):
    bass, noten = akk[a]; start = i * 3 * schlag
    mische(mel, ton(bass, 0.6, (1, .5, .2), 4) * 0.7, start)
    for k in (1, 2):
        for n in noten: mische(mel, ton(n, 0.3, (1, .25), 9) * 0.17, start + k * schlag)
    pos = 0.0
    while pos < 2.9:
        l = mr.choice([0.5, 1.0]) if pos < 2.0 else 1.0
        f = skala[a][mr.integers(0, 4)]
        mische(mel, ton(f, l * schlag * 1.4, (1, .55, .35, .12), 3.2) * 0.42, start + pos * schlag)
        pos += l
n = int(R * schlag * 3 * len(folge))
mel[:len(mel) - n] += mel[n:]
schreib("musik", mel[:n], 0.55)
