#!/usr/bin/env python3
"""Pharaonic shape trial: composite a drawn nemes onto the shipped frames.

STATUS: prototype, NOT wired into the app, NOT a skin. Two attempts so far,
both rejected by me before sending: (1) a striped box hat sitting on the
head, (2) a striped mask that covered the face because the eye line was
derived from the largest orange blob, which in these masters is not the
beak (idle: blob top y=179, eyes are at y~110-150).

Next step: find the eye line from the beak blob that actually sits inside
the head band (highest orange blob above the belly), or from the pupil
pair, then let the cloth follow the skull contour down to that line.
Anchor must never come from the silhouette bbox: confetti in the party
frame inflates it (head width 274 vs 164 on idle).
"""
sys.path.insert(0,'tool')
import theme_skin as T
from PIL import Image, ImageDraw, ImageFilter
GOLD=np.array([228,182,68],dtype=np.float32)/255.0
TEAL=np.array([20,140,150],dtype=np.float32)/255.0

def nemes(path,out_path):
    im=Image.open(path).convert('RGBA')
    a=np.array(im,dtype=np.float32); alpha=a[...,3]; rgb=a[...,:3]/255.0
    h,s,v=T.rgb_to_hsv(rgb); H,W=alpha.shape
    yy=np.arange(H)[:,None]
    # beak: the biggest orange blob -> its top edge is the eye line
    beak=T.hue_window(h,T.REGIONS["beak"])&(s>0.30)&(alpha>8)
    comps=T._components(beak, min_size=200)
    if not comps: return None
    bys=[p[0] for p in comps[0]]; bxs=[p[1] for p in comps[0]]
    beak_top=float(min(bys)); beak_cx=float(np.mean(bxs))
    ys,_=np.nonzero(alpha>8); top=float(ys.min())
    # crest footprint
    crest=np.zeros((H,W),bool)
    for nm in ("crest_red","crest_green","crest_pink"):
        crest|=T.hue_window(h,T.REGIONS[nm])&(s>0.18)&(alpha>8)
    crest&=yy < top+(ys.max()-top)*0.34
    cys,cxs=np.nonzero(crest)
    if not len(cys): return None
    crest_top=float(cys.min())
    eye_line=beak_top-2
    # skull: silhouette above the eye line, widened 3px so the cloth wraps it
    skull=((alpha>8)&(yy<eye_line))
    m=Image.fromarray((skull*255).astype(np.uint8),'L').filter(ImageFilter.MaxFilter(7))
    skull_w=np.array(m)>127
    # crown = skull band above the eye line, plus a hood rising to the crest tip
    cv=Image.new('L',(W,H),0); d=ImageDraw.Draw(cv)
    sk_ys,sk_xs=np.nonzero(skull_w)
    hw=float(sk_xs.max()-sk_xs.min()); cx=float((sk_xs.max()+sk_xs.min())/2)
    # hood: from the skull's top edge up to the crest tip, flaring slightly
    sk_top=float(sk_ys.min())
    d.polygon([(cx-hw*0.52, sk_top+hw*0.10),(cx+hw*0.52, sk_top+hw*0.10),
               (cx+hw*0.44, crest_top+hw*0.10),(cx+hw*0.30, crest_top),
               (cx-hw*0.30, crest_top),(cx-hw*0.44, crest_top+hw*0.10)], fill=255)
    hood=np.array(cv)>127
    shape=(skull_w|hood)
    shape&=yy<eye_line+1
    # lappets: fall from the skull's widest point along the jaw
    lap=Image.new('L',(W,H),0); ld=ImageDraw.Draw(lap)
    lap_w=max(7.0,hw*0.13); lap_h=hw*0.55
    for sgn in (-1,1):
        x=cx+sgn*hw*0.47
        ld.polygon([(x-lap_w*0.5, eye_line-hw*0.18),(x+lap_w*0.5, eye_line-hw*0.18),
                    (x+lap_w*0.30, eye_line+lap_h),(x-lap_w*0.34, eye_line+lap_h)], fill=255)
    shape=shape|(np.array(lap)>127)
    out=a.copy(); out[...,:3]=rgb
    stripe=((np.floor((yy-crest_top)/max(4.0,hw*0.10))%2)==0).astype(np.float32)
    col=GOLD[None,None,:]*(1-stripe[...,None])+TEAL[None,None,:]*stripe[...,None]
    sm=shape.astype(np.float32)[...,None]
    out[...,:3]=out[...,:3]*(1-sm)+col*sm
    band=((shape&(yy>eye_line-hw*0.09)&(yy<=eye_line)).astype(np.float32))
    out[...,:3]=out[...,:3]*(1-band[...,None])+np.array([240,206,110])/255.0*band[...,None]
    # uraeus
    ur=Image.new('L',(W,H),0); ud=ImageDraw.Draw(ur)
    uw=max(3.0,hw*0.05); uh=max(6.0,hw*0.10)
    ud.ellipse([cx-uw,eye_line-hw*0.10-uh*0.6,cx+uw,eye_line-hw*0.10+uh*0.4],fill=255)
    ud.ellipse([cx-uw*0.5,eye_line-hw*0.10-uh*1.15,cx+uw*0.5,eye_line-hw*0.10-uh*0.2],fill=255)
    urm=(np.array(ur)>127).astype(np.float32)
    out[...,:3]=out[...,:3]*(1-urm[...,None])+np.array([250,222,140])/255.0*urm[...,None]
    sh=sm[...,0]
    hi=sh*(1-T._shift(sh,2,2)); dk=sh*(1-T._shift(sh,-2,-2))
    out[...,:3]=out[...,:3]*(1-(hi*0.55)[...,None])+np.array([1.0,0.99,0.92])*(hi*0.55)[...,None]
    out[...,:3]=out[...,:3]*(1-(dk*0.45)[...,None])+np.array([0.34,0.22,0.08])*(dk*0.45)[...,None]
    out[...,3]=np.maximum(alpha*(1-crest.astype(np.float32)), shape.astype(np.float32)*255.0)
    out[...,:3]=np.clip(out[...,:3],0,1)*255.0
    Image.fromarray(out.astype(np.uint8),'RGBA').save(out_path)
    return dict(cx=cx,hw=hw,eye_line=eye_line,crest_top=crest_top)

for n in ('idle','laugh','angry','party','sleepy','wow'):
    print(n, nemes(f'assets/mascot_rig/{n}.png', f'/downloads/nm2_{n}.png'))
