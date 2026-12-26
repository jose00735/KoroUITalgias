import struct
class Car:
    def __init__(s,fn):
        d=s.d=open(fn,"rb").read(); assert d[:8]==b"BOMStore"
        _,_,io,_,vo,_=struct.unpack(">6I",d[8:32]); n,=struct.unpack(">I",d[io:io+4])
        s.idx=[struct.unpack(">II",d[io+4+8*i:io+12+8*i]) for i in range(n)]
        c,=struct.unpack(">I",d[vo:vo+4]); p=vo+4; s.v={}
        for _ in range(c):
            i,l=struct.unpack(">IB",d[p:p+5]); s.v[d[p+5:p+5+l].decode()]=i; p+=5+l
        k=s.blk(s.v["KEYFORMAT"]); m,=struct.unpack("<I",k[8:12]); s.tok=struct.unpack("<%dI"%m,k[12:12+4*m])
    def blk(s,i): o,l=s.idx[i]; return s.d[o:o+l]
    def tree(s,name):
        ch,=struct.unpack(">I",s.blk(s.v[name])[8:12])
        while True:
            b=s.blk(ch); leaf,cnt,fw,_=struct.unpack(">HHII",b[:12])
            if leaf: break
            ch,=struct.unpack(">I",b[12:16])
        while True:
            for k in range(cnt):
                a,q=struct.unpack(">II",b[12+8*k:20+8*k]); yield s.blk(q),s.blk(a)
            if not fw: break
            b=s.blk(fw); _,cnt,fw,_=struct.unpack(">HHII",b[:12])
    def rends(s):
        for k,r in s.tree("RENDITIONS"):
            key=dict(zip(s.tok,struct.unpack("<%dH"%len(s.tok),k[:2*len(s.tok)])))
            w,h,sc=struct.unpack("<III",r[12:24]); tl,=struct.unpack("<I",r[168:172]); tlv={}; p=184
            while p<184+tl:
                t,l=struct.unpack("<II",r[p:p+8]); tlv[t]=r[p+8:p+8+l]; p+=8+l
            yield dict(key=key,w=w,h=h,sc=sc,pf=r[24:28][::-1],lay=struct.unpack("<H",r[36:38])[0],name=r[40:168].split(b"\0")[0].decode("utf8","replace"),tlv=tlv,body=r[184+tl:])
