#!/usr/bin/env python3
"""Yumak Patlat modunun ses efektleri (numpy gerekir).

Kullanım:  python3 Tools/generate_popper_sounds.py
Çıktılar Catgrid/Resources/Sounds/popper_*.wav. Yardımcı sentez fonksiyonları generate_audio.py'den.

- popper_shoot.wav: yumak fırlarken kısa, yukarı kayan "fıııt" (yay sesi ve hava)
- popper_pop.wav:   yumaklar patlarken yumuşak "pof" ve lif hışırtısı (büyük atışta hızlı çalınır)
- popper_land.wav:  yumak eşleşmeden oturunca kısa, tok "tık"
"""
import numpy as np

from generate_audio import RATE, at, envelope, mix, noise, t, tone, write_wav


def shoot():
    x = t(0.16)
    freq = 260 * (1 + 2.2 * x / 0.16)
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    spring = 0.6 * np.sin(phase) * envelope(len(x), 0.004, 0.06)
    air = 0.5 * noise(0.14, 0.05, 0.35)
    return mix((0, spring), (0, air))


def pop():
    x = t(0.2)
    freq = 520 * np.exp(-x * 9) + 180
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    body = np.sin(phase) * envelope(len(x), 0.002, 0.05)
    fluff = 0.55 * noise(0.12, 0.04, 0.5)
    sparkle = 0.18 * tone(1760, 0.18, harmonics=(1, 0.3), decay=0.05)
    return mix((0, body), (at(0.005), fluff), (at(0.02), sparkle))


def land():
    return mix((0, 0.8 * tone(220, 0.09, harmonics=(1, 0.4, 0.1), decay=0.025)), (0, 0.4 * noise(0.03, 0.01, 0.2)))


if __name__ == "__main__":
    from generate_audio import OUT
    write_wav("popper_shoot.wav", shoot(), 0.4)
    write_wav("popper_pop.wav", pop(), 0.5)
    write_wav("popper_land.wav", land(), 0.4)
    for f in sorted(OUT.glob("popper_*.wav")):
        print(f"{f.name:18s} {f.stat().st_size // 1024} KB")
