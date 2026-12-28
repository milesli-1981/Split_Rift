"""Render the falling rush of air under the five relics. NumPy only."""
from pathlib import Path
import wave
import numpy as np

RATE = 32000
DEST = Path(__file__).resolve().parents[2] / "rift/music/foley/sword_wind.wav"


def flight():
    rng = np.random.default_rng(90023)
    t = np.arange(round(RATE * .94)) / RATE
    hz = np.fft.rfftfreq(len(t), 1 / RATE)

    def air(center, width):
        band = np.exp(-.5 * ((hz - center) / width) ** 2)
        band *= 1 - np.exp(-(hz / min(81, width * .44)) ** 2)
        data = np.fft.irfft(band * np.fft.rfft(rng.standard_normal(len(t))), n=len(t))
        return data / data.std()

    def gust(start, rise, tail):
        dt = np.maximum(0, t - start)
        return (1 - np.exp(-dt / rise)) ** 2 * np.exp(-dt / tail)

    def hiss(center, width, end, drift):
        # Slide a noise band down as each edge passes the listener.
        phase = np.cumsum(end + (center - end) * np.exp(-t / drift)) * (2 * np.pi / RATE)
        return air(0, width) * np.cos(phase) + air(0, width) * np.sin(phase)

    # Weight under the leader, a hard bevel then a narrower, receding slipstream.
    v = .36 * air(262, 132) * gust(0, .019, .108)
    v += .37 * hiss(2060, 517, 598, .094) * gust(0, .004, .067)
    v += .14 * air(5720, 1920) * gust(.002, .004, .052)
    v += .37 * hiss(1265, 217, 317, .123) * gust(.009, .029, .21)
    v += .29 * hiss(1611, 29, 790, .197) * gust(.026, .079, .19)
    v += .18 * hiss(2357, 114, 1267, .181) * gust(.0, .094, .21)
    v += .153 * hiss(1013, 55, 296, .118) * gust(.061, .043, .21)
    for k, delta in enumerate((.0, .016, .024, .046, .060)):
        whoosh = hiss(2674 + 112 * k, 157, 735 - 86 * k, .091 + .01 * k)
        v += whoosh * gust(delta, .031, .168) * (.093 - .01 * k)
    # A thin, irregular metallic ring over the noise. No regular pulse.
    for f, level in [(3971, .051), (2381, .057), (1639, .029)]:
        wobble = .00094 * np.cumsum(rng.standard_normal(len(t)))
        v += level * gust(.0, .002, .213) * np.sin(2 * np.pi * (t * f + wobble))
    for delay, gain in [(.037, .153), (.081, .14), (.147, .086), (.221, .058)]:
        n = round(delay * RATE)
        v[n:] += gain * v[:-n].copy()
    v *= np.minimum(1, (t[-1] - t) / .072)
    v = np.tanh(v * 1.04)
    return (v * (26300 / np.max(np.abs(v)))).astype("<i2")


if __name__ == "__main__":
    with wave.open(str(DEST), "wb") as out:
        out.setparams((1, 2, RATE, 0, "NONE", "NONE"))
        out.writeframes(flight().tobytes())
