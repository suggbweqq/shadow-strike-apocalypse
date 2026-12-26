#!/usr/bin/env python3
"""Generates original synthesized 16-bit PCM WAV music loops & crisp arcade SFX."""
import os, math, wave, struct, random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
SR = 22050

def clamp(x): return max(-1.0, min(1.0, x))

def save_wav(name, samples):
    path = os.path.join(OUT, name)
    data = bytearray()
    for s in samples:
        data += struct.pack("<h", int(clamp(s) * 30000))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(data)

def osc_saw(p): return 2.0 * (p - math.floor(p + 0.5))
def osc_sq(p, pw=0.5): return 1.0 if (p - math.floor(p)) < pw else -1.0
def osc_tri(p): return 2.0 * abs(2.0 * (p - math.floor(p + 0.5))) - 1.0
def note_freq(midi): return 440.0 * (2.0 ** ((midi - 69) / 12.0))

def make_sfx():
    rnd = random.Random(42)
    # 1. Assault rifle
    n = int(SR * 0.11)
    save_wav("sfx_ar.wav", [((rnd.uniform(-1,1)*0.75 + math.sin(2*math.pi*220*i/SR)*0.5) * math.exp(-i/(SR*0.025))) for i in range(n)])
    # 2. Spread gun
    n = int(SR * 0.18)
    save_wav("sfx_spread.wav", [((rnd.uniform(-1,1)*0.85 + math.sin(2*math.pi*(160-i/n*90)*i/SR)*0.7) * math.exp(-i/(SR*0.05))) for i in range(n)])
    # 3. Laser
    n = int(SR * 0.22)
    save_wav("sfx_laser.wav", [(osc_saw((1400 - 1100*i/n)*i/SR)*0.45 + math.sin(2*math.pi*(2000-1400*i/n)*i/SR)*0.35) * math.exp(-i/(SR*0.08)) for i in range(n)])
    # 4. Flame
    n = int(SR * 0.16)
    save_wav("sfx_flame.wav", [rnd.uniform(-1,1) * 0.55 * math.sin(math.pi * i / n) for i in range(n)])
    # 5. Rocket
    n = int(SR * 0.32)
    save_wav("sfx_rocket.wav", [(rnd.uniform(-1,1)*0.55 + math.sin(2*math.pi*(110+220*i/n)*i/SR)*0.5) * math.exp(-i/(SR*0.14)) for i in range(n)])
    # 6. HMG
    n = int(SR * 0.09)
    save_wav("sfx_hmg.wav", [((rnd.uniform(-1,1)*0.8 + osc_sq(180*i/SR)*0.5) * math.exp(-i/(SR*0.022))) for i in range(n)])
    # 7. Plasma
    n = int(SR * 0.22)
    save_wav("sfx_plasma.wav", [(math.sin(2*math.pi*(620-320*i/n)*i/SR)*0.6 + osc_tri((310-160*i/n)*i/SR)*0.4) * math.exp(-i/(SR*0.075)) for i in range(n)])
    # 8. Explosive launcher
    n = int(SR * 0.24)
    save_wav("sfx_explosive.wav", [(math.sin(2*math.pi*(180-110*i/n)*i/SR)*0.85 + rnd.uniform(-1,1)*0.45) * math.exp(-i/(SR*0.07)) for i in range(n)])
    # Explosions
    n = int(SR * 0.45)
    lp = 0.0
    ex = []
    for i in range(n):
        t = i / SR
        lp = lp * 0.86 + rnd.uniform(-1,1) * 0.14
        sub = math.sin(2*math.pi*(95 * math.exp(-t*4.5))*t) * 0.8
        ex.append((lp * 1.9 + sub) * math.exp(-t * 5.2))
    save_wav("sfx_explosion.wav", ex)
    n = int(SR * 0.85)
    lp = 0.0
    exb = []
    for i in range(n):
        t = i / SR
        lp = lp * 0.90 + rnd.uniform(-1,1) * 0.10
        sub = math.sin(2*math.pi*(75 * math.exp(-t*2.8))*t) * 0.95
        exb.append((lp * 2.2 + sub) * math.exp(-t * 2.8))
    save_wav("sfx_explosion_big.wav", exb)
    # Jump / Double Jump / Land / Dash
    n = int(SR * 0.16)
    save_wav("sfx_jump.wav", [osc_sq((220 + 380*i/n)*i/SR)*0.32 * math.exp(-i/(SR*0.07)) for i in range(n)])
    save_wav("sfx_double_jump.wav", [osc_tri((360 + 520*i/n)*i/SR)*0.45 * math.exp(-i/(SR*0.08)) for i in range(n)])
    n = int(SR * 0.08)
    save_wav("sfx_land.wav", [math.sin(2*math.pi*(120-70*i/n)*i/SR)*0.5 * math.exp(-i/(SR*0.025)) for i in range(n)])
    n = int(SR * 0.22)
    save_wav("sfx_dash.wav", [(rnd.uniform(-1,1)*0.45 + osc_saw((500-350*i/n)*i/SR)*0.25) * math.exp(-i/(SR*0.09)) for i in range(n)])
    # Hits & Deaths
    n = int(SR * 0.08)
    save_wav("sfx_hit_enemy.wav", [osc_sq((340-180*i/n)*i/SR)*0.35 * math.exp(-i/(SR*0.025)) for i in range(n)])
    n = int(SR * 0.24)
    save_wav("sfx_hit_player.wav", [(osc_saw((180-110*i/n)*i/SR)*0.55 + rnd.uniform(-1,1)*0.45) * math.exp(-i/(SR*0.08)) for i in range(n)])
    n = int(SR * 0.55)
    save_wav("sfx_death_player.wav", [(osc_saw((260-210*i/n)*i/SR)*0.5 + rnd.uniform(-1,1)*0.35) * math.exp(-i/(SR*0.24)) for i in range(n)])
    n = int(SR * 0.20)
    save_wav("sfx_death_enemy.wav", [(rnd.uniform(-1,1)*0.5 + math.sin(2*math.pi*(150-100*i/n)*i/SR)*0.6) * math.exp(-i/(SR*0.06)) for i in range(n)])
    # Pickups / Upgrades / Secret / Checkpoint
    def arpeg(freqs, dur):
        out = []
        seg = int(SR * dur)
        for f in freqs:
            for i in range(seg):
                t = i / SR
                out.append(math.sin(2*math.pi*f*t) * 0.55 * math.exp(-t / (dur * 0.7)))
        return out
    save_wav("sfx_pickup.wav", arpeg([523, 659, 784], 0.07))
    save_wav("sfx_upgrade.wav", arpeg([440, 554, 659, 880], 0.08))
    save_wav("sfx_secret.wav", arpeg([523, 659, 784, 1046, 1318], 0.09))
    save_wav("sfx_checkpoint.wav", arpeg([392, 523, 659, 784], 0.10))
    # Grenade, Switch, Enemy Shoot, UI, Boss Warn, Game Over
    n = int(SR * 0.16)
    save_wav("sfx_grenade.wav", [osc_tri((280-140*i/n)*i/SR)*0.5 * math.exp(-i/(SR*0.06)) for i in range(n)])
    n = int(SR * 0.07)
    save_wav("sfx_switch_weapon.wav", [osc_sq(680*i/SR)*0.25 * math.exp(-i/(SR*0.025)) for i in range(n)])
    n = int(SR * 0.11)
    save_wav("sfx_enemy_shoot.wav", [osc_saw((420-260*i/n)*i/SR)*0.32 * math.exp(-i/(SR*0.04)) for i in range(n)])
    n = int(SR * 0.05)
    save_wav("sfx_ui_click.wav", [math.sin(2*math.pi*920*i/SR)*0.35 * math.exp(-i/(SR*0.015)) for i in range(n)])
    save_wav("sfx_ui_back.wav", [math.sin(2*math.pi*420*i/SR)*0.35 * math.exp(-i/(SR*0.02)) for i in range(n)])
    n = int(SR * 0.75)
    save_wav("sfx_boss_warn.wav", [osc_saw((240 + 90*math.sin(2*math.pi*4.5*i/SR))*i/SR)*0.38 * math.sin(math.pi*i/n) for i in range(n)])
    save_wav("sfx_gameover.wav", arpeg([330, 294, 247, 196], 0.22))

