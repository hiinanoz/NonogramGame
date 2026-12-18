#!/usr/bin/env python3
"""Yavru Birleştir modunun ses efektleri (numpy gerekir).

Kullanım:  python3 Tools/generate_merge_sounds.py
Çıktılar Catgrid/Resources/Sounds/merge_*.wav. Yardımcı sentez fonksiyonları generate_audio.py'den.

- merge_pop.wav:  iki taş birleşince tombul, baloncuklu "pop" ve minik çan. Oyun bunu basamak
                  yükseldikçe daha hızlı (tiz) çalar.
- merge_slide.wav: taşlar kayarken çok kısa, yumuşak bir "fşş" (kumaş üstünde kayma)
- merge_newcat.wav: ilk kez yeni kedi açılınca yükselen üç notalı çan ve kısa miyav
"""
import numpy as np

from generate_audio import RATE, at, envelope, meow, mix, noise, t, tone, write_wav


def pop():
    """Baloncuk: hızla yükselen kısa sinüs, altında yumuşak tok ses, üstünde küçük çan."""
    x = t(0.18)
    freq = 300 * (1 + 1.8 * (1 - np.exp(-x * 38)))
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    body = (np.sin(phase) + 0.25 * np.sin(2 * phase)) * envelope(len(x), 0.002, 0.045)
    thump = 0.5 * tone(140, 0.08, harmonics=(1, 0.2), decay=0.03)
    bell = 0.22 * tone(1568, 0.25, harmonics=(1, 0.4, 0.15), decay=0.08)
    return mix((0, body), (0, thump), (at(0.03), bell))


def slide():
    return 0.6 * noise(0.07, 0.03, 0.12)


def new_cat():
    notes = [784, 988, 1319]
    chime = mix(*[(at(i * 0.09), 0.5 * tone(f, 0.5, harmonics=(1, 0.35, 0.12), decay=0.22)) for i, f in enumerate(notes)])
    return mix((0, chime), (at(0.3), 0.55 * meow(0.38, 700)))


if __name__ == "__main__":
    from generate_audio import OUT
    write_wav("merge_pop.wav", pop(), 0.5)
    write_wav("merge_slide.wav", slide(), 0.25)
    write_wav("merge_newcat.wav", new_cat(), 0.55)
    for f in sorted(OUT.glob("merge_*.wav")):
        print(f"{f.name:18s} {f.stat().st_size // 1024} KB")
