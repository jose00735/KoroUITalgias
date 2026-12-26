import sys,struct,ctypes,zlib,os,json,collections,re
sys.path.insert(0,sys.argv[1]); from carlib import Car
L=ctypes.CDLL(sys.argv[1]+"/lzfse/liblzfse.so").lzfse_decode_buffer; L.restype=ctypes.c_size_t
L.argtypes=[ctypes.c_void_p,ctypes.c_size_t,ctypes.c_char_p,ctypes.c_size_t,ctypes.c_void_p]
def lz(b,n): o=ctypes.create_string_buffer(n+64); r=L(o,n+64,b,len(b),None); return o.raw[:r]
def png(fn,w,h,rgba):
    ch=lambda t,d:struct.pack(">I",len(d))+t+d+struct.pack(">I",zlib.crc32(t+d))
    raw=b"".join(b"\0"+rgba[4*w*y:4*w*(y+1)] for y in range(h))
    open(fn,"wb").write(b"\x89PNG\r\n\x1a\n"+ch(b"IHDR",struct.pack(">IIBBBBB",w,h,8,6,0,0,0))+ch(b"IDAT",zlib.compress(raw))+ch(b"IEND",b""))
def pixels(r):
    w,h=r["w"],r["h"]; b=r["body"]; bpp=4 if r["pf"]==b"ARGB" else 2
    ver,comp,ln=struct.unpack("<III",b[4:16]); p=b[16:16+ln] if not ver&1 or b[16:20]!=b"KCBC" else None
    row=struct.unpack("<I",r["tlv"][1007])[0]
    def dec(p,rows):
        if comp==0: return p
        if comp==4: return lz(p,row*rows)
        if comp==1:
            _,ww,hh=struct.unpack("<III",p[:12]); pb=bpp; out=b""
            for y in range(hh):
                o,=struct.unpack("<I",p[12+4*y:16+4*y]); line=b""
                while len(line)<ww*pb:
                    c,=struct.unpack("<I",p[o:o+4]); o+=4; n=c&0x7fffffff
                    if not n: raise ValueError("zero run")
                    if c>>31: line+=p[o:o+pb]*n; o+=pb
                    else: line+=p[o:o+pb*n]; o+=pb*n
                out+=line.ljust(row,b"\0")
            return out
        raise ValueError("codec %d"%comp)
    if p is None:
        d=b"";q=16
        while b[q:q+4]==b"KCBC":
            _,_,rows,l=struct.unpack("<4I",b[q+4:q+20]); d+=dec(b[q+20:q+20+l],rows); q+=20+l
    else: d=dec(p,h)
    if len(d)<row*(h-1)+w*bpp: raise ValueError("short %d<%d"%(len(d),row*h))
    out=bytearray()
    for y in range(h):
        for x in range(w):
            i=y*row+x*bpp
            if bpp==4: B,G,R,A=d[i:i+4]
            else: B=G=R=d[i]; A=d[i+1]
            if 0<A<255: R,G,B=(min(255,(c*255+A//2)//A) for c in(R,G,B))
            out+=bytes((R,G,B,A))
    return bytes(out)
out=sys.argv[3]; os.makedirs(out,exist_ok=True); c=Car(sys.argv[2]); R=list(c.rends()); by={tuple(sorted(r["key"].items())):r for r in R}
cache={}; err=collections.Counter(); man=[]
def get(r):
    k=id(r)
    if k not in cache: cache[k]=pixels(r)
    return cache[k]
sh,ns=int(sys.argv[4]),int(sys.argv[5])
for i,r in enumerate(R):
    if i%ns!=sh or r["lay"] in(6,7,9,1000,1004,1005) or not r["w"]: continue
    try:
        if r["lay"]==1003:
            t=r["tlv"][1010]; x,y,w,h=struct.unpack("<4I",t[8:24]); lay,n=struct.unpack("<HI",t[24:30])
            q=struct.unpack("<%dH"%(n//2),t[30:30+n]); kv=dict(zip(q[::2],q[1::2])); kk={a:kv.get(a,0) for a in c.tok}
            A=by[tuple(sorted(kk.items()))]; px=get(A); y0=A["h"]-y-h
            data=b"".join(px[4*(A["w"]*(y0+j)+x):4*(A["w"]*(y0+j)+x+w)] for j in range(h))
            r["w"],r["h"]=w,h
        else: data=get(r)
    except Exception as e: err[type(e).__name__+": "+str(e)[:60]]+=1; continue
    k=r["key"]; base=re.sub(r"[^\w-]","_",re.sub(r"(@2x)?\.(psd|pdf|png)$","",r["name"]))
    s="_".join("%s%d"%(n,k.get(t,0)) for n,t in(("v",6),("st",10),("ps",14),("d",8),("l",11),("pv",18),("pst",19),("id",17)) if k.get(t,0))
    fn="%s__%s@%dx.png"%(base,s or "0",r["sc"]//100)
    png(out+"/"+fn,r["w"],r["h"],data)
    sl=r["tlv"].get(1001); n=struct.unpack("<I",sl[:4])[0] if sl else 0
    man.append(dict(file=fn,w=r["w"],h=r["h"],layout=r["lay"],key=k,slices=[struct.unpack("<4I",sl[4+16*i:20+16*i]) for i in range(n)],edge=struct.unpack("<%dI"%(len(r["tlv"].get(1003,b""))//4),r["tlv"].get(1003,b""))))
json.dump(man,open(out+"/manifest%d.json"%sh,"w"))
print(len(man),"written",len({m["file"] for m in man}),"unique",err)
