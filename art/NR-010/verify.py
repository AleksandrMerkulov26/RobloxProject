"""Verify the packed client buffers offline with Python 3.14."""
from pathlib import Path
from compression import zstd
from struct import iter_unpack,unpack_from
from base64 import b64decode
import json,re
root=Path(__file__).resolve().parent
inv=json.loads((root/'inventory.json').read_text())
src=(root.parents[1]/'NightRaid/src/client/DenGeometry.luau').read_text()
items=dict(re.findall(r'(Den\w+)=\{"SmoothPlastic","([A-Za-z0-9+/=]+)"',src))
assert inv.keys()==items.keys()
for key,entry in items.items():
    data=zstd.decompress(b64decode(entry,validate=True))
    vertices,faces,palette=unpack_from('<HHB',data)
    assert inv[key][0]==faces
    start=5+3*palette
    end=start+vertices*6
    points=list(iter_unpack('<hhh',data[start:end]))
    assert len(data)==end+faces*22
    def sub(i,j):
        return [a-b for a,b in zip(points[i],points[j])]
    for i,j,k,c,*shades in iter_unpack('<HHHBBBB',data[end:end+faces*10]):
        assert c<palette and all(1<=n<=15 for n in shades)
        u,v=sub(i,j),sub(i,k)
        assert any(u[a]*v[a-1]!=u[a-1]*v[a] for a in range(3)),(key,i,j,k)
    assert (root/(key+'.fbx')).is_file()
print(len(items),'meshes verified,',sum(v[0] for v in inv.values()),'triangles')
