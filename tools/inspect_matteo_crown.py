"""Dump source GLB triangles on the upper head in the diagnostic camera's right half."""
import csv
from io import BytesIO
import json

import numpy as np
from PIL import Image

from finish_matteo_crown_atlas import BASE, MODEL, accessor, unpack


def rows(doc, data, projection):
    for mesh_id, mesh in enumerate(doc['meshes']):
        for primitive_id, primitive in enumerate(mesh['primitives']):
            material_id = primitive['material']
            material = doc['materials'][material_id]
            pbr = material['pbrMetallicRoughness']
            image = doc['images'][doc['textures'][pbr['baseColorTexture']['index']]['source']]
            view = doc['bufferViews'][image['bufferView']]
            offset = view.get('byteOffset', 0)
            with Image.open(BytesIO(data[offset:offset + view['byteLength']])) as source:
                atlas = np.asarray(source.convert('RGB'))
            assert atlas.shape == (256, 256, 3)
            attributes = primitive['attributes']
            xyz = accessor(doc, data, attributes['POSITION'])
            uv = accessor(doc, data, attributes['TEXCOORD_0'])
            colors = accessor(doc, data, attributes['COLOR_0'])
            if doc['accessors'][attributes['COLOR_0']].get('normalized', False):
                colors = colors.astype(float) / np.iinfo(colors.dtype).max
            # Godot may reorder triangle corners during import; match exported vertex attributes.
            posed = {tuple(np.float32(v[:5])): np.array(v[5:]) for v in projection[primitive_id]}
            screen = np.array([posed[tuple(v)] for v in np.column_stack((xyz, uv))])
            triangles = accessor(doc, data, primitive['indices']).reshape(-1, 3)
            print(f'mesh {mesh_id}, primitive {primitive_id}, material {material_id}: {len(triangles)} triangles')
            print(f'  POSITION {attributes["POSITION"]}, TEXCOORD_0 {attributes["TEXCOORD_0"]}, '
                  f'COLOR_0 {attributes["COLOR_0"]}, image {image}, PBR {pbr}')
            for triangle_id, triangle in enumerate(triangles):
                if xyz[triangle, 1].max() < 1.68 or screen[triangle, 0].max() < 960:
                    continue
                uvs = uv[triangle].astype(float) * 256
                samples = np.vstack((uvs, uvs.mean(0))).astype(int).clip(0, 255)
                area = abs(np.linalg.det(np.stack((uvs[1] - uvs[0], uvs[2] - uvs[0])))) * .5
                yield [mesh_id, primitive_id, material_id, material['name'], triangle_id, area, *map(json.dumps, (
                    xyz[triangle].tolist(), screen[triangle].tolist(), uvs.tolist(), colors[triangle].tolist(),
                    atlas[samples[:, 1], samples[:, 0]].tolist(), pbr.get('baseColorFactor', [1, 1, 1, 1]),
                ))]


def main():
    # Read the snapshot taken before this fix, so the dump explains the faulty render.
    model = BASE / 'matteo-final-prior' / MODEL.name
    doc, data = unpack(model.read_bytes())
    print(json.dumps(doc['materials'], indent=2))
    projection = json.loads((BASE / 'matteo-posed-projection.json').read_text())
    path = BASE / 'matteo-right-crown-triangles.tsv'
    with path.open('w', encoding='utf8', newline='') as handle:
        writer = csv.writer(handle, delimiter='\t', lineterminator='\n')
        writer.writerow(['mesh', 'primitive', 'material', 'material_name', 'triangle', 'uv_area_texels',
                         'POSITION', 'posed_screen_xyz', 'TEXCOORD_0_x256', 'COLOR_0_normalized',
                         'embedded_RGB_at_vertices_and_centroid', 'base_color_factor'])
        result = list(rows(doc, data, projection))
        writer.writerows(result)
    print(f'{len(result)} upper head triangles (intersect y >= 1.68 m and screen x >= 960): {path.name}')


if __name__ == '__main__':
    main()
