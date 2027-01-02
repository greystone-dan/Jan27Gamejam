"""Builds the human enemies into humanlab/human/*.glb.   python3 tools/humans/make.py [name]"""
import os, sys
import numpy as np
from base import Body, ROOT
from mesh import Part, join, weld, clip, subdivide, smooth, rgb, noise, SKIN
import outfit, guns, gore, glb
from cast import CAST


def build(name, lite=False):
    spec = CAST[name]
    body = Body(spec['shape'], spec['height'])
    surface = body.skin(**spec['skin'])
    d = outfit.Dresser(body, surface)
    d.lite = lite
    gun, muzzle = guns.into_hand(body, spec['gun']())
    spec['dress'](d)
    d.blood(**spec.get('blood', {}))
    cuts = gore.planes(body)

    # skin that is under clothes would only poke through: drop it, keeping a margin at the edges
    bare = surface
    if d.covered:
        inside = np.minimum.reduce([sd(bare.V) for sd in d.covered])
        bare = bare.take(~(inside[bare.F] < -0.028).all(1))
    head_y = body.j('DEF-neck')[1]
    face = (bare.V[bare.F][:, :, 1] > head_y).all(1)
    skin = [bare.take(face) if lite else subdivide(bare.take(face)), bare.take(~face)]
    parts = skin + d.parts + body.eyes(spec.get('iris', '4a5648')) + body.teeth()

    segments = {}
    for p in parts:
        for seg, q in gore.split(p, cuts).items():
            if len(q.F):
                segments.setdefault(seg, []).append(q)
    meshes = {'seg_' + k: join(v) for k, v in segments.items()}
    # the bare body, never drawn: the game slices it to find the outline of each wound
    core = weld(surface)
    meshes['core'] = core
    for k, p in gore.head_pieces(body, segments['head'], surface, d.weights_at).items():
        meshes[k] = p
    meshes['gun'] = gun

    extras = {'name': spec['title'], 'height': spec['height'], 'muzzle': muzzle.tolist(),
              'hips': float(body.j('DEF-hips')[1]),
              # where the limbs join the trunk, in the rest pose (arms out)
              'arm': body.j('DEF-upper_arm.L').tolist(), 'leg': body.j('DEF-thigh.L').tolist(), 'neck': body.j('DEF-neck').tolist(), 'ual_hips': float(body.skel.ual_hips),
              'cuts': {k: {'near': v[0], 'far': v[1], 'at': cuts[k][0].tolist(), 'out': cuts[k][1].tolist()} for k, v in gore.CUTS.items()}}
    os.makedirs(os.path.join(ROOT, 'humanlab/human'), exist_ok=True)
    out = os.path.join(ROOT, 'humanlab/human/%s%s.glb' % (name, '_lite' if lite else ''))
    glb.write(out, body.skel, body.P, meshes, extras)
    whole = sum(len(m.F) for k, m in meshes.items() if k.startswith('seg_')) + len(gun.F)
    print(name, 'lite' if lite else '', '%d triangles standing, %.1f MB' % (whole, os.path.getsize(out) / 1e6))


if __name__ == '__main__':
    for n in sys.argv[1:] or CAST:
        build(n)
        build(n, True)
