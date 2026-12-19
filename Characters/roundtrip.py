"""Verify the exact files used by Godot in a fresh Blender scene, one per ID."""
import bpy,json,math,struct,hashlib
from pathlib import Path
root=Path(__file__).resolve().parent
result={}
for i in range(21):
    num=f'{i:02}'
    p=root/'export'/f'{num}.glb'
    b=p.read_bytes()
    assert b==(root.parent/'Arena'/'actors'/p.name).read_bytes()
    assert struct.unpack_from('<4sII',b)==(b'glTF',2,len(b))
    doc=json.loads(b[20:20+struct.unpack_from('<I',b,12)[0]])
    tris=sum(doc['accessors'][prim['indices']]['count']//3 for m in doc['meshes'] for prim in m['primitives'])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(p))
    objects=[o for o in bpy.context.scene.objects if o.type=='MESH']
    assert {o.name for o in objects} >= {'Head','Body','ArmL','ArmR','LegL','LegR','Weapon'}
    assert all(o.data.materials and all(o.data.materials) for o in objects)
    assert all(not o.data.validate(clean_customdata=False) for o in objects),num
    counts={o.name:sum(len(f.vertices)-2 for f in o.data.polygons) for o in objects}
    pts=[o.matrix_world@v.co for o in objects if o.name!='Extra' for v in o.data.vertices]
    assert all(math.isfinite(x) for pt in pts for x in pt)
    assert sum(counts.values())==tris and 0<tris<35000
    bounds=[[round(op(pt[k] for pt in pts),3) for k in range(3)] for op in [min,max]]
    assert bounds[0][2]>=-.01 and bounds[1][2]>55 and bounds[1][1]-bounds[0][1]>20,(num,bounds)
    result[num]=dict(sha256=hashlib.sha256(b).hexdigest(),triangles=tris,by_part=counts,blender_xyz_bounds=bounds,bytes=len(b))
    print("ROUNDTRIP",num,tris,bounds)
(root/'review'/'roundtrip.json').write_text(json.dumps(result,indent=2,sort_keys=True))
