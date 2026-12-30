"""Soft engine, tyre, pickup and impact sounds for v0.3.5. Needs numpy and ffmpeg.
The engine is cut from Pixabay recording 339224 by jadeallencook. See CREDITS.md."""
from pathlib import Path
import subprocess, wave
import numpy as np
root = Path(__file__).resolve().parents[1]
out = root/'game/assets/fx'
SR = 48000
rng = np.random.default_rng(35)

def save(name, x, peak):
    x = x*peak/np.abs(x).max()
    with wave.open(str(out/(name+'.wav')), 'wb') as w:
        w.setparams((1, 2, SR, 0, 'NONE', ''))
        w.writeframes((x*32767).astype('<i2').tobytes())

def shape(x, gain):
    """Zero-phase filter. gain maps frequency in Hz to amplitude."""
    f = np.fft.rfftfreq(len(x), 1/SR)
    return np.fft.irfft(np.fft.rfft(x)*gain(np.maximum(f, 1)), len(x))

def band(low, high, order=2):
    return lambda f: 1/np.sqrt((1+(low/f)**(2*order))*(1+(f/high)**(2*order)))

def loop(x, length, fade):
    """Overlap the tail onto the head at the offset where the engine phase agrees."""
    head = x[:fade]
    best = max(range(length, length+1200, 3), key=lambda n: np.dot(head, x[n:n+fade]))
    r = np.dot(head, x[best:best+fade])/np.sqrt(np.dot(head, head)*np.dot(x[best:best+fade], x[best:best+fade]))
    t = np.linspace(0, 1, fade)
    # Constant power for partly correlated signals.
    a, b = np.sin(t*np.pi/2), np.cos(t*np.pi/2)
    y = x[:best].copy()
    y[:fade] = (head*a + x[best:best+fade]*b)/np.sqrt(1+2*a*b*max(r, 0))
    return y

# Engine: 42-47 s holds a steady 83 Hz firing note. Lift its harmonics out of the
# road noise and roll off hiss.
raw = subprocess.run(['ffmpeg','-v','error','-ss','41.5','-t','6.2','-i',str(root/'.tools/v5/pixabay-339224.mp3'),
    '-ac','1','-ar',str(SR),'-f','f32le','-'], check=True, capture_output=True).stdout
engine = np.frombuffer(raw, '<f4').astype(float)
def tone(f):
    lift = sum(np.exp(-((f-83.2*k)/(3+1.5*k))**2) for k in range(1, 9))
    # Keep enough body above 150 Hz to be heard on laptop speakers.
    return band(72, 700)(f)*(1+1.1*lift)*(1+.5*np.exp(-(np.log2(f/240)/1.0)**2))
save('drive', loop(shape(engine, tone)[SR//4:], int(SR*4.6), int(SR*.6)), .8)

# Tyres: soft broadband rub, without the old 1 kHz whistle.
noise = rng.standard_normal(SR*3)
save('skid', loop(shape(noise, band(260, 950)), int(SR*2.2), int(SR*.4)), .5)

def note(freq, start, length, decay, level):
    """Rounded mallet note. The slow attack removes the click."""
    t = np.arange(int(SR*length))/SR - start
    env = np.where(t > 0, np.sin(np.clip(t/.016, 0, 1)*np.pi/2)**2*np.exp(-np.maximum(t, 0)/decay), 0)
    return level*env*(np.sin(2*np.pi*freq*t) + .16*np.sin(4*np.pi*freq*t)*np.exp(-np.maximum(t, 0)/.06))
def end(x, seconds=.08):
    n = int(SR*seconds); x[-n:] *= np.cos(np.linspace(0, np.pi/2, n))**2
    return x
save('pickup', end(note(523.25, 0, .62, .13, .8) + note(783.99, .085, .62, .16, 1)), .7)

def thud(top, low, drop, decay, length, rub):
    t = np.arange(int(SR*length))/SR
    phase = 2*np.pi*np.cumsum(low+(top-low)*np.exp(-t/drop))/SR
    env = np.sin(np.clip(t/.009, 0, 1)*np.pi/2)**2*np.exp(-t/decay)
    body = np.sin(phase) + .6*np.sin(2*phase)*np.exp(-t/.09)
    pad = shape(rng.standard_normal(len(t)), band(170, 560))
    return end(env*body + rub*env*np.exp(-t/.09)*pad/np.abs(pad).max())
save('bump', thud(270, 145, .05, .085, .42, 1.5), .8)
save('bump_heavy', thud(190, 88, .07, .14, .7, 1.8), .85)
