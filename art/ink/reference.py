"""The picture every other picture is held against: reference.webp, one screen of the
game drawn whole. Kept so that a shape in it can be read, not to be imported.

    python reference.py <directory>     writes <directory>/d.html"""
import math,random,sys
import os
F=os.path.join(os.path.dirname(os.path.abspath(__file__)),"../../godot/assets/fonts/")
W,H=1280,720
def rnd(s): return random.Random(s)
def P(d,**k): return '<path d="%s" %s/>'%(d,' '.join('%s="%s"'%(a.replace('_','-'),b) for a,b in k.items()))
def poly(pts,close=True): return 'M'+' L'.join('%.1f %.1f'%p for p in pts)+(' Z' if close else '')
# ---- one woman, facing: every shape is shared by the three styles
FACE="M556 176 C552 128 590 104 640 104 C690 104 728 128 724 176 C724 222 712 262 690 288 C672 310 656 318 640 318 C624 318 608 310 590 288 C568 262 556 222 556 176 Z"
NECK="M606 288 C608 322 602 344 588 356 L692 356 C678 344 672 322 674 288 C662 308 650 316 640 316 C630 316 618 308 606 288 Z"
HAIR="M640 84 C574 80 538 120 540 182 C540 214 546 240 554 256 C562 246 562 230 562 206 C566 160 598 138 640 122 C682 138 714 160 718 206 C718 230 718 246 726 256 C734 240 740 214 740 182 C742 120 706 80 640 84 Z"
BUN="M640 90 C598 92 584 66 594 44 C602 24 624 18 640 18 C656 18 678 24 686 44 C696 66 682 92 640 90 Z"
BODY="M588 346 C540 362 470 372 440 412 C424 436 418 470 414 520 L866 520 C862 470 856 436 840 412 C810 372 740 362 692 346 C676 372 604 372 588 346 Z"
COLL="M590 342 C578 352 566 366 560 384 L622 414 L640 380 L658 414 L720 384 C714 366 702 352 690 342 C676 366 604 366 590 342 Z"
def eye(s):
    x=640+s*38
    return x,"M%d 196 C%d 184 %d 184 %d 198 C%d 206 %d 206 %d 196 Z"%(x-s*20,x-s*8,x+s*10,x+s*21,x+s*8,x-s*8,x-s*20)
NOSE="M626 178 C628 206 624 226 616 240 C620 250 632 246 640 251 C648 246 660 250 664 240"
BROW=["M584 176 C594 164 612 162 626 172","M696 176 C686 164 668 162 654 172"]
MOUTH="M614 276 C626 271 634 270 640 273 C646 270 654 271 666 276"
LIP="M620 277 C630 286 650 286 660 277 C652 279 628 279 620 277 Z"
CRACK="M664 108 L656 128 L668 142 L658 160 L672 178 L664 196 L678 214 L670 236 L680 252"
def hand(cx,cy,s,k=1.0):
    """fingers as strokes: (d, width)"""
    a=lambda x,y:(cx+s*x*k,cy+y*k)
    def seg(*p): q=[a(*z) for z in p]; return 'M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f'%sum(q,())
    return [(seg((-46,8),(-62,-30),(-58,-62),(-46,-92)),23),(seg((-20,-6),(-28,-60),(-24,-96),(-12,-126)),24),(seg((8,-8),(4,-60),(10,-98),(24,-128)),24),(seg((34,2),(36,-44),(46,-78),(62,-104)),22),(seg((44,48),(70,30),(84,4),(98,-14)),23),
            (seg((-20,30),(-18,60),(-10,110),(-4,170)),74),(seg((14,30),(12,60),(6,110),(8,170)),70)]
def sun(cx,cy,r0,r1,n=24):
    o=[]
    for i in range(n*2): a=math.pi*i/n; r=r1 if i%2==0 else r0; o.append((cx+r*math.cos(a),cy+r*math.sin(a)*.34))
    return poly(o)
