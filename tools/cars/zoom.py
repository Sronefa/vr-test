import sys;from show import *
sc=scene(sys.argv[1]);v=[tuple(float(k) for k in a.split(',')) for a in sys.argv[3:]]
Image.fromarray(np.concatenate([shot(sc,a[0],a[1],900,650,a[2],(a[3],a[4],a[5])) for a in v],1)).save(sys.argv[2],quality=90)
