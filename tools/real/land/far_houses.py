"""The buildings of the wider coast (Cap d'Ail to Roquebrune) as rectangles, from Overture Maps -> TMP/wide/buildings.json"""
import json,os,time,pyarrow.dataset as ds, pyarrow.fs as fs, pyarrow.compute as pc
from shapely import wkb
out=os.environ.get('TMP_LAND','/tmp/land')+'/wide/buildings.json';os.makedirs(os.path.dirname(out),exist_ok=True)
x0,y0,x1,y1=7.355,43.700,7.560,43.795
s=fs.S3FileSystem(anonymous=True,region='us-west-2')
t=time.time();d=ds.dataset('overturemaps-us-west-2/release/2026-12-16.0/theme=buildings/type=building/',filesystem=s,format='parquet')
f=(pc.field('bbox','xmin')<x1)&(pc.field('bbox','xmax')>x0)&(pc.field('bbox','ymin')<y1)&(pc.field('bbox','ymax')>y0)
tb=d.to_table(filter=f,columns=['id','geometry','height','num_floors']);L=[]
for r in tb.to_pylist():
    g=wkb.loads(r['geometry']);
    for p in getattr(g,'geoms',[g]):
        m=p.minimum_rotated_rectangle
        if m.geom_type=='Polygon': L.append([[round(a,7),round(b,7)] for a,b in list(m.exterior.coords)[:4]]+[r['height'],r['num_floors'],p.area/max(m.area,1e-15)])
json.dump(L,open(out,'w'));print(len(L),time.time()-t)
