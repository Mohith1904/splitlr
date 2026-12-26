# pack.py : pictures for the page: cut small, saved as WebP, and one list of how big they are and where their feet stand
import glob,json,os,shutil,subprocess,io,urllib.parse,sys
import numpy as np
from PIL import Image, ImageFilter
S='/tmp/claude-0/s/858591409438/scratchpad/'; R=S+'sign/r/'; O=S+'sign/site/img/'; L=S+'land/img/'; os.makedirs(O,exist_ok=True); META={}; FIVE=['You','Meena','Ravi','Priya','Dev']
def save(im,n,q=84,aq=90): im.save(O+n.replace('@','_high').replace('+','_r')+'.webp','WEBP',quality=q,alpha_quality=aq,method=6)
for n in 'cab0 plane0 boat0 palm1 palm2 table hut tent fire lights flat bags sign stall tower cloud1 cloud2 cloud3 sun wave1 wave2 wave3 rocks stool'.split():
    shutil.copy(L+n+'.webp',O+n+'.webp'); META[n]=json.load(open(L+n+'.json'))
shutil.copy(L+'tile.webp',O+'tile.webp')
faces=[]
for n in FIVE:
    for tag,turns in (('',('','+32','-32')),('@',('','+24','-24'))):
        for t in turns:
            nm=n+tag+t; p=R+nm+'.png'
            if not os.path.exists(p): print('missing',nm); continue
            im=Image.open(p).convert('RGBA'); save(im,nm); META[nm]=json.load(open(R+nm+'.json')); a=np.asarray(im).astype(int)
            for m in 'bj':
                q=R+f'{nm}~{m}.png'
                if not os.path.exists(q): print('missing',nm,m); continue
                b=Image.open(q).convert('RGBA'); d=np.abs(np.asarray(b).astype(int)-a).max(2); d[:int(im.height*.2)]=0; d[int(im.height*.56):]=0; ys,xs=np.where(d>26)
                if len(xs)<20: print('no face',nm,m); continue
                x0,x1,y0,y1=max(0,int(np.percentile(xs,1))-7),min(im.width,int(np.percentile(xs,99))+8),max(0,int(np.percentile(ys,1))-7),min(im.height,int(np.percentile(ys,99))+8)
                c=b.crop((x0,y0,x1,y1)); w,h=c.size; mask=Image.new('L',(w,h),0); mask.paste(255,(4,4,w-4,h-4)); mask=mask.filter(ImageFilter.GaussianBlur(2)); al=np.minimum(np.asarray(c)[...,3],np.asarray(mask)); c.putalpha(Image.fromarray(al)); faces.append((f'{nm}~{m}',c,x0,y0))
W=1000; x=y=rowh=0; spots={}
for k,c,ox,oy in sorted(faces,key=lambda f:-f[1].height):
    if x+c.width+2>W: x=0; y+=rowh+2; rowh=0
    spots[k]=(x,y,c.width,c.height,ox,oy,c); x+=c.width+2; rowh=max(rowh,c.height)
sheet=Image.new('RGBA',(W,y+rowh+2))
for k,(a,b,w,h,ox,oy,c) in spots.items(): sheet.paste(c,(a,b))
if faces: save(sheet,'faces',88,92)
FACES={k:v[:6] for k,v in spots.items()}
for n,scale in (('lying',.75),('moon',.75)):
    if os.path.exists(R+n+'.png'): save(Image.open(R+n+'.png').convert('RGBA'),n,82); META[n]=[round(v*.75,2) for v in json.load(open(R+n+'.json'))]
    else: print('missing',n)
for p in glob.glob(R+'c-*.png'): save(Image.open(p).convert('RGBA').resize((280,280),Image.LANCZOS),os.path.basename(p)[:-4],84)
for n in FIVE:
    p=S+f'art/web/a-{n}.webp'
    if os.path.exists(p): shutil.copy(p,O+f'a-{n}.webp')
B='/home/user/barabar/assets/art/bills/'
for n in 'cab takeoff sailboat pizza tea cheers curry basket hut tent flat bolt clapper gift cake petrol cricket bill'.split(): shutil.copy(B+n+'.webp',O+f'b-{n}.webp')
open(S+'sign/site/js/pictures.js','w').write('// Made by the packing script. For every picture: width, height, and where its feet are. For every face: where it lies on the sheet, and on the friend.\nconst PICTURES = '+json.dumps(META)+';\nconst FACES = '+json.dumps(FACES)+';\n')
print(len(os.listdir(O)),'pictures',sum(os.path.getsize(O+f) for f in os.listdir(O))//1024,'KB; sheet',sheet.size, len(FACES),'faces')
shutil.copy('/home/user/barabar/assets/art/people/12.webp',O+'a-You.webp')
