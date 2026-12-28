import sys
from PIL import Image
out,cols=sys.argv[1],int(sys.argv[2]);fs=sys.argv[3:]
ims=[Image.open(f).convert('RGB') for f in fs];w,h=600,400
r=-(-len(ims)//cols);S=Image.new('RGB',(cols*w,r*h),'white')
for i,m in enumerate(ims):
    m.thumbnail((w,h));S.paste(m,(i%cols*w+(w-m.width)//2,i//cols*h+(h-m.height)//2))
S.save(out,quality=88)
