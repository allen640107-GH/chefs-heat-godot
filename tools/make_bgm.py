#!/usr/bin/env python3
"""《火候大師》配樂產生器：用 Python 寫 MIDI（真實樂器編制），FluidSynth + FluidR3_GM 音色庫渲染，
再以 ffmpeg 做循環頭尾 crossfade、響度整理，輸出 OGG。
輸出：assets/audio/bgm_bistro_chill.ogg / bgm_cooking_upbeat.ogg / bgm_danger_layer.ogg /
      bgm_result_success.ogg / bgm_result_fail.ogg"""
import struct, subprocess, os, sys, random
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'assets', 'audio')
TMP = '/workspace/chefs_heat_raw/bgm'
SF2 = '/usr/share/sounds/sf2/FluidR3_GM.sf2'
PPQ = 480
os.makedirs(TMP, exist_ok=True)

def vlq(n):
    b = [n & 0x7f]; n >>= 7
    while n:
        b.append((n & 0x7f) | 0x80); n >>= 7
    return bytes(reversed(b))

class Midi:
    def __init__(self, bpm):
        self.bpm = bpm
        self.ev = []  # (tick, order, bytes)
    def add(self, tick, order, data):
        self.ev.append((int(round(tick)), order, bytes(data)))
    def program(self, ch, prog):
        self.add(0, 0, [0xC0 | ch, prog])
    def cc(self, ch, ctrl, val, tick=0):
        self.add(tick, 0, [0xB0 | ch, ctrl, val])
    def note(self, ch, pitch, start_beat, dur_beat, vel):
        s = start_beat * PPQ; e = (start_beat + dur_beat) * PPQ
        self.add(s, 2, [0x90 | ch, pitch, max(1, min(127, int(vel)))])
        self.add(e, 1, [0x80 | ch, pitch, 0])
    def write(self, path, end_beat):
        tempo = int(60_000_000 / self.bpm)
        tr = bytes([0x00, 0xFF, 0x51, 0x03]) + tempo.to_bytes(3, 'big')
        evs = sorted(self.ev, key=lambda x: (x[0], x[1]))
        last = 0
        for t, _, d in evs:
            tr += vlq(t - last) + d; last = t
        end = int(end_beat * PPQ)
        tr += vlq(max(0, end - last)) + bytes([0xFF, 0x2F, 0x00])
        with open(path, 'wb') as f:
            f.write(b'MThd' + struct.pack('>IHHH', 6, 0, 1, PPQ))
            f.write(b'MTrk' + struct.pack('>I', len(tr)) + tr)

