# Takes the synthesised bird calls out of the town's ambience beds (the web game's chirps and dove
# coos), so the real recorded birds the game now plays on top (client/Sounds/Birds) aren't doubled
# by beeps. Bird calls are short, narrow whistles; the beds under them (traffic, wind, rain, crickets'
# steady trill) are broad or steady. So in each moment, any frequency that stands far above both its
# neighbouring frequencies and its own level over the surrounding second is pulled back down to them.
# Loops stay seamless: the bed is processed as a circle.
#
#   python3 -I tools/audio/debird.py in.mp3 out.mp3   (needs numpy and ffmpeg)
import subprocess, sys
import numpy as np

RATE, N, HOP = 44100, 2048, 512
LO, HI = 450, 12000          # Hz: the band birds were drawn in (doves low, chirps high)
FREQ_W, TIME_W = 24, 43      # neighbours: +-24 bins (~500 Hz), +-43 frames (~0.5 s)
OVER = 2.2                   # how far above both a peak must stand to count as a call
# Above SPLIT Hz a calm bed is only a soft steady hiss, so anything that rises over its own level
# for the surrounding three seconds (a chirp, a trill) is pulled back, even if it is broad.
SPLIT, TIME_HI, OVER_HI = 2800, 129, 1.5

def decode(f):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).T.copy()

def encode(x, f):
    pcm = np.ascontiguousarray(x.T.astype(np.float32)).tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-i", "-", "-c:a", "libmp3lame", "-b:a", "192k", f], input=pcm, check=True)

def running_median(a, w, axis):
    # median over a sliding window, by stacking shifted copies (wraps: the loop is a circle)
    shifts = range(-w, w + 1, max(1, w // 6))
    return np.median(np.stack([np.roll(a, s, axis=axis) for s in shifts]), axis=0)

def clean(ch, strong):
    n = len(ch)
    win = np.hanning(N).astype(np.float32)
    frames = n // HOP
    idx = (np.arange(frames)[:, None] * HOP + np.arange(N)[None, :]) % n
    spec = np.fft.rfft(ch[idx] * win, axis=1)
    mag = np.abs(spec)
    f = np.fft.rfftfreq(N, 1 / RATE)
    band = (f >= LO) & (f <= HI)
    m = mag[:, band]
    mf = running_median(m, FREQ_W, 1)
    mt = running_median(m, TIME_W, 0)
    floor = np.maximum(mf, mt)
    target = np.where(m > OVER * floor, floor, m)
    if strong:
        hi = f[band] >= SPLIT
        mh = target[:, hi]
        th = running_median(mh, TIME_HI, 0)
        target[:, hi] = np.where(mh > OVER_HI * th, th, mh)
    gain = np.ones_like(mag)
    gain[:, band] = target / np.maximum(m, 1e-12)
    out_spec = spec * gain
    y = np.fft.irfft(out_spec, n=N, axis=1) * win
    out = np.zeros(n, np.float64)
    norm = np.zeros(n, np.float64)
    np.add.at(out, idx.ravel(), y.ravel())
    np.add.at(norm, idx.ravel(), np.tile(win ** 2, frames))
    return (out / np.maximum(norm, 1e-6)).astype(np.float32)

# Rain and storms are made of quick broad hits themselves: those beds only get the gentle pass.
strong = not any(k in sys.argv[1] for k in ("rain", "storm"))
x = decode(sys.argv[1])
encode(np.stack([clean(c, strong) for c in x]), sys.argv[2])
