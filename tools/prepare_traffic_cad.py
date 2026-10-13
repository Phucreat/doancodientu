"""Convert the user's archived OBJ to a material-separated, metre-scale traffic GLB.

No source files are modified. Vertex clustering is applied independently per material
so glass, rubber and paint boundaries are retained. Requires bundled NumPy only.
"""
import argparse
import collections
import io
import json
import struct
import zipfile
from pathlib import Path
import numpy as np


def material(name):
    n = name.lower()
    color, metal, rough = [0.26, 0.32, 0.38, 1], 0.35, 0.42
    if any(k in n for k in ('glass', 'window')):
        color, metal, rough = [0.025, 0.065, 0.085, 1], 0.15, 0.12
    elif any(k in n for k in ('rubber', 'tire', 'leather', 'carbon', 'black', 'back ')):
        color, metal, rough = [0.028, 0.032, 0.037, 1], 0.05, 0.8
    elif any(k in n for k in ('chrome', 'aluminium', 'aluminum', 'silver', 'brushed')):
        color, metal, rough = [0.5, 0.53, 0.56, 1], 0.85, 0.24
    elif 'red' in n or 'tailight' in n:
        color, metal, rough = [0.45, 0.014, 0.009, 1], 0.1, 0.25
    elif 'white' in n or 'light' in n:
        color, metal, rough = [0.68, 0.72, 0.72, 1], 0.1, 0.25
    return {'name': name, 'pbrMetallicRoughness': {'baseColorFactor': color,
            'metallicFactor': metal, 'roughnessFactor': rough}, 'doubleSided': False}


