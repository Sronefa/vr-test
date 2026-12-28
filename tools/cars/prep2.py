import numpy as np,cv2
from PIL import Image,ImageDraw,ImageFilter
from scipy import ndimage as nd
def go(name,src,add,sub,out):
    o=Image.open('/mnt/user-data/uploads/'+src).convert('RGB');a=np.asarray(o);c=np.asarray(Image.open(f'/tmp/cut/{name}.png'));al=c[...,3]
    r=cv2.matchTemplate(a,c[...,:3],cv2.TM_SQDIFF,mask=(al>200).astype(np.uint8)*255);_,_,(x,y),_=cv2.minMaxLoc(r);print(name,x,y)
    m=np.zeros(a.shape[:2],np.uint8);m[y:y+al.shape[0],x:x+al.shape[1]]=(al>150)*255
    m=Image.fromarray(m);d=ImageDraw.Draw(m)
    for p in sub:d.polygon(p,fill=0)
    for p in add:d.polygon(p,fill=255)
    m=np.asarray(m)>0;m=nd.binary_opening(m,iterations=1);l,n=nd.label(m);m=l==1+np.argmax(nd.sum(m,l,range(1,n+1)));m=nd.binary_fill_holes(nd.binary_closing(np.pad(m,9),iterations=3)[9:-9,9:-9]) if name=='race_front' else m
    if name=='race_front':
        h=Image.fromarray(m.astype(np.uint8)*255);d=ImageDraw.Draw(h)
        d.polygon([(985,322),(1050,324),(1038,355),(968,350)],fill=0);d.polygon([(925,332),(953,330),(944,346)],fill=0);m=np.asarray(h)>0
    A=Image.fromarray(m.astype(np.uint8)*255).filter(ImageFilter.GaussianBlur(.7));q=o.copy();q.putalpha(A);q=q.crop(A.getbbox());q.save(f'/tmp/cut/{name}2.png')
    s=1500/q.width;q=q.resize((1500,int(q.height*s)),3);w=Image.new('RGB',(1700,1200),'white');w.paste(q,(100,(1200-q.height)//2),q);w.save(out)
go('race_back','8aa07fc4-1000076590.jpg',[[(1118,290),(1193,285),(1193,338),(1133,338),(1120,318)],[(853,306),(1190,287),(1190,300),(1120,318),(853,332)],[(740,556),(782,566),(832,562),(900,568),(1000,572),(1060,580),(1092,576),(1095,556),(1137,556),(1134,500),(1143,403),(1105,390),(800,420),(740,500)]],
 [[(735,560),(700,640),(1200,700),(1200,330),(1146,400),(1143,500),(1140,558),(1060,582)]],'/tmp/cut/race_back_in.png')
go('race_front','1f78427e-1000076591.jpg',[[(910,303),(947,296),(960,298),(985,292),(1003,292),(1003,303),(1060,302),(1075,292),(1105,290),(1105,303),(1150,305),(1205,297),(1205,340),(1160,346),(1150,327),(1100,325),(1066,325),(1050,360),(1036,358),(1050,322),(988,320),(970,352),(943,348),(955,328),(912,330)]],
 [[(1158,470),(1158,512),(1130,514),(1120,535),(1090,552),(1050,552),(1050,620),(1250,620),(1250,470)]],'/tmp/cut/race_front_in.png')
