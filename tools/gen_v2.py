#!/usr/bin/env python3
"""Compiles & packs v2 HD art (4 new themes, 5 playable characters, 8 enemies, 12 bosses) + 8 new SFX."""
import os, struct, zlib, subprocess, math, wave, random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
AUDIO = os.path.join(ASSETS, "audio")
C_SRC = os.path.join(ROOT, "tools", "gen_art_v2.c")
BIN = os.path.join(os.environ.get("TMPDIR", "/data/user/0/ai.antigem/files/usr/tmp"), "gen_art_v2_bin")
SR = 22050

def write_png(path, w, h, rgba):
    def chunk(ct, d):
        c = ct + d
        return struct.pack(">I", len(d)) + c + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)
    stride = w * 4
    raw = b"".join(b"\x00" + rgba[y*stride:(y+1)*stride] for y in range(h))
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))

def save_wav(name, samples):
    data = bytearray()
    for s in samples:
        data += struct.pack("<h", int(max(-1.0, min(1.0, s)) * 30000))
    with wave.open(os.path.join(AUDIO, name), "wb") as wf:
        wf.setnchannels(1); wf.setsampwidth(2); wf.setframerate(SR); wf.writeframes(data)

def main():
    subprocess.check_call(["clang", "-O2", "-lm", C_SRC, "-o", BIN])
    subprocess.check_call([BIN, ASSETS])
    count = 0
    for dp, _, files in os.walk(ASSETS):
        for fn in files:
            if not fn.endswith(".raw"): continue
            rp = os.path.join(dp, fn)
            with open(rp, "rb") as f:
                w, h = struct.unpack("<II", f.read(8))
                rgba = f.read()
            write_png(rp[:-4] + ".png", w, h, rgba)
            os.remove(rp)
            count += 1

    rnd = random.Random(99)
    # EMP Blast
    n = int(SR * 0.55)
    save_wav("sfx_emp.wav", [(math.sin(2*math.pi*(1200*math.exp(-i/(SR*0.18)))*i/SR)*0.65 + math.sin(2*math.pi*90*i/SR)*0.45) * math.exp(-i/(SR*0.24)) for i in range(n)])
    # Energy Shield activate & break
    n = int(SR * 0.35)
    save_wav("sfx_shield.wav", [(math.sin(2*math.pi*(360 + 520*i/n)*i/SR)*0.55 + math.sin(2*math.pi*(720 + 640*i/n)*i/SR)*0.25) * math.sin(math.pi*i/n) for i in range(n)])
    n = int(SR * 0.30)
    save_wav("sfx_shield_break.wav", [(rnd.uniform(-1,1)*0.6 + math.sin(2*math.pi*(1800-1400*i/n)*i/SR)*0.45) * math.exp(-i/(SR*0.09)) for i in range(n)])
    # Airstrike jet whistle
    n = int(SR * 0.65)
    save_wav("sfx_airstrike.wav", [(rnd.uniform(-1,1)*0.45 + math.sin(2*math.pi*(900 - 650*i/n)*i/SR)*0.5) * math.sin(math.pi*i/n) for i in range(n)])
    # Overdrive surge
    n = int(SR * 0.40)
    save_wav("sfx_overdrive.wav", [(math.sin(2*math.pi*(220 + 660*i/n)*i/SR)*0.55 + (1 if ((440*i/SR)%1)<0.5 else -1)*0.25) * math.exp(-i/(SR*0.22)) for i in range(n)])
    # Drone deploy
    n = int(SR * 0.30)
    save_wav("sfx_drone.wav", [math.sin(2*math.pi*(520 if i<n*0.5 else 780)*i/SR)*0.5 * math.exp(-(i%(n*0.5))/(SR*0.08)) for i in range(n)])
    # Sniper telegraph beep
    n = int(SR * 0.14)
    save_wav("sfx_sniper_warn.wav", [math.sin(2*math.pi*1650*i/SR)*0.42 * math.exp(-i/(SR*0.06)) for i in range(n)])
    # Shield ricochet clang
    n = int(SR * 0.10)
    save_wav("sfx_ricochet.wav", [(math.sin(2*math.pi*(2200-1200*i/n)*i/SR)*0.5 + rnd.uniform(-1,1)*0.2) * math.exp(-i/(SR*0.03)) for i in range(n)])
    print(f"Packed {count} v2 PNGs and 8 new SFX WAVs!")

if __name__ == "__main__":
    main()
