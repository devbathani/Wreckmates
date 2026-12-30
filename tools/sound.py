"""Cut, normalize and crossfade original Sound sessions. Reproduces the runtime WAVs."""
from pathlib import Path
import array, wave
root=Path(__file__).resolve().parents[1]
folder=root/'game/assets/fx'
def read(length):
    with wave.open(str(next((root/'.tools/fx').glob(f'music-{length}s*.wav')))) as w:
        assert w.getframerate()==48000 and w.getnchannels()==2
        v=array.array('h',w.readframes(w.getnframes()))
        return [(a+b)/2 for a,b in zip(v[::2],v[1::2])]
def render(name,v,loop=False):
    n=len(v)
    if loop:
        l=min(6000,n//5)
        tail=v[-l:]
        v=v[:-l]
        for i in range(l):v[i]=v[i]*i/l+tail[i]*(1-i/l)
    else:
        for i in range(n):v[i]*=min(1,i/120,(n-i)/1800)
    g=26500/max(map(abs,v))
    with wave.open(str(folder/(name+'.wav')),'wb') as w:
        w.setparams((1,2,48000,0,'NONE',''))
        w.writeframes(array.array('h',(int(x*g) for x in v)).tobytes())
a,b=read(16),read(12)
for name,src,x,y,loop in [
 ('idle',a,.55,3.8,True),('saw',a,4.32,7.99,True),('crunch',a,10.43,11.85,False),
 ('launch',a,13.96,15.38,False),('bang',b,0,1.35,False),('clack',b,1.98,2.45,False),
 ('ping',b,2.72,3.75,False),('air',b,4.68,5.47,True),('boost',b,4.14,5.57,False),
 ('zap',b,5.57,8.72,False),('ice',b,9.96,10.88,False),('thump',b,10.97,11.98,False)]:
    render(name,src[round(x*48000):round(y*48000)],loop)
# The engine, tyre, pickup and impact sounds come from smooth.py.