SIGN={"feu":"M0 16 C-16 12 -16 -4 -6 -12 C-6 -4 0 -4 -2 -20 C12 -12 18 8 0 16 Z","eau":"M0 -20 C10 -4 14 2 12 9 C8 18 -8 18 -12 9 C-14 2 -10 -4 0 -20 Z","terre":"M-14 -8 L0 -16 L14 -8 L14 8 L0 16 L-14 8 Z M-14 -8 L0 0 L14 -8 M0 0 L0 16","air":"M-16 -6 C-4 -14 2 4 16 -6 M-16 4 C-4 -4 2 14 16 4"}
CARDS=[("feu","Renverser","la chaise",1,"+2"),("eau","Lui tenir","la main",1,"?"),("terre","Disposer","les pierres",2,"?"),("air","Ouvrir","la fenêtre",1,"+3")]
def art(k,st):
    f,l=st
    if k=="feu": return P("M-26 34 L-12 -4 L24 -26 L30 -18 L-4 6 L-16 38 Z M-4 6 L26 30 L18 36 L-10 14 M-12 -4 L-34 -28 L-26 -34 L-2 -10",fill=f,stroke=l,stroke_width=2.4,stroke_linejoin="round")
    if k=="eau": return P("M-44 6 C-26 -14 -6 -14 6 -4 L30 -8 C38 -8 38 2 30 4 L8 10 C-8 22 -28 24 -44 26 Z M44 22 C26 32 10 30 -4 18 M-6 -4 C4 2 14 2 22 0",fill=f,stroke=l,stroke_width=2.4,stroke_linejoin="round")
    if k=="terre": return ''.join('<ellipse cx="%d" cy="%d" rx="11" ry="7.5" fill="%s" stroke="%s" stroke-width="2.4"/>'%(x+y//9,y,f,l) for y in (-18,4,26) for x in (-30,-2,26))
    return P("M-28 -34 L28 -34 L28 34 L-28 34 Z M0 -34 L0 34 M-28 0 L28 0 M-28 -34 L-44 -24 L-44 40 L-28 34 M28 -34 L44 -24 L44 40 L28 34",fill=f,stroke=l,stroke_width=2.4,stroke_linejoin="round")
def text(x,y,t,size,fill,font="A",anchor="start",extra=""): return '<text x="%s" y="%s" font-family="%s" font-size="%s" fill="%s" text-anchor="%s" %s>%s</text>'%(x,y,font,size,fill,anchor,extra,t)
FONT='<style>@font-face{font-family:A;src:url(file://%sAlegreya-Medium.ttf)}@font-face{font-family:B;src:url(file://%sAlegreya-Bold.ttf)}@font-face{font-family:F;src:url(file://%sIMFellEnglish-Regular.ttf)}</style>'%(F,F,F)
def roots(seed,cx,cy,n,L,up=False):
    r=rnd(seed); o=[]
    for i in range(n):
        a=(math.pi*(i+.5)/n)+(math.pi if up else 0); x,y=cx+30*math.cos(a),cy; p=[(x,y)]
        for k in range(5): a+=r.uniform(-.45,.45); x+=L/5*math.cos(a)*1.4; y+=L/5*math.sin(a)*.55; p.append((x,y))
        o.append(p)
    return o
def curve(p):
    d='M%.1f %.1f'%p[0]
    for a,b in zip(p[1:],p[2:]): d+=' Q%.1f %.1f %.1f %.1f'%(a[0],a[1],(a[0]+b[0])/2,(a[1]+b[1])/2)
    return d+' L%.1f %.1f'%p[-1]
MINI="M960 262 C948 250 962 232 984 236 L1130 236 C1154 232 1166 250 1156 266 L1150 366 C1150 380 1136 384 1124 382 L988 382 C972 384 962 376 964 362 Z"
SCR="M984 260 L1132 260 C1138 300 1136 330 1130 350 L988 350 C980 330 980 300 984 260 Z"
KEYB="M950 396 L1160 396 L1186 446 L930 446 Z"
# ============================================================ D. engraving by lamplight
def DD():
    r=rnd(12); o=[]; a=o.append
    ink="#120b14"; night="#1b1026"; pap="#efe0bd"; red="#c23a2b"; blue="#2f5f94"; och="#e0a23a"; grn="#5c7a3c"; flesh="#f0c792"; dusk="#6a2f3c"; rim="#ffd48a"; gl="#5cf0b8"
    a('<defs>'+FONT+'<filter id="w" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="2" seed="4"/><feDisplacementMap in="SourceGraphic" scale="3"/></filter><filter id="b1" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="24"/></filter><filter id="b4" filterUnits="userSpaceOnUse" x="560" y="60" width="220" height="240"><feGaussianBlur stdDeviation="5"/></filter>'
      '<filter id="pap"><feTurbulence type="fractalNoise" baseFrequency=".7" numOctaves="4" seed="8"/><feColorMatrix values="0 0 0 0 .1  0 0 0 0 .05  0 0 0 0 .08  0 0 0 .75 -.32"/></filter>'
      '<radialGradient id="tl" cx=".5" cy=".0" r=".75"><stop offset="0" stop-color="#ff9a48" stop-opacity=".55"/><stop offset="1" stop-color="#ff9a48" stop-opacity="0"/></radialGradient>')
    for n,ang,gap,wd,c in(("h1",38,5,1.5,ink),("h2",-42,5,1.5,ink),("h5",38,3.8,1.9,ink),("hr",38,5,1.3,rim),("hd",38,6,1.4,"#3a1c34")): a('<pattern id="%s" width="%s" height="%s" patternUnits="userSpaceOnUse" patternTransform="rotate(%s)"><rect width="%s" height="%s" fill="%s"/></pattern>'%(n,gap,gap,ang,gap,wd,c))
    for n,d in(("cf",FACE),("cb",BODY),("ch",HAIR),("cbu",BUN),("cn",NECK),("cc",COLL)): a('<clipPath id="%s"><path d="%s"/></clipPath>'%(n,d))
    a('</defs><rect width="1280" height="720" fill="%s"/>'%night)
    L=dict(stroke=ink,stroke_width=3.6,stroke_linejoin="round",stroke_linecap="round")
    a('<g filter="url(#w)">')
    # the glow, cut in flat rings as a woodblock would, each ring's edge broken by rays
    for R,c,n in((520,"#3a1836",0),(400,"#6b2638",64),(300,"#a8442f",56),(222,"#dc8636",48)):
        if n: a('<path d="%s" fill="%s"/>'%(poly([(640+(R+(16 if i%2 else -10))*math.cos(math.pi*i/n),190+(R+(16 if i%2 else -10))*math.sin(math.pi*i/n)) for i in range(n*2)]),c))
        else: a('<circle cx="640" cy="190" r="%d" fill="%s"/>'%(R,c))
    a('<circle cx="640" cy="184" r="168" fill="#ffdc92"/><circle cx="640" cy="184" r="168" fill="none" stroke="%s" stroke-width="3"/><circle cx="640" cy="184" r="178" fill="none" stroke="%s" stroke-width="1.4"/>'%(ink,ink))
    for i in range(72): t=2*math.pi*i/72; q=(188,206 if i%2 else 226); a(P('M%.1f %.1f L%.1f %.1f'%(640+q[0]*math.cos(t),184+q[0]*math.sin(t),640+q[1]*math.cos(t),184+q[1]*math.sin(t)),stroke=ink,stroke_width=2))
    def herb(x,L_,c,sc,line=None):
        s=P('M%d -10 V%d'%(x,L_),stroke=c,stroke_width=3.4*sc)
        for t in range(24,int(L_),int(17*sc)):
            for z in(-1,1):
                s+=P('M%d %d q%.0f -15 %.0f -5 q-%d 14 %.0f 5 Z'%(x,t,z*15*sc,z*32*sc,0,-z*32*sc),fill=c)
                if line: s+=P('M%d %d l%.0f -4'%(x,t,z*25*sc),stroke=line,stroke_width=1.2)
        return s
    for x,l in((190,150),(330,96),(905,110),(1010,170)): a(herb(x,l,"#4a1c34",1.1))
    for x,l in((70,250),(262,190),(1090,140),(1215,270)): a(herb(x,l,ink,1.6,"#7a3440"))
    for x,y in((130,300),(390,40),(420,330),(860,60),(1140,210),(960,240),(30,330),(1160,60)): a('<path transform="translate(%d %d) scale(%.2f)" d="M0 -14 L3 -3 L14 0 L3 3 L0 14 L-3 3 L-14 0 L-3 -3 Z" fill="%s"/>'%(x,y,r.uniform(.5,.95),rim))
    # she: lit from behind and from the left, the rest cut in shadow
    def lit(d,col,dark,cid,shade,w=3.6): a(P(d,fill=col,**dict(L,stroke_width=w))); a('<g clip-path="url(#%s)">%s</g>'%(cid,shade(dark)))
    a(P(BUN,fill="#6e2f1e",**L)); a('<g clip-path="url(#cbu)"><path d="M640 10 C690 20 700 70 670 100 L720 100 L720 0 Z" fill="%s"/>'%"#2a1220"+''.join(P('M%d 12 C%d 40 %d 70 640 96'%(590+i*10,586+i*11,600+i*8),stroke=ink,stroke_width=1.8,fill="none") for i in range(11))+'</g>'); a(P("M560 40 L724 66",stroke=ink,stroke_width=6,stroke_linecap="round")); a(P("M560 40 L724 66",stroke=rim,stroke_width=2,stroke_linecap="round")); a('<circle cx="556" cy="39" r="8" fill="%s" stroke="%s" stroke-width="3"/>'%(red,ink))
    a(P(BODY,fill="#3f5a38",**L)); a('<g clip-path="url(#cb)"><path d="M600 340 C640 400 640 460 630 530 L880 530 L880 360 Z" fill="#1c2a24"/><path d="M590 340 C628 400 626 460 612 530 L640 530 L650 350 Z" fill="url(#h1)"/><path d="M400 530 L440 400 L520 380 L480 530 Z" fill="url(#h1)" opacity=".8"/></g>')
    a(P("M694 348 C742 364 806 374 836 412",fill="none",stroke=rim,stroke_width=2.6))
    a(P(NECK,fill=flesh,**L)); a('<g clip-path="url(#cn)"><path d="M600 290 C612 336 640 346 640 360 L700 360 L700 280 Z" fill="%s"/><path d="M596 292 C604 340 622 346 630 360 L650 356 L640 310 Z" fill="url(#h5)"/></g>'%dusk)
    a(P(COLL,fill=pap,**L)); a('<g clip-path="url(#cc)"><path d="M640 340 L730 340 L730 420 L640 420 Z" fill="#8a6a70"/><path d="M640 372 L700 352 L730 420 L640 420Z" fill="url(#h1)"/></g>'); a('<ellipse cx="640" cy="382" rx="11" ry="14" fill="%s" stroke="%s" stroke-width="3"/><circle cx="636" cy="377" r="2.6" fill="%s"/>'%(red,ink,pap))
    a(P(FACE,fill=flesh,**L)); a('<g clip-path="url(#cf)"><path d="M730 90 L668 118 C658 150 658 168 660 190 C664 214 668 232 662 244 C656 252 664 262 662 276 C660 292 650 306 640 326 L770 330 Z" fill="%s"/><path d="M668 118 C648 150 646 168 650 190 C652 214 656 232 650 244 C640 256 650 262 646 276 C642 292 632 306 616 322 L642 326 C652 306 662 292 664 276 C666 262 658 252 664 244 C670 232 666 214 662 190 C660 168 660 150 672 118 Z" fill="url(#h1)"/><path d="M556 236 C566 262 582 288 606 308 L556 320 Z" fill="url(#h1)" opacity=".85"/><path d="M714 120 C724 160 724 220 690 288 L740 300 L740 110 Z" fill="%s"/><path d="M718 130 C727 170 724 224 694 284" fill="none" stroke="%s" stroke-width="5" opacity=".9"/><ellipse cx="586" cy="240" rx="17" ry="11" fill="%s" opacity=".55"/></g>'%(dusk,"#3c1830",rim,red))
    for s in(-1,1):
        x,e=eye(s); a(P(e,fill=pap if s<0 else "#ffdf9a",**dict(L,stroke_width=2.8))); a('<circle cx="%d" cy="196" r="7" fill="%s"/><circle cx="%d" cy="193" r="1.9" fill="#fff"/>'%(x+1,ink,x-1)); a(P("M%d 190 C%d 178 %d 178 %d 194"%(x-s*21,x-s*8,x+s*12,x+s*24),fill="none",stroke=ink,stroke_width=3.8,stroke_linecap="round")); a('<circle cx="%d" cy="198" r="25" fill="none" stroke="%s" stroke-width="2.4"/>'%(x,ink if s<0 else rim)); 
    a(P("M625 194 C632 188 648 188 655 194",fill="none",stroke=ink,stroke_width=2.4))
    for b in BROW: a(P(b,fill="none",stroke=ink,stroke_width=5.4,stroke_linecap="round"))
    a(P(NOSE,fill="none",**dict(L,stroke_width=3))); a(P(LIP,fill=red)); a(P(MOUTH,fill="none",**dict(L,stroke_width=3)))
    a(P(HAIR,fill="#6e2f1e",**L)); a('<g clip-path="url(#ch)"><path d="M652 70 C700 110 716 160 712 270 L760 270 L760 70 Z" fill="#2a1220"/>'+''.join(P('M640 %d C%d %d %d %d %d 262'%(84+i*4,640+s*(50-i*2),94+i*6,640+s*(98-i*4),130+i*7,640+s*(96-i*4)),fill="none",stroke=ink if s<0 else "#8a4a30",stroke_width=1.7) for s in(-1,1) for i in range(9))+'</g>'); a(P("M664 86 C716 98 738 134 738 184 C738 212 732 236 727 250",fill="none",stroke=rim,stroke_width=2.6))
    a(P(CRACK,fill="none",stroke="#ffb040",stroke_width=12,filter="url(#b4)")); a(P(CRACK,fill="none",stroke=ink,stroke_width=8)); a(P(CRACK,fill="none",stroke="#ffe9a8",stroke_width=3.4))
    # table
    a('<path d="M-10 402 H1290 V730 H-10 Z" fill="#6e2030" stroke="%s" stroke-width="5"/><rect y="402" width="1280" height="320" fill="url(#tl)"/><path d="M-10 402 H1290 V428 H-10 Z" fill="#2a1430" stroke="%s" stroke-width="3"/>'%(ink,ink))
    for i in range(33): a('<path d="M%d 427 L%d 406 L%d 427 Z" fill="%s"/>'%(i*40-10,i*40+10,i*40+30,och if abs(i-16)<9 else "#a8642c"))
    a('<path d="M-10 402 H1290 V730 H-10 Z M640 440 C1000 440 1190 520 1190 600 C1190 680 1000 740 640 740 C280 740 90 680 90 600 C90 520 280 440 640 440 Z" fill-rule="evenodd" fill="url(#h1)" opacity=".75"/><path d="M-10 402 H200 C90 470 40 600 120 730 H-10 Z M1290 402 H1080 C1190 470 1240 600 1160 730 H1290 Z" fill="url(#h2)" opacity=".75"/>')
    a(P(sun(640,566,206,310),fill="none",stroke=och,stroke_width=3)); a('<ellipse cx="640" cy="566" rx="196" ry="66" fill="none" stroke="%s" stroke-width="3"/><ellipse cx="640" cy="566" rx="330" ry="113" fill="none" stroke="%s" stroke-width="2"/>'%(och,och))
    # minitel
    a('<ellipse cx="1058" cy="320" rx="150" ry="110" fill="%s" opacity=".30" filter="url(#b1)"/>'%gl)
    for p in roots(5,1058,440,11,130): a(P(curve(p),fill="none",stroke=ink,stroke_width=16,stroke_linecap="round")); a(P(curve(p),fill="none",stroke="#2c4a3c",stroke_width=9,stroke_linecap="round")); a(P(curve(p),fill="none",stroke=gl,stroke_width=1.8,stroke_linecap="round"))
    a(P(KEYB,fill="#2c4a3c",**L)); a(P(MINI,fill="#2c4a3c",**dict(L,stroke_width=4.4))); a('<path d="M960 300 L984 256 L980 380 L966 376 Z M1132 250 L1160 246 L1150 380 L1126 382 Z" fill="url(#h1)"/>'); a(P(SCR,fill="#0b2a24",stroke=ink,stroke_width=6)); a(P(SCR,fill="none",stroke=gl,stroke_width=2))
    for i in range(6): a('<rect x="998" y="%d" width="%d" height="5" fill="#b4ffdc"/>'%(272+i*12,(120,84,104,60,96,30)[i]))
    for j in range(3):
        for i in range(10): a('<circle cx="%.0f" cy="%d" r="5.6" fill="%s" stroke="%s" stroke-width="2.2"/>'%(962-j*7+i*(20+j*1.6),408+j*13,gl if (i*3+j)%7==0 else "#b8c49a",ink))
    for x,y,h in((986,236,26),(1006,234,40),(1030,236,20),(1144,240,30)): a(P('M%d %d C%d %d %d %d %d %d'%(x,y,x-4,y-h/2,x+3,y-h*.7,x,y-h),fill="none",stroke=ink,stroke_width=6)); a('<path d="M%d %d C%d %d %d %d %d %d Z" fill="%s" stroke="%s" stroke-width="3"/>'%(x-15,y-h+3,x-12,y-h-17,x+12,y-h-17,x+15,y-h+3,gl,ink))
    # candle
    a('<circle cx="250" cy="330" r="62" fill="#ffb04a" opacity=".5" filter="url(#b1)"/><g transform="translate(-63 0)"><path d="M300 360 H326 V432 H300 Z" fill="%s" stroke="%s" stroke-width="3.4"/><path d="M314 362 H326 V432 H314 Z" fill="url(#h1)"/><path d="M282 432 H344 L334 450 H292 Z" fill="%s" stroke="%s" stroke-width="3.4"/><path d="M313 356 C296 340 306 322 313 300 C322 322 332 340 313 356 Z" fill="#fff0b8" stroke="%s" stroke-width="3"/></g>'%(pap,ink,och,ink,ink))
    C={"feu":red,"eau":blue,"terre":grn,"air":och}; C2={"feu":"#6e1a22","eau":"#1a3058","terre":"#2c4426","air":"#8a5420"}
    for i,(k,t1,t2,c,v) in enumerate(CARDS):
        x=434+i*137; y=500-(16 if i==1 else 0); g=C[k]
        a('<g transform="translate(%d %d)">'%(x,y)); 
        if i==1: a('<path d="M-66 -54 H66 V128 H-66 Z" fill="%s"/>'%rim)
        a('<path d="M-60 -48 H60 V122 H-60 Z" fill="%s" stroke="%s" stroke-width="4.4"/><path d="M-54 -20 H54 V74 H-54 Z" fill="%s" stroke="%s" stroke-width="3"/>'%(pap,ink,C2[k],ink))
        a('<clipPath id="kk%d"><rect x="-53" y="-19" width="106" height="92"/></clipPath><g clip-path="url(#kk%d)"><path d="%s" fill="%s"/><circle cx="0" cy="28" r="34" fill="%s"/><circle cx="0" cy="28" r="34" fill="#fff" opacity=".22"/></g><g transform="translate(0 28) scale(1.1)">%s</g>'%(i,i,poly([((52 if q%2 else 82)*math.cos(math.pi*q/14),28+(52 if q%2 else 82)*math.sin(math.pi*q/14)) for q in range(28)]),g,g,art(k,(pap,ink)).replace('2.4"','3"'))); a('</g>')
    for cx,s in((262,1),(1016,-1)):
        for d,w in hand(cx,610,s,1.05): a(P(d,fill="none",stroke=ink,stroke_width=w+7.5,stroke_linecap="round"))
        for q,(d,w) in enumerate(hand(cx,610,s,1.05)): a(P(d,fill="none",stroke=dusk if q in(0,5) else flesh,stroke_width=w,stroke_linecap="round")); 
        a(P(hand(cx+s*5,610,s,1.05)[6][0],fill="none",stroke=flesh,stroke_width=60,stroke_linecap="butt"))
        a(P(hand(cx,610,s,1.05)[0][0],fill="none",stroke="url(#h1)",stroke_width=23,stroke_linecap="round")); a('<path d="M%d 616 C%d 650 %d 690 %d 730 H%d C%d 690 %d 650 %d 612 Z" fill="url(#h1)"/>'%(cx-s*48,cx-s*50,cx-s*42,cx-s*40,cx+s*4,cx-s*8,cx-s*18,cx-s*20))
        for f in((-46,-88),(-12,-122),(24,-124),(61,-101),(96,-13)): a('<ellipse cx="%.0f" cy="%.0f" rx="6" ry="8" fill="%s" stroke="%s" stroke-width="2"/>'%(cx+s*f[0]*1.05,610+f[1]*1.05,"#ffe6b8",ink))
        a('<g stroke="%s" stroke-width="2.4" fill="none"><circle cx="%d" cy="636" r="15"/><path d="M%d 612 V660 M%d 636 H%d"/></g><circle cx="%d" cy="636" r="4.6" fill="%s"/>'%(ink,cx+s*2,cx+s*2,cx+s*2-24,cx+s*2+24,cx+s*2,red))
    a('</g>')
    for i,(k,t1,t2,c,v) in enumerate(CARDS):
        x=434+i*137; y=500-(16 if i==1 else 0); a(text(x-47,y-26,c,20,red,"B")); a(text(x+48,y-26,v,19,ink,"B","end")); a('<path transform="translate(%d %d) scale(.45)" d="%s" fill="%s" stroke="%s" stroke-width="3"/>'%(x+(8 if v!="?" else 22),y-32,SIGN[k],C[k] if k!="air" else "none",ink)); a(text(x,y+93,t1,16,ink,"B","middle")); a(text(x,y+110,t2,16,ink,"B","middle"))
    a('<rect width="1280" height="720" filter="url(#pap)" opacity=".30"/>')
    a('<path d="M24 24 H334 V152 H24 Z" fill="#150c1c" stroke="%s" stroke-width="2.4"/><path d="M30 30 H328 V146 H30 Z" fill="none" stroke="%s" stroke-width="1" opacity=".6"/>'%(rim,rim)); a(text(46,64,"Colette Fabre",29,"#fff0cc","F")); a('<rect x="46" y="78" width="264" height="9" fill="#3a2036"/><rect x="46" y="78" width="96" height="9" fill="%s"/>'%och); a(text(46,110,"12 / 35",17,"#fff","B")); a(text(310,110,"Lecture 2 / 8",16,"#e6d2b0","A","end")); a(text(46,134,"Le feu ne restaure rien à sa table.",17,"#f8e8cc"))
    a('<path d="M1100 640 H1260 V692 H1100 Z" fill="%s" stroke="%s" stroke-width="4"/><path d="M1106 646 H1254 V686 H1106 Z" fill="none" stroke="%s" stroke-width="1.4"/>'%(och,ink,ink)); a(text(1180,675,"LIRE",25,ink,"F","middle",'letter-spacing="3"'))
    return ''.join(o)
for n,f in(("d",DD),):
    open(sys.argv[1]+"/"+n+".html","w").write('<!doctype html><meta charset="utf8"><body style="margin:0;background:#000"><svg xmlns="http://www.w3.org/2000/svg" width="1280" height="720" viewBox="0 0 1280 720">%s</svg>'%f())

