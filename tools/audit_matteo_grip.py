"""Audit sampled Godot skinning and the breviary by exact triangle BVH tests in Blender."""
import json
import math
from pathlib import Path

import numpy as np
from mathutils import Euler
from mathutils.bvhtree import BVHTree

SAMPLE = Path(__file__).resolve().parents[1] / '.dream-loop/goal_overhaul/phase6_work/grip.json'


def tree(tris):
    vertices = tris.reshape(-1, 3).tolist()
    faces = np.arange(len(vertices)).reshape(-1, 3).tolist()
    return BVHTree.FromPolygons(vertices, faces, all_triangles=True)


def main():
    data = json.loads(SAMPLE.read_text())
    # Godot YXZ multiplies Ry * Rx * Rz; the equivalent Blender Euler order is ZXY.
    rotation = Euler(tuple(math.radians(v) for v in data['rotation']), 'ZXY')
    book = np.array(data['prop']) @ np.array(rotation.to_matrix()).T + data['offset']
    assert len(book) > 0
    breviary = tree(book)
    heights = {}
    for cue in ('idle_prop', 'talk_nod', 'react_tell'):
        frames = [frame for frame in data['frames'] if frame['clip'] == cue]
        assert len(frames) >= 20
        collisions, wrist = 0, 0.
        gaps = []
        for frame in frames:
            tris = np.array(frame['tris'])
            assert len(tris) > 0
            collisions += len(breviary.overlap(tree(tris)))
            wrist = max(wrist, math.degrees(math.acos(np.clip(frame['forearm'][1], -1, 1))))
            verts = np.unique(tris.reshape(-1, 3), axis=0)
            # Check the part of the hand past the wrist; sleeve proximity alone is not a grip.
            fingers = verts[(abs(verts[:, 0]) < .055) & (verts[:, 1] > .028) & (verts[:, 1] < .105)
                            & (abs(verts[:, 2]) < .069)]
            gaps.append(min(breviary.find_nearest(v.tolist())[3] for v in fingers))
        print(f'{cue}: {len(frames)} samples, {collisions} intersections, '
              f'left bend {wrist:.3f}°, palm gap {min(gaps)*1000:.2f}–{max(gaps)*1000:.2f} mm', flush=True)
        cross = min(frame['book_up'] for frame in frames)
        edge = min(frame['right_edge'] for frame in frames)
        twist = max(frame['right_twist'] for frame in frames)
        print(f'  cross up >= {cross:.3f}, right hand inward >= {edge:.3f}, right twist <= {twist:.2f}°', flush=True)
        assert collisions == 0 and wrist <= 18 and min(gaps) >= .002 and max(gaps) <= .012
        assert cross > .65 and edge > .55 and twist < 25
        heights[cue] = max(frame['wrist'][1] for frame in frames)
        if cue == 'react_tell':
            right_y = np.array([frame['right_wrist'][1] for frame in frames])
            peaks = np.flatnonzero((right_y[1:-1] > right_y[:-2]) & (right_y[1:-1] > right_y[2:])) + 1
            beats = [int(i) for i in peaks if i >= 4 and i + 4 < len(right_y)
                     and right_y[i] - max(right_y[i-4], right_y[i+4]) > .006]
            print(f'Counting gesture: {len(beats)} peaks at frames {beats}', flush=True)
            assert len(beats) == 6
    lift = heights['talk_nod'] - heights['idle_prop']
    print(f'Peak talk lift over idle: {lift * 100:.2f} cm', flush=True)
    assert .06 <= lift <= .10


if __name__ == '__main__':
    main()
