import math, random, array, wave
from pathlib import Path
S=22050
TAU=math.tau
dest=Path('art/audio')
def write(name, signal):
    buf=array.array('h', (int(29000*max(-1,min(1,x))) for x in signal))
    with wave.open(str(dest/(name+'.wav')), 'wb') as w:
        w.setparams((1,2,S,0,'NONE',''))
        w.writeframes(buf.tobytes())
def oscillator(freq,t):
    return math.sin(TAU*freq*t)
def cue(name,duration,tones,sweep=0,noise=0):
    rng=random.Random(37)
    def samples():
        for i in range(int(S*duration)):
            t=i/S
            tone=sum(oscillator(f+sweep*t,t)*0.75+oscillator(f*2.01+sweep*t,t)*0.12 for f in tones)/len(tones)
            yield (tone+(rng.random()*2-1)*noise)*min(1,t/.008)*math.exp(-4.8*t/duration)
    write(name,samples())
cue('dash',.23,[220,327],-350,.48)
cue('warn',.17,[610,813],60,.04)
cue('hit',.38,[106,133],-65,.18)
cue('draft',.65,[261.63,392,523.25],32)
cue('pick',.52,[329.63,493.88,659.25],30)
cue('rule',.43,[587.33,880],-12)
cue('king',1.75,[65.4,97.99,130.8],-12,.12)
cue('clear',1.25,[261.63,329.63,392,523.25],22)
cue('graze',.16,[790,1185],-97,.015)
cue('split',.46,[152,239,383],-129,.21)
cue('event',1.0,[99,147,222,333],64,.09)
def music(name,bpm,hard):
    beat=60/bpm
    n=round(beat*32*S)
    track=[0.0]*n
    rng=random.Random(51)
    roots=([43,38,42,35] if name == "fracture" else ([36,32,34,31] if hard else [38,34,41,36]))
    def hz(m): return 440*2**((m-69)/12)
    def add(start,length,formula):
        for i in range(int(length*S)):
            t=i/S
            track[(round(start*S)+i)%n]+=formula(t)
    for b in range(32):
        root=roots[b//8]
        add(b*beat,.24,lambda t: .46*min(t/.007,1)*math.exp(-19*t)*oscillator(46+49*math.exp(-30*t),t))
        if b%2==1:
            add(b*beat,.14,lambda t: .16*min(t/.012,1)*math.exp(-29*t)*(rng.random()*2-1+oscillator(174,t)))
        for j in range(2):
            add((b+j*.5)*beat,.045,lambda t: .09*min(t/.006,1)*math.exp(-78*t)*(rng.random()*2-1))
            note=root+([12,12,19,24,12,15,19,15] if hard else [12,19,27,24,31,27,19,12])[(b*2+j)%8]
            freq=hz(note)
            add((b+j*.5)*beat,beat*.61,lambda t: .33*min(t/.02,1)*math.exp(-11*t)*(oscillator(freq,t)+.37*oscillator(freq*2,t)))
        if b%4==0:
            for interval in [12,19,27]:
                freq=hz(root+interval)
                add(b*beat,beat*4,lambda t: .11*math.sin(math.pi*t/(beat*4))*(oscillator(freq,t)+.35*oscillator(freq*1.002,t)))
    write(name,track)
music('orbit',111,False)
music('escapement',139,True)
music("fracture",126,True)
