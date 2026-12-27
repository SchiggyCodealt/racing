import sys,json,time,pyarrow.dataset as ds, pyarrow.fs as fs, pyarrow.compute as pc
from concurrent.futures import ThreadPoolExecutor
from shapely import wkb
from shapely.geometry import mapping
name,x0,y0,x1,y1=sys.argv[1],*map(float,sys.argv[2:6])
REL='overturemaps-us-west-2/release/2026-12-16.0/'
s=fs.S3FileSystem(anonymous=True,region='us-west-2')
def py(v):
    if isinstance(v,(bytes,)): return None
    return v
def get(theme,typ):
    t=time.time()
    d=ds.dataset(f'{REL}theme={theme}/type={typ}/',filesystem=s,format='parquet')
    f=(pc.field('bbox','xmin')<x1)&(pc.field('bbox','xmax')>x0)&(pc.field('bbox','ymin')<y1)&(pc.field('bbox','ymax')>y0)
    tb=d.to_table(filter=f)
    feats=[]
    for r in tb.to_pylist():
        g=wkb.loads(r.pop('geometry')); r.pop('bbox',None)
        feats.append({'type':'Feature','geometry':mapping(g),'properties':{k:v for k,v in r.items() if v is not None}})
    json.dump({'type':'FeatureCollection','features':feats},open(f'{name}/{typ}.geojson','w'),default=str)
    return typ,len(feats),round(time.time()-t,1)
jobs=[('buildings','building'),('buildings','building_part'),('transportation','segment'),('base','water'),('base','land'),('base','land_use'),('base','infrastructure'),('places','place')]
with ThreadPoolExecutor(4) as ex:
    for r in ex.map(lambda j:get(*j),jobs): print(*r,flush=True)
