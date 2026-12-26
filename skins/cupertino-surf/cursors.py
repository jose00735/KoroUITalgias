"""Pointer theme for build.py: our own drawings on a 32x32 grid, written as Xcursor files."""
import os,struct,subprocess,math,shutil,zlib
from concurrent.futures import ThreadPoolExecutor
SIZES=(24,30,36,40,48,60,72,96)
SH='<filter id="s" x="-30%" y="-30%" width="160%" height="170%"><feDropShadow dx="0" dy="0.9" stdDeviation="0.8" flood-color="#000" flood-opacity="0.4"/></filter>'
def svg(b): return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" width="32" height="32"><defs>%s</defs><g filter="url(#s)">%s</g></svg>'%(SH,b)
def ink(d,extra="",w=2.2): return '<g %s><path d="%s" fill="#fff" stroke="#fff" stroke-width="%g" stroke-linejoin="round"/><path d="%s" fill="#000"/></g>'%(extra,d,w,d)   # black with a white rim
ARROW="M5 3V20.6L9.1 16.8L11.8 23.1L14.7 21.9L12 15.7H17.7Z"
def rects(R,extra=""):
    g="".join('<rect x="%g" y="%g" width="%g" height="%g" rx="%g" transform="rotate(%g %g %g)"/>'%(x,y,w,h,r,a,x+w/2,y+h/2) for x,y,w,h,r,a in R)
    return '<g stroke="#000" stroke-width="2.2" fill="#000">%s</g><g fill="#fff">%s</g>%s'%(g,g,extra)
seg=lambda *L:'<path d="%s" stroke="#000" stroke-width="0.9" stroke-linecap="round" fill="none"/>'%"".join("M%g %gV%g"%l for l in L)
POINT=rects([(11,3.5,3.6,15,1.8,0),(14.4,10.5,3.5,9,1.75,0),(17.7,11.3,3.4,9,1.7,0),(20.8,12.6,3.1,8,1.55,0),(11,15,12.9,9.5,3.6,0),(13,20,9.6,7.5,2,0),(7.2,14.6,3.5,9.5,1.75,-38)],seg((14.5,12.5,17),(17.8,13,17),(20.9,14,17)))
OPEN=rects([(10.2,6,3.3,14,1.65,-6),(13.6,4.2,3.4,15,1.7,0),(17.1,5,3.3,14,1.65,4),(20.6,8,3.1,12,1.55,9),(10.4,14.5,12.6,10,4,0),(12.5,20,9.4,7.5,2,0),(6.9,13.2,3.4,10.5,1.7,-36)],seg((13.6,9,15.5),(17,8.5,15.5),(20.4,10,15.5)))
FIST=rects([(9.6,11,3.5,8,1.75,0),(13,10,3.5,8,1.75,0),(16.4,10.3,3.5,8,1.75,0),(19.7,11.5,3.2,8,1.6,0),(8.4,14.5,14.5,9.6,4,0),(12,20,9.8,7.5,2,0)],seg((13,12.5,15.5),(16.4,12.5,15.5),(19.8,13.2,15.5)))
IBEAM="M12.4 5C14 5 15.2 5.4 16 6.2C16.8 5.4 18 5 19.6 5V6.3C17.8 6.3 16.7 7 16.7 8.6V15H18V16.2H16.7V23.4C16.7 25 17.8 25.7 19.6 25.7V27C18 27 16.8 26.6 16 25.8C15.2 26.6 14 27 12.4 27V25.7C14.2 25.7 15.3 25 15.3 23.4V16.2H14V15H15.3V8.6C15.3 7 14.2 6.3 12.4 6.3Z"
DBL="M16 4L20.6 9.4H17.2V22.6H20.6L16 28L11.4 22.6H14.8V9.4H11.4Z"              # double arrow
SPLIT="M16 3.6L20 8.6H17.1V13.2H14.9V8.6H12ZM16 28.4L20 23.4H17.1V18.8H14.9V23.4H12ZM7 14.6H25V17.4H7Z"  # up and down with a bar
ONE="M16 5L21 11H17.4V24H14.6V11H11Z"
CROSS="M15.4 6H16.6V15.4H26V16.6H16.6V26H15.4V16.6H6V15.4H15.4Z"
MOVE="M16 3L20 7.6H17.1V14.9H24.4V12L29 16L24.4 20V17.1H17.1V24.4H20L16 29L12 24.4H14.9V17.1H7.6V20L3 16L7.6 12V14.9H14.9V7.6H12Z"
def badge(kind,x=21,y=21):
    if kind=="copy": c,g="#33b233",'<path d="M%g %gh8M%g %gv8" stroke="#fff" stroke-width="2" stroke-linecap="round"/>'%(x-4,y,x,y-4)
    elif kind=="no": return '<circle cx="%g" cy="%g" r="5.2" fill="#fff" stroke="#fff" stroke-width="3.8"/><circle cx="%g" cy="%g" r="5.2" fill="none" stroke="#c22" stroke-width="2.2"/><path d="M%g %gl7 7" stroke="#c22" stroke-width="2.2"/>'%(x,y,x,y,x-3.5,y-3.5)
    elif kind=="link": return ink("M17 27C17 21.5 19.5 19.4 23 19.4V16.8L28.6 21L23 25.2V22.6C20.5 22.6 18.6 23.6 17 27Z",w=1.8)
    elif kind=="menu": return '<rect x="17" y="17" width="10" height="11" rx="1" fill="#fff" stroke="#000"/><path d="M19 20h6M19 22.5h6M19 25h6" stroke="#000"/>'
    elif kind=="help": return '<circle cx="%g" cy="%g" r="6.2" fill="#2a6fd6" stroke="#fff" stroke-width="1.4"/><path d="M%g %gc0-3.4 4.6-3.2 4.6-.4c0 1.8-2.3 1.7-2.3 3.4" fill="none" stroke="#fff" stroke-width="1.6"/><circle cx="%g" cy="%g" r="1" fill="#fff"/>'%(x,y,x-2.3,y-1,x,y+3.6)
    return '<circle cx="%g" cy="%g" r="6" fill="%s" stroke="#fff" stroke-width="1.4"/>%s'%(x,y,c,g)
def ball(t,cx=16,cy=16,r=9.5):
    """The spinning beach ball: six curved colour petals under a glossy dome"""
    o=""; n=6; C=("#f6c51c","#f0861c","#e0322c","#a03cb4","#2f6fd8","#3fae3a"); k=6
    for i in range(n):
        a0=2*math.pi*i/n+t; pts=[]
        for e in(0,1):
            arc=[(cx+r*j/k*math.cos(a0+e*2*math.pi/n+.9*j/k),cy+r*j/k*math.sin(a0+e*2*math.pi/n+.9*j/k)) for j in range(k+1)]; pts.append(arc)
        A,B=pts; o+='<path d="M%s A%g %g 0 0 1 %.2f %.2f L%s Z" fill="%s" stroke="%s" stroke-width="0.25"/>'%(" L".join("%.2f %.2f"%p for p in A),r,r,*B[-1]," L".join("%.2f %.2f"%p for p in B[::-1]),C[i],C[i])
    g='<radialGradient id="g" cx="0.5" cy="0.5" r="0.5"><stop offset="0.6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.42"/></radialGradient><linearGradient id="h" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.85"/><stop offset="1" stop-color="#fff" stop-opacity="0.05"/></linearGradient>'
    return '<defs>%s</defs>%s<circle cx="%g" cy="%g" r="%g" fill="url(#g)"/><ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="url(#h)"/>'%(g,o,cx,cy,r,cx,cy-r*.42,r*.68,r*.46)
rot=lambda a:'transform="rotate(%g 16 16)"'%a
F=24; arrow=ink(ARROW)
C={ # name: (frames, hot x, hot y, aliases)
"default":([arrow],5,3,"left_ptr arrow top_left_arrow wayland-cursor 4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f"),
"pointer":([POINT],12.8,3.5,"hand hand1 hand2 pointing_hand 9d800788f1b08800ae810202380a0822 e29285e634086352946a0e7090d73106"),
"text":([ink(IBEAM,w=1.7)],16,16,"xterm ibeam"),"vertical-text":([ink(IBEAM,rot(90),1.7)],16,16,""),
"openhand":([OPEN],16,14,"grab hand_open 5aca4d189052212118709018842178c0"),"closedhand":([FIST],16,15,"grabbing dnd-none dnd-move hand_closed 208530c400c041818281048008011002"),
"wait":([ball(2*math.pi*i/F) for i in range(F)],16,16,"watch"),"progress":([arrow+ball(2*math.pi*i/F,22.5,22,6.2) for i in range(F)],5,3,"left_ptr_watch half-busy 00000000000000020006000e7e9ffc3f 08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599"),
"ns-resize":([ink(DBL)],16,16,"00008160000006810000408080010102 size_ver sb_v_double_arrow v_double_arrow double_arrow n-resize s-resize top_side bottom_side size-ver"),"ew-resize":([ink(DBL,rot(90))],16,16,"size_hor sb_h_double_arrow h_double_arrow e-resize w-resize left_side right_side size-hor"),
"nwse-resize":([ink(DBL,rot(-45))],16,16,"size_fdiag bd_double_arrow nw-resize se-resize top_left_corner bottom_right_corner size-fdiag"),"nesw-resize":([ink(DBL,rot(45))],16,16,"size_bdiag fd_double_arrow ne-resize sw-resize top_right_corner bottom_left_corner size-bdiag"),
"row-resize":([ink(SPLIT)],16,16,"split_v"),"col-resize":([ink(SPLIT,rot(90))],16,16,"split_h fcf21c00b30f7e3f83fe0dfd12e71cff"),
"crosshair":([ink(CROSS,w=1.6)],16,16,"cross tcross cross_reverse diamond_cross cell plus"),"move":([ink(MOVE)],16,16,"fleur size_all all-scroll size-all"),
"copy":([arrow+badge("copy")],5,3,"dnd-copy 1081e37283d90000800003c07f3ef6bf 6407b0e94181790501fd1e167b474872 b66166c04f8c3109214a4fbd64a50fc8"),"alias":([arrow+badge("link")],5,3,"dnd-link link 3085a0e285430894940527032f8b26df 640fb0e74195791501fd1ed57b41487f a2a266d0498c3104214a47bd64ab0fc8"),
"not-allowed":([arrow+badge("no")],5,3,"forbidden no-drop dnd-no-drop circle crossed_circle 03b6e0fcb3499374a867c041f52298f0"),"context-menu":([arrow+badge("menu")],5,3,""),"help":([arrow+badge("help")],5,3,"whats_this question_arrow left_ptr_help 5c6cd98b3f3ebcb1f9c7f1c204630408 d9ce0ab605698f320427677b458ad60b"),
"zoom-in":([ink("M13 5A8 8 0 1 0 13 21A8 8 0 1 0 13 5ZM13 7A6 6 0 1 1 13 19A6 6 0 1 1 13 7ZM12.2 9.6H13.8V12.2H16.4V13.8H13.8V16.4H12.2V13.8H9.6V12.2H12.2ZM18.6 20.2L20.2 18.6L27 25.4L25.4 27Z",w=1.6)],13,13,""),"zoom-out":([ink("M13 5A8 8 0 1 0 13 21A8 8 0 1 0 13 5ZM13 7A6 6 0 1 1 13 19A6 6 0 1 1 13 7ZM9.6 12.2H16.4V13.8H9.6ZM18.6 20.2L20.2 18.6L27 25.4L25.4 27Z",w=1.6)],13,13,""),
"up-arrow":([ink(ONE)],16,5,"sb_up_arrow center_ptr"),"down-arrow":([ink(ONE,rot(180))],16,27,"sb_down_arrow"),"left-arrow":([ink(ONE,rot(-90))],5,16,"sb_left_arrow"),"right-arrow":([ink(ONE,rot(90))],27,16,"sb_right_arrow"),
"pencil":([ink("M6 26L7.6 20.6L21 7.2L24.8 11L11.4 24.4Z")],6,26,"draft"),"color-picker":([ink("M6 26L7.4 21.6L17 12L15.6 10.6L17.4 8.8L19 10.4L22 7.4C24 5.4 26.6 8 24.6 10L21.6 13L23.2 14.6L21.4 16.4L20 15L10.4 24.6Z")],6,26,"dotbox"),"pirate":([ink("M7 9L9 7L16 14L23 7L25 9L18 16L25 23L23 25L16 18L9 25L7 23L14 16Z")],16,16,"x-cursor X_cursor kill"),
"right_ptr":(['<g transform="translate(32 0) scale(-1 1)">%s</g>'%arrow],27,3,"draft_large draft_small")}
def pixels(png):
    d=png; p=8; idat=b""
    while p<len(d):
        l,=struct.unpack(">I",d[p:p+4]); t=d[p+4:p+8]; c=d[p+8:p+8+l]; p+=12+l
        if t==b"IHDR": w,h,bd,ct=struct.unpack(">IIBB",c[:10]); assert (bd,ct)==(8,6)
        if t==b"IDAT": idat+=c
    raw=zlib.decompress(idat); prev=bytearray(4*w); out=bytearray(); q=4*w
    for y in range(h):
        f=raw[y*(q+1)]; r=bytearray(raw[y*(q+1)+1:(y+1)*(q+1)])
        for i in range(q):
            a=r[i-4] if i>3 else 0; b=prev[i]; c=prev[i-4] if i>3 else 0
            if f==1: v=a
            elif f==2: v=b
            elif f==3: v=(a+b)//2
            elif f==4: e=a+b-c; pa,pb,pc=abs(e-a),abs(e-b),abs(e-c); v=a if pa<=pb and pa<=pc else b if pb<=pc else c
            else: v=0
            r[i]=(r[i]+v)&255
        out+=r; prev=r
    o=bytearray(len(out))
    for i in range(0,len(out),4): R,G,B,A=out[i:i+4]; o[i:i+4]=bytes((B*A//255,G*A//255,R*A//255,A))
    return w,h,bytes(o)
def one(job): s,px=job; return pixels(subprocess.run(["rsvg-convert","-w",str(px),"-h",str(px)],input=s.encode(),stdout=subprocess.PIPE,check=True).stdout)
def cursors():
    import build as b
    d=b.mk("icons/%sPointer/cursors"%b.ID); px=lambda z:round(z*32/24); jobs=[(svg(f),px(z)) for fr,_,_,_ in C.values() for z in SIZES for f in fr]
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(12) as ex: R=iter(list(ex.map(one,jobs,chunksize=8)))
    for n,(fr,hx,hy,al) in C.items():
        im=[(z,)+next(R) for z in SIZES for _ in fr]; k=len(im); pos=16+12*k; toc=b""; body=b""
        for z,w,h,p in im:
            toc+=struct.pack("<III",0xfffd0002,z,pos+len(body)); body+=struct.pack("<9I",36,0xfffd0002,z,1,w,h,int(hx*w/32),int(hy*h/32),45 if len(fr)>1 else 0)+p
        open(d+"/"+n,"wb").write(b"Xcur"+struct.pack("<III",16,0x10000,k)+toc+body)
        for a in al.split():
            if not os.path.lexists(d+"/"+a): os.symlink(n,d+"/"+a)
    b.wr("icons/%sPointer/index.theme"%b.ID,"[Icon Theme]\nName=%s Pointer\nComment=Black arrow, beach ball\nInherits=breeze_cursors\n"%b.NAME); b.wr("icons/%sPointer/cursor.theme"%b.ID,"[Icon Theme]\nInherits=%sPointer\n"%b.ID)
