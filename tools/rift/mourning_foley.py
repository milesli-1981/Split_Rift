"""Four short dry tracks for the wedding lantern. Run with NumPy.
Each file starts on a Duel cue. The hand on the paper has no release sound.
"""
import numpy as np
from pass_foley import Take, write

TAU = np.pi * 2


def air(take, dark=False):
    # An irregular draught through a slit in paper. The bands do not
    # share envelopes, so the air narrows and catches against the fibres.
    breath = .64 * take.band(312, 100, 109) * take.envelope(5.4)
    breath += .38 * take.band(741, 95) * take.envelope(6.8)
    breath += .21 * take.band(1131, 123) * take.envelope(8.1)
    breath += (.06 if dark else .19) * take.band(2504, 615) * take.envelope(10.)
    breath += .059 * take.band(5170, 1540) * take.envelope(11.)
    return breath


def tap(take, at, size):
    # Light contact with wood behind stretched silk.
    t = np.maximum(take.t - at, 0.)
    body = 1.12 * np.sin(TAU * 317 * size * t) * np.exp(-44*t)
    body += .52 * np.sin(TAU * 525 * size * t) * np.exp(-66*t)
    body += .68 * np.sin(TAU * 143 * size * t) * np.exp(-23*t)
    skin = (.73*take.band(977, 420) + .32*take.band(3011, 670)) * np.exp(-220*t)
    return (1. - np.exp(-1570*t)) * (body+skin)


def pendant(t, rate):
    # Hanging bronze chimes, with a beating, slightly falling partial.
    ring = np.zeros_like(t)
    modes = [(437, .4, 5.), (443.5, .36, 5.9), (967, .38, 4.7),
             (976.2, .23, 6.9), (1760, .15, 8.5), (3145, .061, 14.)]
    for f, gain, loss in modes:
        phase = f*rate*(t-.019*t*t) + .032*np.sin(21*t)
        ring += gain*np.sin(TAU*phase)*np.exp(-t*loss)
    return ring * (1. - np.exp(-235*t))


def finish(take, name, audio, rms):
    for offset, gain in ((711,.15), (1151,-.114), (2365,.081), (3662,.052)):
        audio[offset:] += gain * audio[:-offset]
    edge = np.minimum(take.t * 1700, (take.t[-1]-take.t)*38.)
    write("veil_"+name, audio*np.clip(edge, 0., 1.), rms)


def arrive():
    take = Take(1.54, 4053)
    t = take.t
    # Hinged door settling, then a chime heard from inside it.
    x = .38*tap(take, .012, .62)
    x += (take.band(103, 39, 66)*.36 + take.band(212, 12)*.17)*np.exp(-3.3*t)
    x += .69*air(take, True)*np.exp(-((t-.41)/.304)**2)
    x += .18*pendant(np.maximum(.513-t, 0.), .838)
    x += .71*pendant(np.maximum(t-.539, 0.), .67)
    x += .042*take.grains(390, False)*np.exp(-((t-.5)/.263)**2)
    finish(take, "arrival", x, .135)


def hand():
    take = Take(.452, 1193)
    t = take.t
    x = .59*tap(take, .004, 1.13) + .89*tap(take, .187, .878)
    x += air(take) * (.12+.881*np.exp(-((t-.366)/.097)**2))
    x += .049*take.grains(215, False)*np.exp(-((t-.228)/.133)**2)
    x += .14*pendant(t[-1]-t, 1.14)
    finish(take, "knock", x, .143)


def open_paper():
    take = Take(.966, 6137)
    t = take.t
    x = .79*pendant(t, 1.125)
    x += .62*air(take)*np.exp(-((t-.105)/.141)**2)
    x += .076*take.grains(671, False)*np.exp(-((t-.087)/.109)**2)
    x += .36*take.band(191, 65, 90)*np.exp(-6.9*t)
    x += .132*air(take, True)*np.exp(-((t-.43)/.25)**2)
    finish(take, "open", x, .125)


def snuff():
    take = Take(1.27, 637)
    t = take.t
    x = .53*tap(take, .009, .73)
    x += .112*take.grains(809, False)*np.exp(-5.4*t)
    x += .47*air(take)*np.exp(-((t-.172)/.139)**2)
    x += .47*air(take, True)*np.exp(-((t-.454)/.253)**2)
    x += .34*pendant(t, .617)
    x += .166*take.band(92, 29, 74)*np.exp(-3.1*t)
    finish(take, "snuff", x, .136)


if __name__ == "__main__":
    arrive()
    hand()
    open_paper()
    snuff()
