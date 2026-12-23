import json
o=json.load(open('/tmp/td/sbr.json'))
L=['class_name SnowPath','extends RefCounted','## الطرق البديلة لحلبة «قمة الثلج» (نقطة كل 3 م): محسوبة بأداة التصميم. j0/j1: كم مترًا يلتحم السطح بالطريق الرئيسي عند الطرفين.','const PATHS := [']
for b in o:
    n=b['len']; ix=list(range(0,n+1,3))
    if ix[-1]!=n: ix.append(n)
    j=(50,46) if b['id']=='A' else (66,66)
    L.append('\t{"id": "%s", "s0": %.1f, "x0": %.1f, "s1": %.1f, "x1": %.2f, "len": %d, "j0": %d, "j1": %d, "pts": [%s]},'%(b['id'],b['s0'],b['x0'],b['s1'],b['x1'],n,*j,', '.join('%.2f, %.2f, %.2f'%tuple(b['pts'][i]) for i in ix)))
L+=[']','']
open('/home/claude/crazy-rush/scripts/track/SnowPath.gd','w').write('\n'.join(L))
