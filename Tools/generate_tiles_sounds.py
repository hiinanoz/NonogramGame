#!/usr/bin/env python3
"""Kedi Taşları modunun ses efektleri (numpy gerekir).

Kullanım:  python3 Tools/generate_tiles_sounds.py
Çıktılar Catgrid/Resources/Sounds/tiles_*.wav. Yardımcı sentez fonksiyonları generate_audio.py'den.

- tiles_tap.wav:     seramik taşın tepsiye konuşu: kısa, parlak "tık"
- tiles_match.wav:   üç kedi eşleşince yükselen üç notalı çan
- tiles_shuffle.wav: taşlar karışırken hızlı tıkırtı dizisi
"""
import numpy as np

from generate_audio import at, mix, noise, tone, write_wav


def tap():
    click = 0.7 * tone(1650, 0.06, harmonics=(1, 0.35, 0.12), decay=0.012)
    body = 0.45 * tone(520, 0.08, harmonics=(1, 0.3), decay=0.02)
    tick = 0.3 * noise(0.012, 0.004, 0.2)
    return mix((0, click), (0, body), (0, tick))


def match():
    notes = [(0.0, 1046.5), (0.07, 1318.5), (0.14, 1568.0)]
    parts = [(at(start), 0.5 * tone(freq, 0.45, harmonics=(1, 0.45, 0.18), decay=0.16)) for start, freq in notes]
    sparkle = 0.2 * tone(2637, 0.3, harmonics=(1, 0.2), decay=0.08)
    return mix(*parts, (at(0.2), sparkle))


def shuffle():
    parts = []
    rng = np.random.default_rng(7)
    for i in range(9):
        freq = 900 + rng.uniform(-250, 450)
        parts.append((at(i * 0.035 + rng.uniform(0, 0.01)), 0.35 * tone(freq, 0.05, harmonics=(1, 0.3), decay=0.01)))
    parts.append((0, 0.15 * noise(0.33, 0.05, 0.25)))
    return mix(*parts)


if __name__ == "__main__":
    from generate_audio import OUT
    write_wav("tiles_tap.wav", tap(), 0.4)
    write_wav("tiles_match.wav", match(), 0.5)
    write_wav("tiles_shuffle.wav", shuffle(), 0.4)
    for f in sorted(OUT.glob("tiles_*.wav")):
        print(f"{f.name:18s} {f.stat().st_size // 1024} KB")
