# softens where a shadow meets the edge of its picture, and packs everything for the web
import glob,json,os,shutil,sys
import numpy as np
from PIL import Image
S='/tmp/claude-0/s/858591409438/scratchpad/'; F=S+'art/toys/f/'; O=S+'land/img/'; os.makedirs(O,exist_ok=True); tot=0
for p in sorted(glob.glob(F+'*.png')):
    n=os.path.basename(p)[:-4]
    if not os.path.exists(F+n+'.json'): continue
    im=Image.open(p)
    if n=='tile': im.convert('RGB').resize((300,300),Image.LANCZOS).save(O+'tile.webp','WEBP',quality=80,method=6); continue
    a=np.asarray(im.convert('RGBA')).astype(np.float32); h,w=a.shape[:2]; x=np.arange(w); y=np.arange(h); m=max(8,int(w*.10)); sm=lambda t:np.clip(t,0,1)**2*(3-2*np.clip(t,0,1)); ex=sm(np.minimum(x,w-1-x)/m); ey=sm((h-1-y)/max(6,h*.05)); e=ex[None,:]*ey[:,None]
    if n.startswith('cloud'): a[...,:3]=255-(255-np.clip(a[...,:3]*1.22+14,0,255))*np.array([.62,.72,.82])
    if n.startswith('sun'): a[...,:3]=np.clip(a[...,:3]*np.array([1.03,.97,.86]),0,255)
    soft=a[...,3]<205; a[...,3]=np.where(soft,a[...,3]*e,a[...,3]); a[...,3][a[...,3]<3]=0
    Image.fromarray(a.astype(np.uint8),'RGBA').save(O+n+'.webp','WEBP',quality=84,alpha_quality=88,method=6); shutil.copy(F+n+'.json',O+n+'.json'); tot+=os.path.getsize(O+n+'.webp')
print(len(glob.glob(O+'*.webp')),'pictures',tot//1024,'KB')