NOTE = {'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
def n(name):
    p = NOTE[name[0]]; i = 1
    while name[i] in '#b':
        p += 1 if name[i] == '#' else -1; i += 1
    return 12 * (int(name[i:]) + 1) + p

# 和弦：根音(貝斯用)、吉他/鋼琴按的音
CH = {
 'Fmaj7':  ('F2', ['A3','C4','E4','G4']),
 'G7':     ('G2', ['F3','A3','B3','E4']),
 'Gm7':    ('G2', ['F3','A#3','D4']),
 'C7':     ('C2', ['A#3','E4','G4']),
 'Am7':    ('A2', ['G3','C4','E4']),
 'Dm7':    ('D2', ['F3','A3','C4','E4']),
 'Db7':    ('C#2',['F3','A3','B3','E4']),
 'Cm7':    ('C2', ['D#3','G3','A#3']),
 'D7':     ('D2', ['C4','D4','F#4','A4']),
 'G13':    ('G2', ['F3','B3','E4']),
 'Cmaj7':  ('C2', ['E3','G3','B3']),
 'A7':     ('A2', ['G3','C#4','E4']),
 'Bbmaj7': ('A#2',['D3','F3','A3']),
 'Bdim7':  ('B2', ['D3','F3','G#3']),
 'G7b9':   ('G2', ['F3','G#3','B3']),
 'E7':     ('E2', ['D3','G#3','B3']),
}

def setup(m, ch, prog, vol, pan, rev=40, chorus=10):
    m.program(ch, prog); m.cc(ch, 7, vol); m.cc(ch, 10, pan); m.cc(ch, 91, rev); m.cc(ch, 93, chorus)

def render(mid, wav, tail=3.0):
    subprocess.run(['fluidsynth', '-ni', '-g', '0.7', '-r', '44100', '-o', 'synth.reverb.level=0.7', '-F', wav, SF2, mid], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def loopify(wav, out, loop_sec, lufs=-17.0, xf=1.5):
    # 取 [0, loop+xf]：尾巴 xf 秒（含殘響）疊回開頭，確保無縫循環
    fc = (f"[0:a]atrim=0:{loop_sec},asetpts=PTS-STARTPTS[a];"
          f"[0:a]atrim={loop_sec}:{loop_sec+xf},asetpts=PTS-STARTPTS[b];"
          f"[a][b]acrossfade=d={xf}:c1=tri:c2=tri[m];"
          f"[m]loudnorm=I={lufs}:TP=-2:LRA=11[o]")
    # acrossfade 會把輸出縮短 xf，改用明確疊加：
    fc = (f"[0:a]atrim=0:{loop_sec},asetpts=PTS-STARTPTS,afade=t=in:st=0:d={xf}:curve=tri[a];"
          f"[0:a]atrim={loop_sec}:{loop_sec+xf},asetpts=PTS-STARTPTS,afade=t=out:st=0:d={xf}:curve=tri,apad=whole_dur={loop_sec}[b];"
          f"[a][b]amix=inputs=2:normalize=0,atrim=0:{loop_sec}[m];"
          f"[m]loudnorm=I={lufs}:TP=-2:LRA=11,aresample=44100[o]")
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',wav,'-filter_complex',fc,'-map','[o]','-ac','2','-c:a','libvorbis','-q:a','5',out], check=True)

def jingle(wav, out, lufs=-15.0):
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',wav,'-af',f'loudnorm=I={lufs}:TP=-1.5:LRA=11,areverse,silenceremove=start_periods=1:start_threshold=-60dB,areverse,apad=pad_dur=0.3,aresample=44100','-ac','2','-c:a','libvorbis','-q:a','5',out], check=True)

rng = random.Random(7)
def hv(v, amt=6):
    return v + rng.randint(-amt, amt)

# ---------------------------------------------------------------- 波薩諾瓦（主選單／教學）
def bossa():
    bpm = 112; m = Midi(bpm)
    setup(m, 0, 24, 100, 44, 50, 8)    # 尼龍吉他
    setup(m, 1, 4, 78, 84, 45, 20)     # 電鋼琴
    setup(m, 2, 33, 92, 64, 20, 0)     # 指彈貝斯
    setup(m, 9, 40, 70, 64, 30, 0)     # 刷子鼓組
    prog = ['Fmaj7','Fmaj7','G7','G7','Gm7','C7','Am7','Dm7','Gm7','C7','Fmaj7','Db7','Gm7','C7','Fmaj7','C7',
            'Fmaj7','Fmaj7','G7','G7','Gm7','C7','Am7','Dm7','Db7','C7','Fmaj7','Dm7','Gm7','C7','Fmaj7','Fmaj7']
    # 旋律（每小節：[(拍位, 音, 長度)]），前 16 小節主題，後 16 小節變奏
    mel = {
      0:[(0,'A4',1.5),(1.5,'C5',0.5),(2,'E5',1.5),(3.5,'D5',0.5)],
      1:[(0,'C5',2.5)],
      2:[(0,'B4',1.5),(1.5,'D5',0.5),(2,'F5',1.5),(3.5,'E5',0.5)],
      3:[(0,'D5',2.5)],
      4:[(0,'D5',1),(1,'F5',1),(2,'A#4',1.5),(3.5,'D5',0.5)],
      5:[(0,'E5',1.5),(1.5,'C5',0.5),(2,'G4',1.5)],
      6:[(0,'A4',1),(1,'C5',1),(2,'E5',1.5)],
      7:[(0,'D5',2),(2,'C5',1),(3,'A4',1)],
      8:[(0,'A#4',1.5),(1.5,'D5',0.5),(2,'G5',1.5)],
      9:[(0,'E5',2),(2,'D5',1),(3,'C5',1)],
      10:[(0,'A4',3)],
      11:[(0,'A4',1),(1,'B4',1),(2,'E5',1.5)],
      12:[(0,'D5',1.5),(1.5,'F5',0.5),(2,'D5',1)],
      13:[(0,'C5',1),(1,'B4',1),(2,'G4',1.5)],
      14:[(0,'A4',3.5)],
    }
    mel2 = dict(mel)
    mel2.update({
      16:[(0,'C5',1),(1,'A4',0.5),(1.5,'C5',0.5),(2,'F5',1.5),(3.5,'E5',0.5)],
      18:[(0,'D5',1),(1,'B4',0.5),(1.5,'D5',0.5),(2,'G5',1.5),(3.5,'F5',0.5)],
      24:[(0,'E5',1),(1,'F5',1),(2,'A5',1.5)],
      25:[(0,'G5',2),(2,'E5',1),(3,'C5',1)],
      26:[(0,'A4',1.5),(1.5,'C5',0.5),(2,'D5',1),(3,'C5',1)],
      30:[(0,'A4',3.5)],
    })
    bars = len(prog)
    for b in range(bars):
        t = b * 4
        root, tones = CH[prog[b]]
        r0 = n(root); fifth = r0 + 7
        # 貝斯：bossa 根音－五音
        m.note(2, r0, t, 1.4, hv(84, 4)); m.note(2, fifth, t + 2, 1.4, hv(76, 4))
        m.note(2, r0, t + 3.5, 0.45, hv(60, 4))
        # 吉他：撥根音 + 切分和弦
        for beat, dur in [(0, 1.0), (1.5, 1.0), (2.5, 0.5), (3.5, 0.5)] if b % 2 == 0 else [(0.5, 1.0), (1.5, 0.5), (2, 1.0), (3.5, 0.5)]:
            for k, tn in enumerate(tones):
                m.note(0, n(tn), t + beat + k * 0.015, dur, hv(62 if beat else 70, 5))
        # 電鋼琴：第 2、4 拍輕柔補和弦
        if b % 2 == 1:
            for tn in tones:
                m.note(1, n(tn) + 12 if n(tn) < 60 else n(tn), t + 1.5, 1.2, hv(48, 4))
        # 刷鼓：沙鈴八分音符 + 小鼓刷輕點 2、4 拍 + 腳踏鈸
        for e in range(8):
            m.note(9, 82, t + e * 0.5, 0.25, hv(44 if e % 2 == 0 else 34, 4))
        m.note(9, 38, t + 1, 0.25, hv(48, 4)); m.note(9, 38, t + 3, 0.25, hv(50, 4))
        m.note(9, 36, t, 0.25, hv(56, 4)); m.note(9, 36, t + 2.5, 0.25, hv(46, 4))
        mm = mel2 if b >= 16 else mel
        for beat, tn, dur in mm.get(b, []):
            m.note(1, n(tn), t + beat, dur * 0.95, hv(72, 5))
    beats = bars * 4
    mid = f'{TMP}/bossa.mid'; m.write(mid, beats + 8)
    render(mid, f'{TMP}/bossa.wav')
    loopify(f'{TMP}/bossa.wav', f'{OUT}/bgm_bistro_chill.ogg', beats * 60 / bpm, -17)
    return beats * 60 / bpm

# ---------------------------------------------------------------- 輕快烹飪爵士（實戰）
def upbeat():
    bpm = 138; m = Midi(bpm); md = Midi(bpm)
    setup(m, 0, 21, 86, 40, 40, 6)     # 手風琴
    setup(m, 1, 0, 92, 80, 40, 8)      # 鋼琴
    setup(m, 2, 32, 96, 64, 15, 0)     # 貝斯
    setup(m, 9, 0, 78, 64, 25, 0)
    prog = ['Cmaj7','A7','Dm7','G7','Cmaj7','A7','Dm7','G7',
            'Dm7','G7','Cmaj7','A7','Dm7','G7','Cmaj7','G7',
            'Fmaj7','Fmaj7','Em7' if False else 'Cmaj7','A7','Dm7','G7','Em7' if False else 'Cmaj7','A7',
            'Dm7','G7','E7','Am7','D7','G7','Cmaj7','G7']
    prog[18] = 'Cmaj7'; prog[22] = 'Cmaj7'
    mel = {
      0:[(0,'G4',0.5),(0.5,'E5',0.5),(1,'D5',0.5),(1.5,'C5',1),(2.5,'E5',0.5),(3,'G5',1)],
      1:[(0,'E5',0.5),(0.5,'C#5',0.5),(1,'A4',1),(2.5,'C#5',0.5),(3,'E5',1)],
      2:[(0,'D5',0.5),(0.5,'F5',0.5),(1,'A5',0.5),(1.5,'G5',0.5),(2,'F5',0.5),(2.5,'E5',0.5),(3,'D5',1)],
      3:[(0,'B4',0.5),(0.5,'D5',0.5),(1,'F5',1),(2,'D5',0.5),(2.5,'B4',0.5),(3,'G4',1)],
      4:[(0,'G4',0.5),(0.5,'E5',0.5),(1,'D5',0.5),(1.5,'C5',1),(2.5,'E5',0.5),(3,'G5',1)],
      5:[(0,'A5',0.5),(0.5,'G5',0.5),(1,'E5',1),(2.5,'C#5',0.5),(3,'E5',1)],
      6:[(0,'F5',0.5),(0.5,'E5',0.5),(1,'D5',0.5),(1.5,'C5',0.5),(2,'D5',1),(3,'F5',0.5),(3.5,'A5',0.5)],
      7:[(0,'G5',1.5),(1.5,'F5',0.5),(2,'D5',0.5),(2.5,'B4',0.5),(3,'G4',1)],
      8:[(0,'A4',0.5),(0.5,'D5',0.5),(1,'F5',0.5),(1.5,'A5',1),(2.5,'G5',0.5),(3,'F5',1)],
      9:[(0,'F5',0.5),(0.5,'D5',0.5),(1,'B4',1),(2.5,'D5',0.5),(3,'F5',1)],
      10:[(0,'E5',0.5),(0.5,'G5',0.5),(1,'E5',0.5),(1.5,'C5',1),(2.5,'D5',0.5),(3,'E5',1)],
      11:[(0,'C#5',1),(1,'E5',0.5),(1.5,'G5',0.5),(2,'E5',1.5)],
      12:[(0,'D5',0.5),(0.5,'E5',0.5),(1,'F5',1),(2,'A5',0.5),(2.5,'G5',0.5),(3,'F5',1)],
      13:[(0,'D5',0.5),(0.5,'B4',0.5),(1,'G4',1),(2,'B4',0.5),(2.5,'D5',0.5),(3,'F5',1)],
      14:[(0,'E5',2),(2,'C5',0.5),(2.5,'D5',0.5),(3,'E5',1)],
      15:[(0,'D5',0.5),(0.5,'B4',0.5),(1,'G4',2)],
    }
    melb = {}
    for k, v in mel.items():
        melb[k + 16] = [(bt, tn[:-1] + str(int(tn[-1])), du) for bt, tn, du in v]
    melb[24] = [(0,'C5',0.5),(0.5,'A4',0.5),(1,'F4',1),(2,'A4',0.5),(2.5,'C5',0.5),(3,'F5',1)]
    melb[26] = [(0,'G4',1),(1,'C5',0.5),(1.5,'E5',0.5),(2,'G5',1.5)]
    melb[28] = [(0,'F5',0.5),(0.5,'D5',0.5),(1,'A4',1),(2,'D5',1),(3,'F5',1)]
    melb[30] = [(0,'E5',1),(1,'G5',0.5),(1.5,'E5',0.5),(2,'C5',2)]
    bars = len(prog)
    for b in range(bars):
        t = b * 4
        root, tones = CH[prog[b]]
        r0 = n(root)
        # walking bass
        walk = [r0, r0 + 4 if prog[b][1] not in ['m'] or prog[b].startswith(('D7','G7','C7','A7','E7')) else r0 + 3, r0 + 7, r0 + 9]
        for i, p in enumerate(walk):
            m.note(2, p, t + i, 0.9, hv(88 if i == 0 else 78, 4))
        # 鋼琴 Charleston 伴奏
        for beat, dur in [(0.5, 0.5), (1.5, 1.0), (3.0, 0.5)]:
            for tn in tones:
                m.note(1, n(tn), t + beat, dur, hv(58, 5))
        # 鼓：swing ride、腳踏鈸 2/4、大鼓輕
        for beat in range(4):
            m.note(9, 51, t + beat, 0.3, hv(62, 5))
            if beat in (1, 3):
                m.note(9, 51, t + beat + 0.66, 0.2, hv(44, 5))
        m.note(9, 44, t + 1, 0.2, hv(60, 4)); m.note(9, 44, t + 3, 0.2, hv(60, 4))
        m.note(9, 36, t, 0.2, hv(50, 4))
        if b % 8 == 7:
            m.note(9, 38, t + 3.66, 0.2, 50)
        # 手風琴旋律
        src = melb if b >= 16 else mel
        for beat, tn, dur in src.get(b, []):
            m.note(0, n(tn), t + beat, dur * 0.9, hv(80, 5))
    # ---- 危險張力層：同一速度、同一小節數，低音弦樂顫音 + 半音下行 + 定音鼓脈衝
    setup(md, 0, 44, 100, 64, 60, 0)   # Tremolo Strings
    setup(md, 1, 48, 80, 50, 60, 0)
    setup(md, 2, 47, 90, 78, 40, 0)    # 定音鼓
    setup(md, 3, 11, 70, 64, 50, 0)    # 顫音琴點綴
    for b in range(bars):
        t = b * 4
        root, _ = CH[prog[b]]
        r0 = n(root) - 12
        md.note(0, r0, t, 3.9, 70); md.note(0, r0 + 7, t, 3.9, 55)
        # 半音動機：下行小二度，製造不安
        for k, p in enumerate([r0 + 24 + 1, r0 + 24, r0 + 24 + 1, r0 + 24]):
            md.note(1, p, t + k, 0.8, 52)
        for k in range(8):
            md.note(2, 45, t + k * 0.5, 0.3, 60 if k % 2 == 0 else 44)
        if b % 4 == 3:
            md.note(3, r0 + 36, t + 3, 0.5, 50)
    beats = bars * 4
    mid = f'{TMP}/upbeat.mid'; m.write(mid, beats + 8); render(mid, f'{TMP}/upbeat.wav')
    loopify(f'{TMP}/upbeat.wav', f'{OUT}/bgm_cooking_upbeat.ogg', beats * 60 / bpm, -17)
    midd = f'{TMP}/danger.mid'; md.write(midd, beats + 8); render(midd, f'{TMP}/danger.wav')
    loopify(f'{TMP}/danger.wav', f'{OUT}/bgm_danger_layer.ogg', beats * 60 / bpm, -19)
    return beats * 60 / bpm

# ---------------------------------------------------------------- 結算短曲
def jingles():
    # 成功：明亮上行，鋼琴 + 銅管 + 鐘琴
    bpm = 132; m = Midi(bpm)
    setup(m, 0, 0, 100, 60, 40, 5)
    setup(m, 1, 61, 92, 70, 45, 0)    # 銅管
    setup(m, 2, 9, 80, 50, 60, 0)     # 鐘琴
    setup(m, 3, 33, 90, 64, 20, 0)
    setup(m, 9, 0, 80, 64, 30, 0)
    seq = [('Cmaj7', 0), ('Fmaj7', 2), ('G7', 4), ('Cmaj7', 6)]
    for ch, t in seq:
        root, tones = CH[ch]
        dur = 2 if t < 6 else 3.5
        for tn in tones:
            m.note(1, n(tn), t, dur * 0.9, 84)
            m.note(0, n(tn) - 12, t, dur * 0.9, 70)
        m.note(3, n(root), t, dur * 0.9, 90)
        m.note(9, 49 if t in (0, 6) else 42, t, 0.5, 80)
    run = ['C5','E5','G5','C6','E6','G6']
    for i, tn in enumerate(run):
        m.note(0, n(tn), i * 0.5, 0.45, 90)
        m.note(2, n(tn), i * 0.5, 0.45, 70)
    for tn in ['C6', 'E6', 'G6']:
        m.note(2, n(tn), 6, 3.2, 80)
        m.note(0, n(tn) - 12, 6, 3.2, 76)
    mid = f'{TMP}/win.mid'; m.write(mid, 10); render(mid, f'{TMP}/win.wav')
    jingle(f'{TMP}/win.wav', f'{OUT}/bgm_result_success.ogg')
    # 失敗：滑稽下行「哇哇哇～」— 弱音小號 + 低音管
    bpm = 100; f = Midi(bpm)
    setup(f, 0, 59, 100, 60, 40, 0)   # muted trumpet
    setup(f, 1, 70, 92, 70, 35, 0)    # bassoon
    setup(f, 2, 32, 80, 64, 15, 0)
    setup(f, 9, 0, 70, 64, 30, 0)
    wah = [(0, 'G4', 0.9), (1, 'F#4', 0.9), (2, 'F4', 0.9), (3, 'E4', 1.8)]
    for t, tn, d in wah:
        f.note(0, n(tn), t, d, 92)
        f.note(1, n(tn) - 24, t, d, 84)
    # 最後一個音往下滑的感覺：再補一個更低的長音
    f.note(0, n('D#4'), 4.8, 0.4, 70); f.note(0, n('D4'), 5.2, 1.6, 80)
    f.note(1, n('D3'), 4.8, 2.0, 80)
    for t, tn in [(0, 'C3'), (1, 'B2'), (2, 'A#2'), (3, 'A2'), (5.2, 'G2')]:
        f.note(2, n(tn), t, 0.9, 80)
    f.note(9, 55, 3, 0.3, 60)  # splash cymbal 小點綴
    mid = f'{TMP}/fail.mid'; f.write(mid, 8); render(mid, f'{TMP}/fail.wav')
    jingle(f'{TMP}/fail.wav', f'{OUT}/bgm_result_fail.ogg')

if __name__ == '__main__':
    print('bossa loop', bossa())
    print('upbeat loop', upbeat())
    jingles()
    for fn in sorted(os.listdir(OUT)):
        if fn.startswith('bgm_'):
            p = os.path.join(OUT, fn)
            d = subprocess.run(['ffprobe','-v','error','-show_entries','format=duration','-of','csv=p=0',p], capture_output=True, text=True).stdout.strip()
            print(fn, os.path.getsize(p), d)
