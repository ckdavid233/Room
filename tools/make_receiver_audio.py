"""Generate the original band-limited radio-courtyard tone bed and calls.
No recordings, melody, speech, or third-party assets are sampled.
"""
import math
import random
import struct
import wave
from pathlib import Path

rate = 16000
secs = 8.0
rng = random.Random(8474)
ambient = 0.0
buf = bytearray()
for i in range(round(rate * secs)):
    t = i / rate
    ambient = ambient * .975 + .025 * rng.uniform(-1., 1.)
    sample = ambient * .18 * (.80 + .20 * math.sin(math.tau * t / secs))
    for start, span, base, lift in [
        (.72,.16,1240.,280.), (.96,.12,1400.,220.), (1.15,.14,1280.,-180.),
        (3.35,.21,1100.,430.), (3.62,.15,1230.,-200.), (5.78,.17,1420.,-230.),
        (6.05,.12,1230.,185.), (6.22,.18,1310.,260.),
    ]:
        u = t - start
        if 0 < u < span:
            amplitude = math.sin(math.pi * u / span) ** 2 * .28
            phase = math.tau * (base * u + lift * u * u / span)
            sample += amplitude * (math.sin(phase) + .10 * math.sin(2 * phase))
    gain = min(1., i / 120, (rate * secs - 1 - i) / 120)
    buf.extend(struct.pack("<h", round(30000 * sample * gain)))
out = Path(__file__).resolve().parents[1] / "native" / "home" / "receiver_court.wav"
with wave.open(str(out), "wb") as f:
    f.setparams((1, 2, rate, 0, "NONE", "not compressed"))
    f.writeframes(buf)
print(out.name, "original synthetic courtyard broadcast")
