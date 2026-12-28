"""Render four original mono flight effects with deterministic noise and impacts.

Wind, broken water and leaves are seamless. The lamp is a short one-shot.
Only NumPy is required. All signals are independent of the score.
"""
from pathlib import Path
import wave
import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parents[2] / "rift/music/foley"


def write(name, sound, rms):
    x = sound - sound.mean()
    x *= rms / x.std()
    x = np.tanh(1.17 * x) / 1.17
    print(name, len(x), "rms %.2f dB" % (20 * np.log10(x.std())))
    with wave.open(str(OUT / (name + ".wav")), "wb") as target:
        target.setparams((1, 2, RATE, 0, "NONE", "NONE"))
        target.writeframes((32767 * x).astype("<i2").tobytes())


class Take:
    def __init__(self, seconds, seed):
        self.rng = np.random.default_rng(seed)
        self.t = np.arange(round(seconds * RATE)) / RATE
        self.freq = np.fft.rfftfreq(len(self.t), 1. / RATE)

    def band(self, frequency, sigma, cut=35):
        f = self.freq
        window = np.exp(-.5 * ((f - frequency) / sigma) ** 2)
        window *= 1 - np.exp(-(f / cut) ** 2)
        noise = np.fft.rfft(self.rng.standard_normal(len(self.t)))
        x = np.fft.irfft(noise * window, len(self.t))
        return x / x.std()

    def envelope(self, hz):
        return .62 + .37 * np.tanh(self.band(.3, hz, .17))

    def grains(self, count, water):
        x = np.zeros_like(self.t)
        rng = self.rng
        for _ in range(count):
            at = rng.integers(len(x))
            dur = rng.uniform(.008, .09) if water else rng.uniform(.003, .035)
            t = np.arange(int(RATE * dur)) / RATE
            env = np.exp(-5.6 * t / dur) * np.minimum(1, 63 * t / dur)
            if water:
                # Ringing of tiny entrained bubbles with a very short rise in pitch.
                f = np.exp(rng.uniform(np.log(440), np.log(5720)))
                env *= np.sin(2 * np.pi * t * f * (1 + .2 * t / dur))
            else:
                # Papery impacts. Difference the noise for a dry top end.
                noise = rng.standard_normal(len(t) + 1)
                env *= np.diff(noise)
            x[(at + np.arange(len(t))) % len(x)] += env * rng.uniform(.17, 1)
        return x / x.std()


if __name__ == "__main__":
    wind = Take(4.42, 6931)
    air = wind.band(182, 92, 73) * (.83 + .29 * wind.envelope(2.1))
    air += .59 * wind.band(427, 213) * wind.envelope(1.44)
    air += .19 * wind.band(801, 61) * wind.envelope(.57)
    air += .31 * wind.band(1695, 688) * wind.envelope(4.43)
    air += .11 * wind.band(4800, 1414)
    write("pass_wind", air, .147)

    water = Take(3.61, 9781)
    crest = water.band(423, 236, 119) + .94 * water.band(1450, 730, 613)
    crest *= .57 + .45 * water.envelope(5.8)
    crest += 1.02 * water.band(4120, 1693) * water.envelope(12.)
    crest += .53 * water.grains(1917, True) * water.envelope(5.)
    crest += .22 * water.grains(316, True) * water.envelope(1.6)
    write("pass_water", crest, .172)

    foliage = Take(3.19, 3169)
    leaves = foliage.grains(907, False) * foliage.envelope(11.)
    leaves += .89 * foliage.band(2562, 636) * foliage.envelope(16.)
    leaves += .63 * foliage.band(6381, 2014) * foliage.envelope(21.)
    leaves += .69 * foliage.band(812, 449) * foliage.envelope(7.)
    leaves *= .4 + foliage.envelope(3.5)
    write("pass_leaves", leaves, .152)

    lamp = Take(.78, 716)
    x = np.zeros_like(lamp.t)
    for start, level, shift in [(0., .65, .97), (.074, 1., 1.), (.211, .28, 1.08)]:
        t = np.maximum(0, lamp.t - start)
        env = 1 - np.exp(-t * 820)
        x += level * env * lamp.band(1194, 822) * np.exp(-t * 67)
        for f, strength, decay in [(801, 1., 31), (1451, .48, 14), (3385, .27, 8), (4397, .17, 13)]:
            x += level * strength * env * np.sin(2 * np.pi * t * f * shift) * np.exp(-decay * t)
    x *= np.minimum(1, (lamp.t[-1] - lamp.t) * 27)
    write("pass_lamp", x, .115)
