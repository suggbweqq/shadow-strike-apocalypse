#!/usr/bin/env python3
"""Static validator for SHADOW STRIKE: APOCALYPSE Godot 4.3 project."""
import os, re, struct, wave, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
errors = []
warnings = []

def check_res_refs():
    pat = re.compile(r'res://([^"\'\n\)]+)')
    checked = 0
    for dp, _, files in os.walk(ROOT):
        for fn in files:
            if not fn.endswith((".gd", ".tscn", ".tres", ".godot", ".cfg")):
                continue
            path = os.path.join(dp, fn)
            txt = open(path, "r", encoding="utf-8", errors="replace").read()
            for m in pat.finditer(txt):
                rel = m.group(1).strip()
                if "%s" in rel or "%d" in rel:
                    continue
                target = os.path.join(ROOT, rel)
                checked += 1
                if not os.path.exists(target):
                    errors.append(f"Missing res:// ref in {os.path.relpath(path, ROOT)}: res://{rel}")
    return checked

def check_dynamic_theme_assets():
    themes = ["jungle","base","desert","snow","lab","factory","alien","city","station","apocalypse","ruins","fortress","canyon","harbor"]
    for th in themes:
        for layer in ["sky", "mid", "near"]:
            p = os.path.join(ROOT, f"assets/backgrounds/bg_{th}_{layer}.png")
            if not os.path.exists(p): errors.append(f"Missing background: {p}")
        for kind in ["ground", "crate"]:
            p = os.path.join(ROOT, f"assets/tiles/{kind}_{th}.png")
            if not os.path.exists(p): errors.append(f"Missing tile: {p}")

def check_pngs():
    count = 0
    for dp, _, files in os.walk(os.path.join(ROOT, "assets")):
        for fn in files:
            if not fn.endswith(".png"): continue
            p = os.path.join(dp, fn)
            with open(p, "rb") as f:
                hdr = f.read(24)
            if len(hdr) < 24 or hdr[:8] != b"\x89PNG\r\n\x1a\n":
                errors.append(f"Corrupt PNG: {p}")
            else:
                w, h = struct.unpack(">II", hdr[16:24])
                if w <= 0 or h <= 0: errors.append(f"Invalid PNG size {w}x{h}: {p}")
                count += 1
    return count

def check_wavs():
    count = 0
    for dp, _, files in os.walk(os.path.join(ROOT, "assets", "audio")):
        for fn in files:
            if not fn.endswith(".wav"): continue
            p = os.path.join(dp, fn)
            try:
                with wave.open(p, "rb") as wf:
                    if wf.getnframes() <= 0: errors.append(f"Empty WAV: {p}")
                count += 1
            except Exception as e:
                errors.append(f"Invalid WAV {p}: {e}")
    return count

def check_gdscripts():
    seen_classes = {}
    count = 0
    for dp, _, files in os.walk(os.path.join(ROOT, "scripts")):
        for fn in files:
            if not fn.endswith(".gd"): continue
            p = os.path.join(dp, fn)
            txt = open(p, "r", encoding="utf-8").read()
            count += 1
            # Check class_name collisions
            cm = re.search(r'^class_name\s+(\w+)', txt, re.M)
            if cm:
                cn = cm.group(1)
                if cn in seen_classes:
                    errors.append(f"Duplicate class_name {cn}: {p} and {seen_classes[cn]}")
                seen_classes[cn] = p
            # Balanced delimiters ignoring strings/comments
            stack = []
            pairs = {')': '(', ']': '[', '}': '{'}
            for ln_no, line in enumerate(txt.splitlines(), 1):
                in_str = None
                i = 0
                while i < len(line):
                    ch = line[i]
                    if in_str:
                        if ch == '\\': i += 2; continue
                        if ch == in_str: in_str = None
                    else:
                        if ch == '#': break
                        if ch in ('"', "'"): in_str = ch
                        elif ch in '([{': stack.append((ch, ln_no))
                        elif ch in ')]}':
                            if not stack or stack[-1][0] != pairs[ch]:
                                errors.append(f"Unmatched '{ch}' in {os.path.relpath(p, ROOT)}:{ln_no}")
                            else:
                                stack.pop()
                    i += 1
                if in_str:
                    errors.append(f"Unclosed string in {os.path.relpath(p, ROOT)}:{ln_no}")
            if stack:
                errors.append(f"Unclosed delimiter '{stack[-1][0]}' in {os.path.relpath(p, ROOT)}:{stack[-1][1]}")
            # Check Godot 4 export/func sanity
            if "onready var" in txt and "@onready" not in txt:
                warnings.append(f"Godot 3 'onready var' found in {p}")
    return count

def check_export_preset():
    p = os.path.join(ROOT, "export_presets.cfg")
    txt = open(p, "r", encoding="utf-8").read()
    required = [
        'architectures/arm64-v8a=true',
        'architectures/armeabi-v7a=false',
        'gradle_build/min_sdk="31"',
        'permissions/internet=false',
        'package/unique_name="com.shadowstrike.apocalypse"',
        'package/signed=true',
    ]
    for r in required:
        if r not in txt:
            errors.append(f"export_presets.cfg missing: {r}")

def main():
    refs = check_res_refs()
    check_dynamic_theme_assets()
    pngs = check_pngs()
    wavs = check_wavs()
    gds = check_gdscripts()
    check_export_preset()
    print(f"Checked: {gds} GDScripts, {refs} res:// refs, {pngs} PNGs, {wavs} WAVs")
    if warnings:
        print("WARNINGS:", *warnings, sep="\n  - ")
    if errors:
        print("ERRORS:", *errors, sep="\n  - ")
        sys.exit(1)
    print("VALIDATION PASSED: 0 errors!")

if __name__ == "__main__":
    main()
