"""Plays a one-clip .zcd backwards: decodes it, turns the frames round, writes it again with VISE's own writer.
reverse_clip.py <VISE>/scripts/stream-anim <in.zcd> <new dict> <new clip> <out.zcd>   (vise.anim.play has no negative rate)"""
import sys, math
sys.path.insert(0, sys.argv[1])
import numpy as np, zcd_write as W, zcd_inspect as I
KIND = {h: (n, c) for n, (h, _, c) in W.TRACKS.items()}

def series(path):
    r = I.inspect_bytes(open(path, 'rb').read()); assert r['valid'] and len(r['clips']) == 1, r['errors']
    c = r['clips'][0]; a = c['anims'][0]; assert len(c['anims']) == 1 and len(a['blocks']) == 1
    n = a['frames']; v = [np.zeros((n, 4)) for _ in a['tracks']]; step = {}
    for ch in a['blocks'][0]['channels']:
        t, s = ch['item'] >> 2, ch['item'] & 3
        if ch['kind'] == 0: v[t][:, :3] = ch['xyz']
        elif ch['kind'] == 2: v[t][:, s] = ch['value']
        elif ch['kind'] == 4: v[t][:, s] = ch['values']; step[t, s] = ch['bits']
        else: assert ch['kind'] == 7
    out = {}
    for t, x in zip(a['tracks'], v):
        name, nc = KIND[t['kind']]
        if name == 'boneRotation': x[:, 3] = np.sqrt(np.clip(1 - (x[:, :3] ** 2).sum(1), 0, None))
        out[t['bone'], name] = x[:, :nc]
    return out, n, c['duration'], sorted(step.values())

src, n, dur, bits = series(sys.argv[2])
fps = (n - 1) / dur
quant = W._quantize
def tight(col, _):   # the source's own accuracy: about 0.0009
    span = max(col) - min(col); return quant(col, max(2, min(14, math.ceil(math.log2(span / .0005 + 1)))))
W._quantize = tight
tracks = [dict(bone=b, kind=k, keyframes=x[::-1].tolist()) for (b, k), x in src.items()]
blob = W.compile_spec(dict(dict=sys.argv[3], fps=fps, clips=[dict(name=sys.argv[4], frames=n, fps=fps, root_space='native', tracks=tracks)]))[0]
open(sys.argv[5], 'wb').write(blob)
new, n2, dur2, _ = series(sys.argv[5])
assert n2 == n and abs(dur2 - dur) < 1e-3 and new.keys() == src.keys()
worst = max(np.abs(new[k] - src[k][::-1]).max() for k in src)
print(f'{n} frames {dur2:.3f} s, {len(blob)} bytes, worst difference {worst:.5f}, source bits {bits[0]}..{bits[-1]}')
assert worst < .002
