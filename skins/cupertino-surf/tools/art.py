"""Small raster + SVG helpers (standard library only)."""
import struct,zlib,base64,math
# ---- The dark version: the same drawings with their grays moved to the dark end, so light still comes from above
DARK=False
def _line(v,*p):
    for (a,x),(b,y) in zip(p,p[1:]):
        if v<=b: return x+(y-x)*(v-a)/(b-a)
    return p[-1][1]
CURVES=dict(surface=((100,20),(255,63)),button=((100,34),(200,74),(236,92),(255,112)),field=((0,0),(100,70),(125,84),(240,38),(255,30)))
def tone(r,g,b,kind="surface"):
    """One colour of the light theme -> its dark counterpart"""
    hi,lo=max(r,g,b),min(r,g,b); lum=.3*r+.59*g+.11*b
    if hi-lo<28: return (_line(lum,*CURVES[kind]),)*3 if lum>=100 or kind=="field" else (r,g,b)
    return (r*.36,g*.56,b*.86) if lum>160 else (r,g,b)      # pale Aqua -> deep Aqua
def ink(r,g,b):
    """Writing and glyphs: dark becomes light, blue links become brighter"""
    if max(r,g,b)-min(r,g,b)<40:
        v=.3*r+.59*g+.11*b; return (232-(v-38)*.62,)*3 if v<215 else (r,g,b)
    return tuple(c+(255-c)*.5 for c in(r,g,b)) if .3*r+.59*g+.11*b<140 else (r,g,b)
def hexmap(f,c):
    c=c[1:]; c="".join(x*2 for x in c) if len(c)==3 else c
    return "#%02x%02x%02x"%tuple(max(0,min(255,round(v))) for v in f(*(int(c[i:i+2],16) for i in(0,2,4))))+c[6:]
def darken(im,kind):
    if not DARK or kind=="keep": return im
    o=Img(im.w,im.h,im.px); p=o.px; memo={}
    for i in range(0,len(p),4):
        if not p[i+3]: continue
        k=bytes(p[i:i+4])
        if k not in memo:
            r,g,b,a=k
            if kind=="flip": c=(255-r,255-g,255-b,min(255,int(a*1.15)))
            elif kind=="mark" and a>200 and .3*r+.59*g+.11*b<70: c=(255,255,255,a)     # the tick itself
            else: c=(*tone(r,g,b,"button" if kind=="mark" else kind),a)
            memo[k]=bytes(max(0,min(255,round(v))) for v in c)
        p[i:i+4]=memo[k]
    return o
class Img:
    def __init__(s,w,h,px=None): s.w,s.h=w,h; s.px=bytearray(px or 4*w*h)
    @staticmethod
    def load(fn):
        d=open(fn,"rb").read(); p=8; idat=b""
        while p<len(d):
            l,=struct.unpack(">I",d[p:p+4]); t=d[p+4:p+8]; c=d[p+8:p+8+l]; p+=12+l
            if t==b"IHDR": w,h,bd,ct,_,_,_=struct.unpack(">IIBBBBB",c); assert (bd,ct)==(8,6),fn
            if t==b"IDAT": idat+=c
        raw=zlib.decompress(idat); out=bytearray()
        for y in range(h):
            assert raw[y*(4*w+1)]==0,"only unfiltered PNGs from car_extract"; out+=raw[y*(4*w+1)+1:(y+1)*(4*w+1)]
        return Img(w,h,out)
    def png(s):
        ch=lambda t,d:struct.pack(">I",len(d))+t+d+struct.pack(">I",zlib.crc32(t+d))
        raw=b"".join(b"\0"+bytes(s.px[4*s.w*y:4*s.w*(y+1)]) for y in range(s.h))
        return b"\x89PNG\r\n\x1a\n"+ch(b"IHDR",struct.pack(">IIBBBBB",s.w,s.h,8,6,0,0,0))+ch(b"IDAT",zlib.compress(raw,9))+ch(b"IEND",b"")
    def crop(s,x,y,w,h):
        assert 0<=x and 0<=y and x+w<=s.w and y+h<=s.h and w>0 and h>0,(x,y,w,h,s.w,s.h)
        return Img(w,h,b"".join(s.px[4*((y+j)*s.w+x):4*((y+j)*s.w+x+w)] for j in range(h)))
    def trim(s):
        r=[y for y in range(s.h) if any(s.px[4*s.w*y+3:4*s.w*(y+1):4])]; c=[x for x in range(s.w) if any(s.px[4*x+3::4*s.w])]
        return s.crop(c[0],r[0],c[-1]-c[0]+1,r[-1]-r[0]+1)
    def fade(s,a): i=Img(s.w,s.h,s.px); i.px[3::4]=bytes(int(v*a) for v in i.px[3::4]); return i
