import sys
from PIL import Image,ImageDraw,ImageFont,ImageChops
# cmp.py out refs.. -- renders..
out=sys.argv[1];i=sys.argv.index('--');refs=sys.argv[2:i];ren=sys.argv[i+1:]
F=lambda s:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',s)
BG=(226,226,226)
def load(f):
    m=Image.open(f)
    if m.mode=='RGBA': b=Image.new('RGB',m.size,BG);b.paste(m,mask=m.split()[3]);m=b
    m=m.convert('RGB');bg=Image.new('RGB',m.size,m.getpixel((2,2)));d=ImageChops.difference(m,bg).convert('L').point(lambda v:255*(v>14));bb=d.getbbox();return m.crop(bb) if bb else m
def rows(fs,cols,w,h):
    n=-(-len(fs)//cols);S=Image.new('RGB',(cols*w,n*h),BG)
    for k,f in enumerate(fs):
        m=load(f);r=min((w-40)/m.width,(h-40)/m.height);m=m.resize((int(m.width*r),int(m.height*r)),Image.LANCZOS)
        S.paste(m,(k%cols*w+(w-m.width)//2,k//cols*h+(h-m.height)//2))
    return S
a=rows(refs,len(refs),2100//len(refs),440);b=rows(ren,3,700,440)
S=Image.new('RGB',(2100,a.height+b.height+120),(40,44,56));d=ImageDraw.Draw(S)
d.text((20,14),'YOUR PICTURES',font=F(28),fill='white');S.paste(a,(0,60));d.text((20,a.height+74),sys.argv[1].split('/')[-1].split('.')[0].upper().replace('-',' ')+': THE 3D MODEL',font=F(28),fill='white');S.paste(b,(0,a.height+120));S.save(out,quality=88)
