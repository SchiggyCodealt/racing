"""The 30 m height model around the site: Copernicus GLO-30 (free with the credit in CREDITS.land.md) -> TMP/cop.npy
   pip install --target /tmp/land/py tifffile imagecodecs pyamg ; python3 tools/real/land/dem30.py"""
import sys,os,urllib.request;sys.path.insert(0,'/tmp/land/py')
import tifffile,numpy as np
TMP=os.environ.get('TMP_LAND','/tmp/land');n='Copernicus_DSM_COG_10_N43_00_E007_00_DEM'
if not os.path.exists(f'{TMP}/cop.tif'): urllib.request.urlretrieve(f'https://copernicus-dem-30m.s3.amazonaws.com/{n}/{n}.tif',f'{TMP}/cop.tif')
H=tifffile.imread(f'{TMP}/cop.tif',key=0).astype(np.float32);np.save(f'{TMP}/cop.npy',H);print(H.shape,H.min(),H.max())
