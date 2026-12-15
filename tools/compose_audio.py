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

cue('menu_hover', .12, [651, 1012], -9, .025)
cue('menu_open', .35, [247, 370, 494], -14)
def portal_entry():
    rng = random.Random(812)
    for i in range(round(0.81 * S)):
        t = i / S
        click = .21 * min(t / .003, 1) * math.exp(-42 * t) * (oscillator(730, t) + .35 * oscillator(1380, t))
        swell = .31 * math.sin(math.pi * t / .81) ** 2 * oscillator(87 + 69 * t, t)
        shimmer = 0.0
        for index, tone in enumerate((294, 440, 587, 880)):
            strike = t - index * .073
            if strike >= 0:
                shimmer += .11 * min(strike / .018, 1) * math.exp(-4.2 * strike) * (
                    oscillator(tone, strike) + .24 * oscillator(tone * 2.009, strike)
                )
        air = .10 * math.sin(math.pi * t / .81) ** 3 * (rng.random() * 2 - 1)
        yield click + swell + shimmer + air

write('menu_enter', portal_entry())

def observatory():
    beat = 0.71
    count = int(S * beat * 32)
    track = [0.0] * count
    rng = random.Random(391)

    def overlay(start, length, sound):
        for i in range(int(length * S)):
            track[(int(start * S) + i) % count] += sound(i / S)

    def note(midi):
        return 440 * 2 ** ((midi - 69) / 12)

    chords = [(38, 45, 53, 57), (34, 41, 50, 57), (41, 45, 52, 55), (36, 43, 50, 52)]
    for i, chord in enumerate(chords):
        start = i * beat * 8
        for j, pitch in enumerate(chord):
            freq = note(pitch)
            overlay(start + j * 0.037, beat * 8,
                    lambda t: .14 * min(t / .48, 1) * min((beat * 8 - t) / .60, 1)
                    * (.65 * oscillator(freq, t) + .23 * oscillator(freq * 1.005, t)
                       + .11 * oscillator(freq * 2, t) + .07 * oscillator(freq * 3.002, t)))
        for j, p in enumerate((2, 3, 1, 3, 2, 1)):
            freq = note(chord[p] + (12 if j in (0, 1, 3) else 0))
            overlay(start + (j + 0.5*(j%2)) * beat * 1.20, 2.95,
                    lambda t: .37 * min(t / .011, 1) * math.exp(-2.8*t)
                    * (oscillator(freq, t) + .31 * oscillator(freq*2.004, t)
                       + .12 * oscillator(freq*3.01, t)))
        for j in range(8):
            freq = 1250 if j%2 else 1670
            overlay(start + j * beat, .085,
                    lambda t: .16 * min(t / .0035, 1) * math.exp(-46*t)
                    * (0.69 * oscillator(freq, t) + 0.31 * (rng.random()*2 - 1)))
    write('observatory', track)

observatory()


cue('boss_shift', .88, [83, 125, 188, 251], 36, .12)
cue('combo', .67, [349.23, 523.25, 698.46, 1046.5], 17, .035)
cue('intercept', .31, [227, 389, 683], -94, .12)
cue('time_shift', .62, [469, 739, 1051], -150, .025)
