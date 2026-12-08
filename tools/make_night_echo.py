"""Render the original Afterlight Night Echo score. Requires NumPy + FFmpeg."""
from __future__ import annotations

import argparse
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

FS = 44100
TAU = np.pi * 2
ROOT = Path(__file__).resolve().parents[1]
TRACKS = ROOT / "native" / "audio"


def time(length):
    return np.arange(round(length * FS), dtype=np.float64) / FS


def fade(t, onset, release):
    return np.sin(np.pi / 2 * np.clip(t / onset, 0, 1)) ** 2 * np.sin(
        np.pi / 2 * np.clip((t[-1] - t) / release, 0, 1)
    ) ** 2


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def knock(length, key, shape, seed):
    """Muted felt, maple and struck glass, all made from decaying modes."""
    params = (
        ((1, .67, 1.1), (2.004, .19, .36), (3.014, .093, .22), (4.033, .031, .16), (.501, .12, .42)),
        ((1, .63, .78), (2.010, .27, .34), (2.758, .108, .20), (4.079, .041, .12), (5.120, .019, .098)),
        ((1, .69, .74), (1.503, .11, .48), (2.011, .137, .42), (2.753, .064, .24), (4.077, .047, .17)),
    )[shape]
    t = time(length)
    signal = np.zeros_like(t)
    r = np.random.default_rng(seed)
    for j, (ratio, amplitude, decay) in enumerate(params):
        phase = r.uniform(0, TAU)
        f = hz(key) * ratio
        b = np.sin(TAU * f * t + phase)
        b += (.05 + .017 * j) * np.sin(TAU * f * (1 + .0028 * (j + 1)) * t + phase + .2)
        signal += amplitude * np.exp(-t / decay) * b
    noise = r.normal(0, .038, t.size)
    # A damped strike without a sample's click becoming louder than the note.
    noise = np.convolve(noise, [.15, .23, .24, .23, .15], mode="same")
    signal += noise * np.exp(-t / .024)
    signal *= fade(t, .014 if shape == 0 else .009, .27)
    return signal


def pan(sound, amount):
    a = (amount + 1) * np.pi / 4
    return np.column_stack((sound * np.cos(a), sound * np.sin(a)))


def add(target, cue, sec, gain=1):
    pos = round(sec * FS)
    length = min(len(cue), len(target) - pos)
    if length > 0:
        target[pos : pos + length] += cue[:length] * gain


def normalize(sound, peak_db):
    return sound * (10 ** (peak_db / 20) / max(1e-9, np.max(np.abs(sound))))


def clue(i):
    spec = [(50, 2.8, .0), (57, 2.35, .34), (63, 2.65, .0)]
    key, duration, second = spec[i]
    x = np.zeros(round(duration * FS))
    add(x, knock(duration, key, i, 180 + i), 0)
    if second:
        add(x, knock(duration - second, key, i, 132), second, .36)
    return normalize(x, (-11.5, -12.5, -14)[i])


def wash(length, key, padding, drift, seed):
    """Soft bowed modes, dark onset; different left/right bridge responses."""
    t = time(length)
    r = np.random.default_rng(seed)
    amp = fade(t, padding, padding * 1.23)
    tone = np.zeros_like(t)
    for i, gain in enumerate([1, .34, .128, .049, .024, .014], 1):
        phase = r.uniform(0, TAU)
        f = hz(key) * i
        y = TAU * (f * t + drift * .003 * np.sin(TAU * (.21 + .027 * i) * t))
        tone += gain * (np.sin(y + phase) + .27 * np.sin(y * 1.0024 - phase))
    rub = .77 + .14 * np.sin(TAU * .51 * t + seed * .2) + .09 * np.sin(TAU * .91 * t)
    return tone * amp * rub


