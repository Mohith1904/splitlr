# encode.py <folder with frames NNN.png at 60 a second> <wide|tall> [every] [crf webm] [crf mp4] : ends the film on the flat logo and packs it for the website
import sys,os,math,subprocess,hashlib,glob,re
from PIL import Image,ImageDraw
D,shape=sys.argv[1:3]; every=int(sys.argv[3]) if len(sys.argv)>3 else 1; Q=int(sys.argv[4]) if len(sys.argv)>4 else 36; Q4=int(sys.argv[5]) if len(sys.argv)>5 else 25
W,H=(1280,720) if shape=='wide' else (640,1280); FPS=60//every; LEN=4.16; FLAT=(3.96,4.13); HOLD=.5; COIN=2.38; ref=H if shape=='wide' else W
def flat():
    k=4; o=Image.new('RGB',(W*k,H*k),'#54453A'); d=ImageDraw.Draw(o); z=3.375*ref/860*k; L=math.radians(24); U=(math.sin(L),-math.cos(L)); a=math.asin(3/33.5); top=math.atan2(U[1],U[0])
    for s in (-1,1):
        cx,cy=W*k/2-U[0]*14*s*z,H*k/2-U[1]*14*s*z; n=240; d.polygon([(cx+33.5*z*math.cos(top+s*(a+(math.pi-2*a)*i/n)),cy+33.5*z*math.sin(top+s*(a+(math.pi-2*a)*i/n))) for i in range(n+1)],fill='#F5F1ED')
    return o.resize((W,H),Image.LANCZOS)
F=flat(); F.save(f'{D}/../flat-{shape}.png'); O=f'{D}/../enc-{shape}'; os.makedirs(O,exist_ok=True); [os.remove(f) for f in glob.glob(O+'/*.png')]
n=0; last=max(int(os.path.basename(f)[:3]) for f in glob.glob(D+'/[0-9][0-9][0-9].png'))
for f in range(0,int((LEN+HOLD)*60),every):
    t=f/60; k=max(0,min(1,(t-FLAT[0])/(FLAT[1]-FLAT[0]))); k=k*k*(3-2*k)
    if k>=1: im=F
    else:
        im=Image.open(f'{D}/{min(f,last):03d}.png').convert('RGB'); im=im if im.size==(W,H) else im.resize((W,H),Image.LANCZOS)
        if k>0: im=Image.blend(im,F,k)
    im.save(f'{O}/{n:04d}.png',compress_level=1); n+=1
col='-colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv'.split(); vf='scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int,format=yuv420p'; src=['ffmpeg','-y','-v','error','-framerate',str(FPS),'-i',O+'/%04d.png','-vf',vf]; key=['-force_key_frames',f'0,{COIN}']
B=f'{D}/../{shape}'
def webm():
    base=src+['-c:v','libvpx-vp9','-b:v','0','-crf',str(Q),'-g','600','-row-mt','1','-tile-columns','1','-threads','4','-auto-alt-ref','1','-lag-in-frames','25','-aq-mode','0',*key,*col]
    subprocess.run(base+['-pass','1','-passlogfile',B,'-f','null','/dev/null'],check=True); subprocess.run(base+['-pass','2','-passlogfile',B,'-deadline','good','-cpu-used','1',B+'.webm'],check=True)
def mp4(): subprocess.run(src+['-c:v','libx264','-preset','veryslow','-crf',str(Q4),'-tune','animation','-profile:v','high','-g','600','-aq-mode','3',*key,*col,'-movflags','+faststart',B+'.mp4'],check=True)
from concurrent.futures import ThreadPoolExecutor
with ThreadPoolExecutor(2) as ex: [r.result() for r in (ex.submit(webm),ex.submit(mp4))]
ROOT=os.path.dirname(os.path.abspath(__file__))+'/../../web/'; T=ROOT+'film/'; h=hashlib.sha256(open(B+'.webm','rb').read()+open(B+'.mp4','rb').read()).hexdigest()[:8]; [os.remove(f) for f in glob.glob(T+shape+'.*')]
for e in ('webm','mp4'): open(f'{T}{shape}.{h}.{e}','wb').write(open(f'{B}.{e}','rb').read())
p=ROOT+'film.js'; s=open(p).read(); s,c=re.subn(rf"film/{shape}\.[0-9a-f]{{8}}",f'film/{shape}.{h}',s); assert c==1; open(p,'w').write(s)
print(shape,h,n,'frames',{e:f'{os.path.getsize(B+"."+e)//1024} KB' for e in ('webm','mp4')})
