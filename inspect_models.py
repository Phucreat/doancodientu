import json, struct

with open('d:/project/simracing/simracing_game_native/assets/models/mercedes_w210.glb', 'rb') as f:
    f.read(12)
    chunk_len, chunk_type = struct.unpack('<I4s', f.read(8))
    gltf = json.loads(f.read(chunk_len).decode('utf-8'))

mesh = gltf['meshes'][0] # body
prim = mesh['primitives'][0]
pos_acc = gltf['accessors'][prim['attributes']['POSITION']]
print("Mercedes Body Bounds:")
print("  Min:", [round(v, 4) for v in pos_acc['min']])
print("  Max:", [round(v, 4) for v in pos_acc['max']])
