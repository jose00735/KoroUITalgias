"""icns_extract.py SRC_DIR OUT_DIR: unpack every .icns into OUT_DIR/<name>/<pixels>.png"""
import sys,struct,zlib,os,re
from concurrent.futures import ProcessPoolExecutor
def png(fn,w,rgba):
    ch=lambda t,d:struct.pack(">I",len(d))+t+d+struct.pack(">I",zlib.crc32(t+d))
    raw=b"".join(b"\0"+rgba[4*w*y:4*w*(y+1)] for y in range(w))
    open(fn,"wb").write(b"\x89PNG\r\n\x1a\n"+ch(b"IHDR",struct.pack(">IIBBBBB",w,w,8,6,0,0,0))+ch(b"IDAT",zlib.compress(raw))+ch(b"IEND",b""))
def unrle(d,n):
    o=bytearray();i=0
    while i<len(d) and len(o)<n:
        c=d[i];i+=1
        if c&128: o+=d[i:i+1]*(c-125);i+=1
        else: o+=d[i:i+c+1];i+=c+1
    return bytes(o[:n])
RGB={b"is32":(16,b"s8mk"),b"il32":(32,b"l8mk"),b"ih32":(48,b"h8mk"),b"it32":(128,b"t8mk")}
def one(a):
    src,out=a; d=open(src,"rb").read(); name=re.sub(r"[^\w+#-]+","_",os.path.relpath(src,sys.argv[1])[:-5])
    if d[:4]!=b"icns": return name,"not icns",[]
    p=8;ch={}
    while p+8<=len(d):
        t=d[p:p+4];l,=struct.unpack(">I",d[p+4:p+8])
        if l<8: break
        ch[t]=d[p+8:p+l];p+=l
    os.makedirs(out+"/"+name,exist_ok=True);got={};other=[]
    for t,b in ch.items():
        if b[:4]==b"\x89PNG":
            w,=struct.unpack(">I",b[16:20]);open("%s/%s/%d.png"%(out,name,w),"wb").write(b);got[w]=1
        elif b[4:8]==b"jP  " or b[:4]==b"\xff\x4f\xff\x51":
            open("%s/%s/%s.jp2"%(out,name,t.decode()),"wb").write(b);other.append(t.decode()+":jp2")
    for t,(w,m) in RGB.items():
        if t in ch and w not in got:
            b=ch[t][4:] if t==b"it32" and ch[t][:4]==b"\0"*4 else ch[t]; n=w*w
            if len(b)==n*4: px=bytes(b[i+j] for i in range(0,4*n,4) for j in(1,2,3)); R,G,B=px[::3],px[1::3],px[2::3]
            else: x=unrle(b,3*n); R,G,B=x[:n],x[n:2*n],x[2*n:]
            A=ch.get(m,b"\xff"*n)
            if min(map(len,(R,G,B,A)))<n: other.append(t.decode()+":short"); continue
            o=bytearray(4*n);o[0::4]=R[:n];o[1::4]=G[:n];o[2::4]=B[:n];o[3::4]=A[:n];png("%s/%s/%d.png"%(out,name,w),w,bytes(o));got[w]=1
    return name,sorted(got),other
if __name__=="__main__":
    fs=[os.path.join(r,f) for r,_,n in os.walk(sys.argv[1]) if ".git" not in r for f in n if f.endswith(".icns")]
    with ProcessPoolExecutor(6) as ex:
        for n,g,o in ex.map(one,[(f,sys.argv[2]) for f in fs],chunksize=8):
            if not g or o or max(g)<128: print(n,g,o)
    print(len(fs),"icns")