def paint(w,h,*layers,kind="surface"):
    """Composite layers f(x,y)->(r,g,b,a 0..1), sampled at pixel centres."""
    o=Img(w,h)
    for y in range(h):
        for x in range(w):
            R=G=B=A=0.
            for f in layers:
                r,g,b,a=f(x+.5,y+.5)
                if a>0: n=a+A*(1-a); R,G,B=((c*a+C*A*(1-a))/n for c,C in((r,R),(g,G),(b,B))); A=n
            i=4*(y*w+x); o.px[i:i+4]=bytes(max(0,min(255,round(v))) for v in(R,G,B,A*255))
    return darken(o,kind)
def mix(a,b,t): t=max(0,min(1,t)); return tuple(p+(q-p)*t for p,q in zip(a,b))
def sdf(x,y,x0,y0,x1,y1,r):
    if isinstance(r,(int,float)): r=(r,)*4
    k=r[(0 if y<(y0+y1)/2 else 2)+(0 if x<(x0+x1)/2 else 1)]
    dx=abs(x-(x0+x1)/2)-(x1-x0)/2+k; dy=abs(y-(y0+y1)/2)-(y1-y0)/2+k
    return min(max(dx,dy),0)+math.hypot(max(dx,0),max(dy,0))-k
def rr(box,r,top,bot=None,alpha=1.):
    bot=bot or top
    def f(x,y):
        a=max(0,min(1,.5-sdf(x,y,*box,r)))
        return (*mix(top,bot,(y-box[1])/(box[3]-box[1])),a*alpha)
    return f
def ring(box,r,col,alpha,width=1.):
    def f(x,y):
        d=sdf(x,y,*box,r); return (*col,alpha*max(0,min(1,.5-d))*max(0,min(1,d+width+.5)))
    return f
def shadow(box,sigma,alpha,hollow=None,hr=0):
    e=lambda a,b,v:.5*(math.erf((v-a)/(sigma*1.41421))-math.erf((v-b)/(sigma*1.41421)))
    def f(x,y):
        a=alpha*e(box[0],box[2],x)*e(box[1],box[3],y)
        if hollow: a*=max(0,min(1,.5+sdf(x,y,*hollow,hr)))
        return (0,0,0,a)
    return f
class Svg:
    def __init__(s): s.b=[]; s.y=4.; s.ids=set()
    def _id(s,i): assert i not in s.ids,i; s.ids.add(i)
    def at(s,i,im,x,y,k=2):
        s._id(i); s.b.append('<image id="%s" x="%g" y="%g" width="%g" height="%g" preserveAspectRatio="none" xlink:href="data:image/png;base64,%s"/>'%(i,x,y,im.w/k,im.h/k,base64.b64encode(im.png()).decode()))
    def img(s,i,im,k=2): s.at(i,im,4,s.y,k); s.y+=im.h/k+4
    def nine(s,p,im,l,t,r,b,k=2,mid="",skip=()):
        """Slice im (l,t,r,b in image pixels) into p-topleft ... ; the middle is p+mid."""
        X=[(0,l,"left"),(l,im.w-l-r,""),(im.w-r,r,"right")]; Y=[(0,t,"top"),(t,im.h-t-b,""),(im.h-b,b,"bottom")]
        for y,h,ny in Y:
            for x,w,nx in X:
                n=ny+nx
                if w and h and n not in skip: s.at((p+"-"+n if p and n else p+n) if n else p+mid,im.crop(x,y,w,h),4+x/k,s.y+y/k,k)
        s.y+=im.h/k+4
    def hint(s,i,w,h): s._id(i); s.b.append('<rect id="%s" x="300" y="%g" width="%g" height="%g" fill="#f0f"/>'%(i,s.y,w,h)); s.y+=h+2
    def margins(s,p,l,t,r,b,kind="margin"):
        for n,w,h in(("left",l,1),("right",r,1),("top",1,t),("bottom",1,b)): s.hint("%shint-%s-%s"%(p,n,kind),max(w,.01),max(h,.01))
    def path(s,i,w,h,d,fill,op=1):
        fill=hexmap(ink,fill) if DARK else fill; s._id(i); s.b.append('<g id="%s" transform="translate(4 %g)"><rect width="%g" height="%g" fill="#000" fill-opacity="0"/><path d="%s" fill="%s" fill-opacity="%g"/></g>'%(i,s.y,w,h,d,fill,op)); s.y+=h+4
    def save(s,fn): open(fn,"w").write('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="400" height="%g">\n%s\n</svg>\n'%(s.y+4,"\n".join(s.b)))