def synth_loop(name, bpm, bass_seq, lead_seq, kick_pat, snare_pat, bass_wave="saw", lead_wave="sq", bars=4, vol=0.45):
    rnd = random.Random(hash(name) & 0xFFFF)
    step_dur = 60.0 / bpm / 2.0 # eighth notes
    steps = len(bass_seq)
    total = int(SR * step_dur * steps * bars)
    out = [0.0] * total
    for b in range(bars):
        for s in range(steps):
            t0 = int((b * steps + s) * step_dur * SR)
            slen = int(step_dur * SR)
            bm = bass_seq[s]
            lm = lead_seq[s] if s < len(lead_seq) else 0
            k = kick_pat[s % len(kick_pat)]
            sn = snare_pat[s % len(snare_pat)]
            bf = note_freq(bm) if bm > 0 else 0
            lf = note_freq(lm) if lm > 0 else 0
            for i in range(slen):
                idx = t0 + i
                if idx >= total: break
                t = i / SR
                v = 0.0
                if bf > 0:
                    bv = osc_saw(bf * t) if bass_wave == "saw" else osc_sq(bf * t, 0.35)
                    v += bv * 0.28 * math.exp(-t / (step_dur * 0.9))
                if lf > 0:
                    lv = osc_sq(lf * t, 0.5) if lead_wave == "sq" else osc_tri(lf * t)
                    v += lv * 0.22 * math.exp(-t / (step_dur * 1.1))
                if k:
                    v += math.sin(2*math.pi*(120*math.exp(-t*22))*t) * 0.55 * math.exp(-t * 16)
                if sn:
                    v += rnd.uniform(-1,1) * 0.32 * math.exp(-t * 20)
                # hi-hat on every step
                v += rnd.uniform(-1,1) * 0.05 * math.exp(-t * 55)
                out[idx] += v * vol
    save_wav(name, out)