def bed():
    # Each component crossing the seam has an integer number of cycles or is
    # overlap-added circularly. No fade-to-silence giveaway on every room loop.
    dur = 38.4
    t = time(dur)
    x = np.zeros((t.size, 2))
    for i, f in enumerate([73.43, 146.81, 220., 43.66]):
        cycle = round(f * dur)
        mod = .63 + .37 * np.sin(TAU * (i + 1) * t / dur + .9 * i)
        s = np.sin(TAU * cycle * t / dur + np.sin(TAU * 9 * t / dur) * .08)
        x += pan(s * mod * (.009, .0047, .003, .0015)[i], (-.24, .22, -.38, .32)[i])
    rng = np.random.default_rng(88294)
    # Filtered current of nearly subliminal room air. Frequency-domain generation
    # naturally wraps phase across the loop start.
    for c in range(2):
        freqs = np.fft.rfftfreq(t.size, 1 / FS)
        p = rng.normal(size=freqs.shape) + 1j * rng.normal(size=freqs.shape)
        p *= np.exp(-((freqs - 265) / 225) ** 2) * (1 - np.exp(-freqs / 92)) / np.maximum(26, freqs)
        air = np.fft.irfft(p, n=t.size)
        x[:, c] += .0029 * air / np.std(air)
    phrases = [
        (35.4, 7.7, 50, 1.7, -.24, .013),
        (3.7, 8.1, 57, 2.0, .16, .010),
        (8.0, 6.3, 63, 2.3, -.29, .0076),
        (16.4, 6.8, 55, 1.4, .28, .0105),
        (20.4, 7.8, 53, 2.1, -.36, .010),
        (25.7, 6.8, 57, 1.7, .17, .0090),
        (28.3, 5.7, 63, 2.1, .31, .0067),
    ]
    for i, (start, hold, key, padding, p, gain) in enumerate(phrases):
        cue = pan(wash(hold, key, padding, hz(key), 11 + i), p) * gain
        loc = (np.arange(cue.shape[0]) + round(start * FS)) % t.size
        x[loc] += cue
    for start, key, p in [(6.70, 50, -.22), (13.54, 57, .16), (15.12, 63, .38),
                          (24.40, 55, -.29), (31.25, 53, .24), (32.94, 57, .02)]:
        v = knock(3.9, key, 0, key + round(start))
        for delay, gain in [(0, .021), (.13, .0044), (.24, .0032), (.41, .0026)]:
            add(x, pan(v, p * (1 if delay < .18 else -.88)), start + delay, gain)
    return x


def end():
    x = np.zeros((round(6.4 * FS), 2))
    for i, (start, key, p, gain) in enumerate(
        [(0, 50, -.16, .13), (.35, 53, -.31, .088), (.79, 57, .20, .069),
         (1.29, 62, .31, .044)]
    ):
        v = knock(5.3 - start, key, 0, 1135 + i)
        add(x, pan(v, p), start, gain)
        add(x, pan(v, -p), start + .19, gain * .19)
        add(x, pan(wash(5.35 - start, key, 1.33, hz(key), 95 + i), p),
            start + .18, gain * .16)
    return normalize(x, -18.5)


def write(path, sound):
    data = np.rint(np.clip(sound, -.999, .999) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1 if data.ndim == 1 else data.shape[1])
        f.setsampwidth(2)
        f.setframerate(FS)
        f.writeframes(data.tobytes())


def render(dest, bed_track, clues, final, demo):
    dest.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="AfterlightNightMix-") as temp:
        scratch = Path(temp) / "input.wav"
        tracks = dict(zip(("low", "middle", "high"), clues))
        tracks.update(room_tone=bed_track, resolved=final)
        for suffix, signal in tracks.items():
            write(scratch, signal)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(scratch),
                            "-c:a", "libvorbis", "-q:a", "6",
                            "-metadata", "artist=Afterlight",
                            "-metadata", "title=Night Echo: " + suffix.replace("_", " "),
                            str(dest / f"night_echo_{suffix}.ogg")], check=True)
    if demo:
        mix = bed_track[:round(25.5 * FS)].copy()
        t = time(25.5)
        duck = np.ones(t.size)
        for when in [3.2, 8.8, 14.3, 19.1]:
            duck -= .34 * np.exp(-((t - when - .33) / 1.55) ** 2)
        mix *= (duck * fade(t, .7, 1.7))[:, None]
        for when, sound, p in zip([3.2, 8.8, 14.3], clues, [-.52, .42, .04]):
            add(mix, pan(sound, p), when, .61)
        add(mix, final, 19.1, .96)
        write(demo, mix)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--output", type=Path, default=TRACKS)
    cli.add_argument("--demo", type=Path)
    opts = cli.parse_args()
    render(opts.output, bed(), [clue(i) for i in range(3)], end(), opts.demo)
