#!/usr/bin/env python3
"""Yumak Taksi modunun ses efektleri (numpy gerekir).

Kullanım:  python3 Tools/generate_taxi_sounds.py
Çıktılar Catgrid/Resources/Sounds/taxi_*.wav. Yardımcı sentez fonksiyonları generate_audio.py'den.

- taxi_board.wav: yumak arabaya atlayınca yumuşak, yaylı bir "pop" (art arda çalınır, kısa ve hafif)
- taxi_horn.wav:  dolan araba yola çıkarken sevimli çift korna "bip-bip"
"""
import numpy as np

from generate_audio import OUT, RATE, at, envelope, mix, noise, t, write_wav


def board():
    """Yumak koltuğa oturur: aşağıdan yukarı kayan yumuşak bir 'pop' ve kısacık yaylı sekme."""
    x = t(0.16)
    freq = 380 * (1 + 1.4 * (1 - np.exp(-x * 45)))  # 380 Hz → ~900 Hz hızla yükselir
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    pop = (np.sin(phase) + 0.3 * np.sin(2 * phase)) * envelope(len(x), 0.003, 0.05)
    # Yumağın yumuşak teması: çok kısa, alçak geçirilmiş tıkırtı
    thud = 0.4 * noise(0.03, 0.008, 0.25)
    # Küçük yay sekmesi: ikinci, daha kısık ve tiz pop
    x2 = t(0.08)
    phase2 = 2 * np.pi * np.cumsum(1100 + 300 * x2 / 0.08) / RATE
    spring = 0.35 * np.sin(phase2) * envelope(len(x2), 0.002, 0.025)
    return mix((0, pop), (0, thud), (at(0.055), spring))


def horn_note(seconds, freqs=(587.33, 739.99)):
    """Oyuncak araba kornası: iki notalı akor, kare dalgaya yakın tını, hafif titreşim."""
    x = t(seconds)
    wobble = 1 + 0.012 * np.sin(2 * np.pi * 18 * x)
    out = np.zeros(len(x))
    for f in freqs:
        phase = 2 * np.pi * np.cumsum(f * wobble) / RATE
        # Tek harmonikler (1, 3, 5, 7) azalan şiddetle: yumuşatılmış kare dalga
        out += sum(np.sin(k * phase) / k ** 1.3 for k in (1, 3, 5, 7))
    # Düz gövde, yumuşak giriş ve kısa çıkış
    attack, release = int(0.008 * RATE), int(0.03 * RATE)
    env = np.ones(len(x))
    env[:attack] = np.linspace(0, 1, attack)
    env[-release:] = np.linspace(1, 0, release)
    return out * env


def horn():
    return mix((0, horn_note(0.11)), (at(0.16), horn_note(0.17)))


if __name__ == "__main__":
    write_wav("taxi_board.wav", board(), 0.45)
    write_wav("taxi_horn.wav", horn(), 0.5)
    for f in sorted(OUT.glob("taxi_*.wav")):
        print(f"{f.name:16s} {f.stat().st_size // 1024} KB")
