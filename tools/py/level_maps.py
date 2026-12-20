# Render a zoomed-out map of each level from its .level file: rooms and hallways, spawn
# markers drawn by enemy type, streams, doors, consoles, pickups. Used for the level guide.
# Usage: python3 tools/py/level_maps.py <out dir> tutorial level1 ... level12
import re, sys, json, math
from PIL import Image, ImageDraw, ImageFont
import os
ROOT=os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LV=os.path.join(ROOT,'levels','%s.level')
OUT=os.path.join(sys.argv[1] if len(sys.argv)>1 else '.','%s.png')
FONT=os.path.join(ROOT,'assets','fonts','chakra_petch_semibold.ttf')
C=9  # px per cell
BG=(13,17,23); FLOOR=(48,56,70); HAZ=(70,52,40)
COL={'chaser':(235,70,70),'stream':(255,120,120),'guard':(170,110,255),'blocker':(40,200,190),
 'shooter':(255,150,40),'miniboss':(240,60,220),'boss':(255,40,80),'traffic':(80,160,255),
 'sleeper':(150,150,160),'patrol':(170,110,255),'swarm':(235,70,70)}
PICK={'h':((230,60,80),'heart'),'g':((110,170,70),'grenade'),'a':((250,215,60),'auto-aim'),'f':((250,140,40),'flamethrower'),
 'r':((210,210,120),'rifle'),'s':((90,220,255),'shield'),'z':((150,190,255),'time freeze')}
def sections(L):
    out={}; cur=None
    for i,l in enumerate(L):
        m=re.match(r'^\[(\w+)\]\s*$',l)
        if m: cur=m.group(1); out[cur]=[]; continue
        if cur: out[cur].append(l)
    return out
def kind_of(t, opts, local):
    if 'sleeping=true' in opts: return 'sleeper'
    if t in local: t=local[t].get('kind',t) if local[t].get('kind')!='standard' else ('swarm' if local[t].get('length')=='single' else 'chaser')
    if t=='boss': return 'boss'
    if t in('miniboss','lesser'): return 'miniboss'
    if t=='shooter': return 'shooter'
    if t=='patrol': return 'patrol'
    if t=='guard': return 'guard'
    if t=='blocker': return 'blocker'
    if t in('faller','crosser'): return 'traffic'
    if t in('single','swarm'): return 'swarm'
    return 'chaser'
def load(name):
    L=open(LV%name).read().split('\n'); S=sections(L)
    grid=list(S['grid']); 
    while grid and grid[0].startswith('# '): grid.pop(0)
    grid=[g for g in grid]
    while grid and grid[-1].strip()=='' : grid.pop()
    rooms={}; letters={}
    for line in S.get('rooms',[]):
        line=line.strip()
        if not line or line.startswith('#'): continue
        k,v=[x.strip() for x in line.split('=',1)]; parts=v.split()
        if len(k)==1: letters[k]=parts[0]
        else:
            x,y,w,h=map(int,parts[:4]); rooms[parts and k]=(x,y,w,h)
    for ch,nm in letters.items():
        pts=[(c,r) for r,row in enumerate(grid) for c,x in enumerate(row) if x==ch]
        if len(pts)<2: continue
        xs=[p[0] for p in pts]; ys=[p[1] for p in pts]
        rooms[nm]=(min(xs)+1,min(ys)+1,max(xs)-min(xs)-1,max(ys)-min(ys)-1)
    local={}
    for line in S.get('types',[]):
        if '=' in line and not line.strip().startswith('#'):
            k,v=line.split('=',1); local[k.strip()]=dict(p.split('=') for p in v.split() if '=' in p)
    groups={}
    for sec in ('spawns','streams'):
        for line in S.get(sec,[]):
            m=re.match(r'^\s*([A-Za-z0-9_]+)\.(\d)\s*=\s*([a-z_]+)(.*)$',line)
            if not m: continue
            room,d,t,opts=m.groups()
            if 'trigger=never' in opts: groups[(room,d)]=None; continue
            k=kind_of(t,opts,local)
            groups[(room,d)]={'kind':k,'stream':sec=='streams','type':t,'opts':opts.strip()}
    markers=[]
    def room_of(c,r):
        best=None
        for k,(x,y,w,h) in rooms.items():
            if x<=c<x+w and y<=r<y+h and (best is None or w*h<rooms[best][2]*rooms[best][3]): best=k
        return best
    for r,row in enumerate(grid):
        for c,ch in enumerate(row):
            if ch in '123456789': markers.append((c,r,room_of(c,r),ch))
    for line in S.get('entities',[]):
        m=re.match(r'^\s*(\d)\s+\w+\s+(\d+)\s+(\d+)\s+room=(\w+)',line)
        if m: markers.append((int(m.group(2)),int(m.group(3)),m.group(4),m.group(1)))
    return grid,rooms,groups,markers