def make_music():
    synth_loop(
        "music_menu.wav", 108,
        [33,0,33,0, 36,0,33,0, 31,0,31,0, 29,0,31,0],
        [57,0,60,64, 0,60,57,0, 55,0,59,62, 0,57,55,0],
        [1,0,0,0, 1,0,0,0, 1,0,0,0, 1,0,1,0],
        [0,0,0,0, 1,0,0,0, 0,0,0,0, 1,0,0,0],
        bass_wave="saw", lead_wave="tri", bars=2, vol=0.52
    )
    synth_loop(
        "music_combat_1.wav", 142,
        [40,40,40,43, 40,40,47,45, 36,36,36,40, 38,38,43,41],
        [64,0,67,69, 71,0,69,67, 64,0,60,64, 67,0,65,62],
        [1,0,1,0, 1,0,0,1, 1,0,1,0, 1,0,1,0],
        [0,0,1,0, 0,0,1,0, 0,0,1,0, 0,0,1,1],
        bass_wave="saw", lead_wave="sq", bars=2, vol=0.52
    )
    synth_loop(
        "music_combat_2.wav", 148,
        [38,38,41,38, 38,45,43,41, 35,35,38,35, 33,33,36,40],
        [62,65,0,69, 67,0,65,62, 59,62,0,67, 64,0,62,60],
        [1,0,1,0, 1,0,1,0, 1,0,0,1, 1,0,1,0],
        [0,0,1,0, 0,0,1,0, 0,0,1,0, 0,1,1,0],
        bass_wave="sq", lead_wave="sq", bars=2, vol=0.52
    )
    synth_loop(
        "music_combat_3.wav", 156,
        [36,36,43,36, 39,39,46,39, 34,34,41,34, 33,36,39,43],
        [72,0,70,67, 63,0,67,70, 69,0,67,65, 63,65,67,72],
        [1,1,0,1, 1,0,1,0, 1,1,0,1, 1,0,1,1],
        [0,0,1,0, 0,0,1,0, 0,0,1,0, 0,0,1,1],
        bass_wave="saw", lead_wave="sq", bars=2, vol=0.52
    )
    synth_loop(
        "music_boss.wav", 162,
        [33,33,34,33, 33,33,36,34, 31,31,32,31, 29,31,33,36],
        [69,0,70,69, 72,0,70,69, 67,0,69,67, 64,67,69,72],
        [1,0,1,1, 1,0,1,0, 1,0,1,1, 1,1,1,1],
        [0,0,1,0, 0,1,1,0, 0,0,1,0, 0,1,1,1],
        bass_wave="saw", lead_wave="sq", bars=2, vol=0.56
    )
    # Victory fanfare (non-looping)
    notes = [(523, 0.14), (659, 0.14), (784, 0.14), (1046, 0.36), (784, 0.14), (1046, 0.65)]
    out = []
    for f, d in notes:
        n = int(SR * d)
        for i in range(n):
            t = i / SR
            v = (osc_sq(f * t, 0.45)*0.32 + math.sin(2*math.pi*f*0.5*t)*0.35) * math.exp(-t / (d * 1.15))
            out.append(v)
    save_wav("music_victory.wav", out)

def main():
    os.makedirs(OUT, exist_ok=True)
    make_sfx()
    make_music()
    files = sorted(f for f in os.listdir(OUT) if f.endswith(".wav"))
    total_kb = sum(os.path.getsize(os.path.join(OUT, f)) for f in files) // 1024
    print(f"Generated {len(files)} WAV audio files ({total_kb} KB) in {OUT}")

if __name__ == "__main__":
    main()
