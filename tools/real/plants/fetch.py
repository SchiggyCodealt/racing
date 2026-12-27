"""The photo textures the plants are made of, from Poly Haven (CC0): only the leaf and bark pictures of its plant models
(the models themselves are up to gigabytes and are not used).
   python3 tools/real/plants/fetch.py [folder=/tmp/plants_src]      -> <folder>/<name>_{d,n,a,r}.png|jpg
Each entry: our name, the asset, the key of its colour map; normal, alpha and arm maps go by the same part's name."""
import sys,os,json,urllib.request
RES='1k'
LEAVES={ # name: (asset, prefix of its maps; '' = the plain Diffuse / nor_gl / Alpha)
 'island':('island_tree_01','leaves_'),'jacaranda':('jacaranda_tree','leaves_'),'small02':('tree_small_02','leaves_'),
 'pine':('pine_tree_01','twig_'),'pinesap':('pine_sapling_small','twig_'),'fir':('fir_tree_01','twig_'),
 'searsia_b':('searsia_burchellii',''),'searsia_l':('searsia_lucida',''),'othonna':('othonna_cerarioides',''),'didelta':('didelta_spinosa',''),
 'rooibos':('wild_rooibos_bush',''),'shrub1':('shrub_01',''),'shrub2':('shrub_02',''),'shrub3':('shrub_03',''),'shrub4':('shrub_04',''),
 'bermuda':('grass_bermuda_01',''),'grass1':('grass_medium_01',''),'grass2':('grass_medium_02',''),'gazania':('flower_gazania',''),
 'ursinia':('flower_ursinia',''),'heliophila':('flower_heliophila',''),'periwinkle':('periwinkle_plant',''),'pachira':('pachira_aquatica_01','leaves_'),
 'pot1':('potted_plant_01','leaves_'),'pot2':('potted_plant_02','leaves_'),'fern':('fern_02','')}
BARKS={'bark_palm':'palm_tree_bark','bark_pine':'pine_bark','bark_plane':'bark_platanus','bark_olive':'japanese_hackberry_bark','bark_grey':'bark_willow'}
def get(u): return urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'asset-fetch/1.0'}),timeout=300).read()
def main(out):
    os.makedirs(out,exist_ok=True)
    for n,(a,p) in {**LEAVES,**{k:(v,'') for k,v in BARKS.items()}}.items():
        f=json.loads(get('https://api.polyhaven.com/files/'+a))
        for k,keys in {'d':(p+'diff','Diffuse'),'n':(p+'nor_gl','nor_gl'),'a':(p+'alpha','Alpha','opacity'),'r':(p+'arm','arm')}.items():
            for q in keys:
                if q in f and not (q[0].isupper() and p): break
            else: continue
            m=f[q][RES]; e='png' if k=='a' and 'png' in m else 'jpg'
            path=f'{out}/{n}_{k}.{e}'
            if not os.path.exists(path): open(path,'wb').write(get(m[e]['url']))
        print(n,[x for x in sorted(os.listdir(out)) if x.startswith(n+'_')])
if __name__=='__main__': main(sys.argv[1] if len(sys.argv)>1 else '/tmp/plants_src')