def draw(name, title):
    grid,rooms,groups,markers=load(name)
    W=max(len(r) for r in grid); H=len(grid)
    pad=2
    img=Image.new('RGB',((W+pad*2)*C,(H+pad*2)*C+0),BG); d=ImageDraw.Draw(img)
    def box(c,r): x=(c+pad)*C; y=(r+pad)*C; return x,y
    floorch=set('.123456789PEDchgafrszntHVG')
    for r,row in enumerate(grid):
        for c,ch in enumerate(row):
            if ch in floorch:
                x,y=box(c,r); d.rectangle([x,y,x+C-1,y+C-1],fill=HAZ if ch in 'HVG' else FLOOR)
    # walls outline: wall cells next to floor
    for r,row in enumerate(grid):
        for c,ch in enumerate(row):
            if ch in floorch: continue
            near=any(0<=r+dr<H and 0<=c+dc<len(grid[r+dr]) and grid[r+dr][c+dc] in floorch for dr in(-1,0,1) for dc in(-1,0,1))
            if near:
                x,y=box(c,r); d.rectangle([x,y,x+C-1,y+C-1],fill=(88,98,115))
    f=ImageFont.truetype(FONT,13); fs=ImageFont.truetype(FONT,11)
    stats={'pickups':{},'enemies':{},'streams':{}}
    for r,row in enumerate(grid):
        for c,ch in enumerate(row):
            x,y=box(c,r); cx,cy=x+C/2,y+C/2
            if ch=='D': d.rectangle([x,y,x+C-1,y+C-1],fill=(230,140,40))
            elif ch=='E': d.rectangle([x-2,y-2,x+C+1,y+C+1],fill=(60,220,120))
            elif ch=='c': d.rectangle([x,y,x+C-1,y+C-1],fill=(60,230,255),outline=(255,255,255))
            elif ch=='P':
                d.ellipse([cx-7,cy-7,cx+7,cy+7],fill=(255,255,255),outline=(0,0,0),width=2)
            elif ch=='n': d.ellipse([cx-6,cy-6,cx+6,cy+6],fill=(255,170,220),outline=(0,0,0))
            elif ch=='v': d.rectangle([x,y+C-4,x+C-1,y+C-1],fill=(255,120,120))
            elif ch in PICK:
                col,nm=PICK[ch]; stats['pickups'][nm]=stats['pickups'].get(nm,0)+1
                d.rounded_rectangle([cx-7,cy-7,cx+7,cy+7],radius=3,fill=col,outline=(0,0,0),width=2)
                d.text((cx,cy),ch.upper(),font=fs,fill=(0,0,0),anchor='mm')
    for (c,r,room,dg) in markers:
        g=groups.get((room,dg))
        if g is None: continue
        k=g['kind']; col=COL[k]; x,y=box(c,r); cx,cy=x+C/2,y+C/2
        key=g['type']
        if g['stream'] and k!='traffic':
            stats['streams'][f'{room}']=stats['streams'].get(room,0)+1
            d.ellipse([cx-7,cy-7,cx+7,cy+7],outline=col,width=3); continue
        stats['enemies'][k]=stats['enemies'].get(k,0)+1
        if k=='boss':
            pts=[(cx+14*math.cos(a*math.pi/5-math.pi/2)*(1 if a%2==0 else .45), cy+14*math.sin(a*math.pi/5-math.pi/2)*(1 if a%2==0 else .45)) for a in range(10)]
            d.polygon(pts,fill=col,outline=(255,255,255))
        elif k=='miniboss': d.ellipse([cx-9,cy-9,cx+9,cy+9],fill=col,outline=(255,255,255),width=2)
        elif k=='shooter': d.polygon([(cx,cy-8),(cx+7,cy+6),(cx-7,cy+6)],fill=col,outline=(0,0,0))
        elif k=='patrol': d.polygon([(cx,cy-6),(cx+6,cy),(cx,cy+6),(cx-6,cy)],outline=col,width=2)
        elif k=='guard': d.polygon([(cx,cy-7),(cx+7,cy),(cx,cy+7),(cx-7,cy)],fill=col,outline=(0,0,0))
        elif k=='blocker': d.rectangle([cx-6,cy-6,cx+6,cy+6],fill=col,outline=(0,0,0))
        elif k=='traffic':
            dr=(0,1) if g['type']=='faller' or 'dir=down' in g['opts'] else (1,0)
            if 'dir=left' in g['opts']: dr=(-1,0)
            if 'dir=up' in g['opts']: dr=(0,-1)
            d.line([cx-dr[0]*7,cy-dr[1]*7,cx+dr[0]*7,cy+dr[1]*7],fill=col,width=3)
            d.polygon([(cx+dr[0]*9,cy+dr[1]*9),(cx+dr[0]*3-dr[1]*5,cy+dr[1]*3-dr[0]*5),(cx+dr[0]*3+dr[1]*5,cy+dr[1]*3+dr[0]*5)],fill=col)
        elif k=='sleeper': d.ellipse([cx-4,cy-4,cx+4,cy+4],fill=col)
        elif k=='swarm': d.ellipse([cx-3,cy-3,cx+3,cy+3],fill=col)
        else: d.ellipse([cx-5,cy-5,cx+5,cy+5],fill=col,outline=(0,0,0))
    for nm,(x,y,w,h) in rooms.items():
        px,py=box(x+w/2,y)
        label=re.sub(r'(?<=[a-z])(?=[A-Z])',' ',nm)
        tw=d.textlength(label,font=f)
        ty=py+4 if h>=4 else py-16
        d.rectangle([px-tw/2-4,ty-1,px+tw/2+4,ty+15],fill=(13,17,23))
        d.text((px,ty+7),label,font=f,fill=(235,235,240),anchor='mm')
    img.save(OUT%name, optimize=True)
    return img.size, stats, list(rooms), sorted({(k[0],g['type'],g['opts'][:70],g['stream']) for k,g in groups.items() if g})
if __name__=='__main__':
    res={}
    for name in sys.argv[2:]:
        size,stats,rooms,gs=draw(name,name)
        res[name]={'size':size,'stats':stats,'rooms':rooms}
        print(name,size,json.dumps(stats))

