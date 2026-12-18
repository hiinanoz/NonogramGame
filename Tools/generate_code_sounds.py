#!/usr/bin/env python3
"""Kedi Şifresi modunun ses efektleri (numpy gerekir).

Kullanım:  python3 Tools/generate_code_sounds.py
Çıktılar Catgrid/Resources/Sounds/code_*.wav. Yardımcı sentez fonksiyonları generate_audio.py'den.

- code_place.wav: kedi kutuya zıplarken yumuşak ahşap "tok" (yuva sırasına göre perdesi yükselir)
- code_paw.wav:   pati damgası "pıt" (altın patide biraz tiz çalınır)
- code_open.wav:  kutu kapağı açılırken kısa gıcırtı ve parlak "ding"
"""
import numpy as np

from generate_audio import RATE, at, envelope, mix, noise, t, tone, write_wav


def place():
    wood = 0.8 * tone(330, 0.11, harmonics=(1, 0.5, 0.25, 0.1), decay=0.03)
    knock = 0.35 * noise(0.025, 0.008, 0.25)
    return mix((0, wood), (0, knock))


def paw():
    x = t(0.09)
    freq = 900 * np.exp(-x * 30) + 420
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    body = np.sin(phase) * envelope(len(x), 0.002, 0.03)
    soft = 0.3 * noise(0.04, 0.01, 0.15)
    return mix((0, 0.8 * body), (0, soft))


def open_box():
    x = t(0.14)
    freq = 380 + 260 * x / 0.14 + 30 * np.sin(2 * np.pi * 38 * x)
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    creak = 0.35 * np.sin(phase) * envelope(len(x), 0.01, 0.06)
    ding = 0.55 * tone(1318, 0.35, harmonics=(1, 0.4, 0.15), decay=0.12)
    shimmer = 0.25 * tone(1976, 0.3, harmonics=(1, 0.2), decay=0.1)
    return mix((0, creak), (at(0.1), ding), (at(0.14), shimmer))


if __name__ == "__main__":
    from generate_audio import OUT
    write_wav("code_place.wav", place(), 0.4)
    write_wav("code_paw.wav", paw(), 0.45)
    write_wav("code_open.wav", open_box(), 0.5)
    for f in sorted(OUT.glob("code_*.wav")):
        print(f"{f.name:18s} {f.stat().st_size // 1024} KB")
