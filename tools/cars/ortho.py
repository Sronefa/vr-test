import numpy as np;from PIL import Image,ImageDraw;from geo import *
L={'race':4.5,'van':5.2,'city':4.5}
for car in L:
    P,N,U,I,T=load(f'/tmp/dl/{car}/{car}_plain.glb');P=P*L[car];mx=P.max(0);H=mx[1]
    print(car,P.min(0),mx)
    s=220 if car!='van' else 190
    def view(ax,flip,ay,depth,name):
        a=P[:,ax]*(-1 if flip else 1);b=P[:,ay];lo=a.min();w=int((a.max()-lo)*s)+60;h=int((b.max()-b.min())*s)+60
        S=np.stack([(a-lo)*s+30,h-30-(b-b.min())*s],1);t,ba,z=raster(S,50-depth,I,w,h);m=t>=0
        uv=(U[I[t]]*ba[...,None]).sum(2);im=np.where(m[...,None],sample(T,uv*2048),235).astype(np.uint8);im=Image.fromarray(im);d=ImageDraw.Draw(im)
        for k in range(-30,31):
            v=k/10;x=(((-v if flip else v))-lo)*s+30;c=(255,0,0) if k%5==0 else (255,120,120)
            if 0<x<w: d.line((x,0,x,h),fill=c,width=1);d.text((x+1,1),f'{v:g}',fill=(0,0,0))
            y=h-30-(v-b.min())*s
            if 0<y<h: d.line((0,y,w,y),fill=c,width=1);d.text((1,y),f'{v:g}',fill=(0,0,0))
        im.save(f'out/o_{car}_{name}.png')
    view(0,True,1,-P[:,2],'left')      # front at left, seen from -z
    view(2,True,1,P[:,0],'front');view(2,False,1,-P[:,0],'back')
    view(0,True,2,P[:,1],'top')
