"""A single loose pellet striking the tamer's split bronze shell. NumPy only."""
import numpy as np
from pass_foley import Take, write


def bronze():
    shell=Take(1.63,721)
    out=np.zeros_like(shell.t)
    # Split, slightly unequal lobes beat against one another. The pellet
    # rebounds with less high end each time and damps the inner wall.
    modes=[(452, .47,6.4),(459.6,.26,7.2),(1149,.56,3.81),(1155.7,.31,4.61),
           (1927,.38,8.6),(2742,.21,8.1),(3397,.26,11.5),(5217,.11,19.),(6880,.063,24.)]
    for start,force in [(.003,.13),(.033,1.),(.149,.36),(.205,.125)]:
        t=np.maximum(0.,shell.t-start)
        edge=1.-np.exp(-t*1850)
        out+=force*edge*np.exp(-t*119)*(.65*shell.band(816,612)+.19*shell.band(5050,1947))
        for f,gain,loss in modes:
            phase=shell.rng.uniform(-.63,.85)
            ring=np.sin(2*np.pi*f*t+phase)*np.exp(-loss*t)
            out+=gain*force**(1.+f*.00011)*edge*ring
    # A quiet rattle as the two suspension loops turn against one another.
    for start in [.0,.012,.029,.041,.076,.182,.224]:
        t=np.maximum(0.,shell.t-start)
        contact=(1.-np.exp(-t*2250.))*np.exp(-t*112.)
        out+=contact*(.065*shell.band(3800,1360)+.055*shell.band(6710,2030))
        out+=.079*contact*np.sin(t*2*np.pi*3075.)
    for delay,gain in [(467,.124),(977,.077),(1610,.058),(2401,.028)]:
        out[delay:]+=gain*out[:-delay]
    out*=np.minimum(1.,(shell.t[-1]-shell.t)*16.)
    return out


if __name__=="__main__":
    write("shell",bronze(),.096)