def convert(archive, output, length, grid, reverse):
    vertices = []
    groups = collections.defaultdict(list)
    active = 'Body'
    with zipfile.ZipFile(archive) as source:
        obj = next(n for n in source.namelist() if n.lower().endswith('.obj'))
        with io.TextIOWrapper(source.open(obj), encoding='utf-8', errors='replace') as stream:
            for line in stream:
                if line.startswith('v '):
                    vertices.append(tuple(map(float, line.split()[1:4])))
                elif line.startswith('usemtl '):
                    active = line[7:].strip()
                elif line.startswith('f '):
                    indices = [int(v.split('/')[0]) for v in line.split()[1:]]
                    indices = [v - 1 if v > 0 else len(vertices) + v for v in indices]
                    for i in range(1, len(indices) - 1):
                        groups[active].append((indices[0], indices[i], indices[i + 1]))
    points = np.asarray(vertices, dtype=np.float32)
    del vertices
    low, high = points.min(axis=0), points.max(axis=0)
    print('Original bounds:', low.tolist(), high.tolist(), flush=True)
    # OBJ is Y-up. Rotate the longest horizontal axis onto +Z without reflection.
    if (high - low)[0] > (high - low)[2]:
        points = points[:, [2, 1, 0]] * [-1, 1, 1]
    if reverse:
        points *= [-1, 1, -1]
    low, high = points.min(axis=0), points.max(axis=0)
    points -= [(low[0] + high[0]) / 2, low[1], (low[2] + high[2]) / 2]
    points *= length / (high[2] - low[2])
    document = {'asset': {'version': '2.0', 'generator': 'Road Mastery CAD preparation'},
                'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'name': 'AudiA4Avant', 'mesh': 0}],
                'meshes': [{'name': 'AudiA4Avant', 'primitives': []}], 'materials': [],
                'accessors': [], 'bufferViews': [], 'buffers': []}
    binary = bytearray()

    def accessor(values, component, kind, bounds=False):
        while len(binary) % 4:
            binary.append(0)
        raw = values.tobytes()
        view = len(document['bufferViews'])
        document['bufferViews'].append({'buffer': 0, 'byteOffset': len(binary), 'byteLength': len(raw)})
        binary.extend(raw)
        data = {'bufferView': view, 'componentType': component, 'count': len(values), 'type': kind}
        if bounds:
            data.update(min=values.min(axis=0).tolist(), max=values.max(axis=0).tolist())
        document['accessors'].append(data)
        return len(document['accessors']) - 1

    original_triangles = sum(len(v) for v in groups.values())
    final_triangles = 0
    for name, faces in groups.items():
        triangles = np.asarray(faces, dtype=np.int32)
        used, remap = np.unique(triangles, return_inverse=True)
        local = points[used]
        local_faces = remap.reshape(-1, 3)
        local_normals = np.zeros_like(local)
        face_normals = np.cross(local[local_faces[:, 1]] - local[local_faces[:, 0]], local[local_faces[:, 2]] - local[local_faces[:, 0]])
        for i in range(3):
            np.add.at(local_normals, local_faces[:, i], face_normals)
        local_normals /= np.maximum(np.linalg.norm(local_normals, axis=1)[:, None], 1e-10)
        cells = np.round(local / grid).astype(np.int32)
        # Do not collapse opposing sides of thin body panels or hard creases together.
        cells = np.column_stack((cells, np.round(local_normals).astype(np.int32)))
        _, inverse = np.unique(cells, axis=0, return_inverse=True)
        counts = np.bincount(inverse)
        simplified = np.column_stack([np.bincount(inverse, weights=local[:, i]) / counts for i in range(3)]).astype('<f4')
        reduced = inverse[remap].reshape(-1, 3)
        keep = (reduced[:, 0] != reduced[:, 1]) & (reduced[:, 1] != reduced[:, 2]) & (reduced[:, 0] != reduced[:, 2])
        reduced = reduced[keep]
        _, unique = np.unique(np.sort(reduced, axis=1), axis=0, return_index=True)
        reduced = reduced[unique]
        area = np.cross(simplified[reduced[:, 1]] - simplified[reduced[:, 0]], simplified[reduced[:, 2]] - simplified[reduced[:, 0]])
        reduced = reduced[np.linalg.norm(area, axis=1) > 1e-7]
        if not len(reduced):
            continue
        normals = np.column_stack([np.bincount(inverse, weights=local_normals[:, i]) for i in range(3)])
        normals /= np.maximum(np.linalg.norm(normals, axis=1)[:, None], 1e-10)
        primitive = {'attributes': {'POSITION': accessor(simplified, 5126, 'VEC3', True),
                                   'NORMAL': accessor(normals.astype('<f4'), 5126, 'VEC3')},
                     'indices': accessor(reduced.astype('<u4').ravel(), 5125, 'SCALAR'),
                     'material': len(document['materials'])}
        document['materials'].append(material(name))
        document['meshes'][0]['primitives'].append(primitive)
        final_triangles += len(reduced)
    document['buffers'] = [{'byteLength': len(binary)}]
    metadata = json.dumps(document, separators=(',', ':')).encode()
    metadata += b' ' * (-len(metadata) % 4)
    binary += b'\0' * (-len(binary) % 4)
    output.parent.mkdir(parents=True, exist_ok=True)
    with output.open('wb') as file:
        file.write(struct.pack('<III', 0x46546c67, 2, 12 + 8 + len(metadata) + 8 + len(binary)))
        file.write(struct.pack('<II', len(metadata), 0x4e4f534a))
        file.write(metadata)
        file.write(struct.pack('<II', len(binary), 0x004e4942))
        file.write(binary)
    report = {'source_archive': archive.name, 'output': output.name, 'grid_m': grid,
              'triangles_before': original_triangles, 'triangles_after': final_triangles,
              'materials': [m['name'] for m in document['materials']],
              'dimensions_m': (points.max(axis=0) - points.min(axis=0)).tolist(),
              'note': 'Source OBJ references missing MTL/textures; named PBR fallback materials assigned.'}
    output.with_suffix('.report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    print(json.dumps(report), flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('archive', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--length', type=float, default=4.76)
    parser.add_argument('--grid', type=float, default=0.025)
    parser.add_argument('--reverse', action='store_true')
    args = parser.parse_args()
    convert(args.archive, args.output, args.length, args.grid, args.reverse)
