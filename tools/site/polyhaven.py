"""Fetch CC0 assets from Poly Haven into assets/real/ (with .import files that compress them for the graphics card).
   python3 tools/site/polyhaven.py tex <id> [res=1k]       -> assets/real/tex/<id>/{albedo,normal,arm}.jpg
   python3 tools/site/polyhaven.py model <id> [res=1k] <out folder>   the glTF as it is (work on it in Blender, then export)
   python3 tools/site/polyhaven.py hdri <id> [res=2k]      -> assets/real/sky/<id>.hdr
   python3 tools/site/polyhaven.py find <kind: textures|models|hdris> <word> ...   ids, tags
arm: R = ambient occlusion, G = roughness, B = metallic (Godot's ORM order). Normals are OpenGL (+Y), as Godot wants."""
import sys,json,os,urllib.request
def get(u):
    r=urllib.request.Request(u,headers={'User-Agent':'asset-fetch/1.0'}); return urllib.request.urlopen(r,timeout=120).read()
def api(p): return json.loads(get('https://api.polyhaven.com/'+p))
def imp(path,normal=False,size_limit=0):
    open(path+'.import','w').write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{os.path.relpath(path,'.')}"

[params]

compress/mode=2
compress/high_quality=false
compress/normal_map={1 if normal else 2}
mipmaps/generate=true
process/size_limit={size_limit}
detect_3d/compress_to=0
''')
if __name__=='__main__':
    kind,a=sys.argv[1],sys.argv[2:]
    if kind=='find':
        for k,v in api('assets?t='+a[0]).items():
            t=' '.join([k,v['name']]+v.get('tags',[])+v.get('categories',[])).lower()
            if all(w.lower() in t for w in a[1:]): print(k,'|',v['name'],'|',','.join(v.get('categories',[])),'|',v.get('dimensions') or v.get('polycount') or '')
    elif kind=='tex':
        res=a[1] if len(a)>1 else '1k'; f=api('files/'+a[0]); d='assets/real/tex/'+a[0]; os.makedirs(d,exist_ok=True)
        for key,name in(('Diffuse','albedo'),('nor_gl','normal'),('arm','arm')):
            if key not in f: print('no',key); continue
            p=f'{d}/{name}.jpg'; open(p,'wb').write(get(f[key][res]['jpg']['url'])); imp(p,name=='normal'); print(p,os.path.getsize(p)//1024,'KB')
    elif kind=='hdri':
        res=a[1] if len(a)>1 else '2k'; f=api('files/'+a[0])['hdri'][res]['hdr']; os.makedirs('assets/real/sky',exist_ok=True)
        p=f'assets/real/sky/{a[0]}.hdr'; open(p,'wb').write(get(f['url'])); print(p,os.path.getsize(p)//1024,'KB')
    elif kind=='model':
        res=a[1]; out=a[2]; f=api('files/'+a[0])['gltf'][res]['gltf']; os.makedirs(out,exist_ok=True)
        open(f'{out}/{a[0]}.gltf','wb').write(get(f['url']))
        for n,i in f['include'].items():
            os.makedirs(os.path.dirname(f'{out}/{n}') or '.',exist_ok=True); open(f'{out}/{n}','wb').write(get(i['url']))
        print(out,sum(i['size'] for i in f['include'].values())//1024,'KB')
