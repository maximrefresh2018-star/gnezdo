"""Original, non-musical game interface and fictional emitter sound effects."""
from pathlib import Path
import numpy as np, wave
A=Path(__file__).resolve().parents[1]/"assets/sfx";A.mkdir(exist_ok=True)
sr=24000; rng=np.random.default_rng(413)
def synth(name,seconds,fn):
    t=np.arange(int(seconds*sr),dtype=np.float64)/sr
    x=np.asarray(fn(t),np.float64)
    x*=np.minimum(1,t/.003)*np.minimum(1,(seconds-t)/.008)
    peak=max(np.max(np.abs(x)),1e-8)
    x=np.clip(x/peak*.75,-1,1)
    with wave.open(str(A/(name+".wav")),"wb") as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(sr)
        w.writeframes((x*32767).astype("<i2").tobytes())
def noise(t):
    x=rng.normal(0,1,len(t));return np.convolve(x,np.array([.18,.34,.30,.18]),mode="same")
def burst(t,base,a,d):
    phase=2*np.pi*(base*t+(a/d)*(1-np.exp(-d*t)))
    return np.sin(phase)
for n,base,dur,decay in [("pulse",110,.175,30),("close",75,.260,18),("precision",160,.245,24),("support",125,.116,37)]:
    synth(n,dur,lambda t,b=base,q=decay: .52*noise(t)*np.exp(-q*t)+.47*burst(t,b,1000,q)*np.exp(-q*t*.7)+.21*np.sin(2*np.pi*b*t)*np.exp(-q*t*.54))
synth("reload",.36,lambda t: sum((.5*noise(t)+.3*np.sin(2*np.pi*950*t))*np.exp(-70*np.maximum(0,t-a))*(t>=a) for a in [.018,.11,.21,.29]))
synth("swap",.16,lambda t: .64*noise(t)*np.exp(-26*t)*np.sin(2*np.pi*9*t)+.35*burst(t,240,600,29)*np.exp(-27*t))
synth("contact",.13,lambda t: (.68*noise(t)+.2*np.sin(2*np.pi*135*t))*np.exp(-31*t))
synth("damage",.18,lambda t: (.58*noise(t)+.5*burst(t,95,160,20))*np.exp(-18*t))
synth("confirm",.11,lambda t: (.6*burst(t,430,210,35)+.14*noise(t))*np.exp(-17*t))
synth("heal",.23,lambda t: .65*burst(t,320,-100,9)*np.exp(-9*t))
