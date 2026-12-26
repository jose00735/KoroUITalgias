"""System Preferences icons, drawn as SVG (64x64). Names: cupertino-<key>."""
import os,re
_n=[0]
def G(*stops,x2=0,y2=1,r=False):
    """gradient -> (definition, url)"""
    _n[0]+=1; i="g%d"%_n[0]; st="".join('<stop offset="%g" stop-color="%s"%s/>'%(k/(len(stops)-1),c[:7],' stop-opacity="%.2f"'%(int(c[7:],16)/255) if len(c)>7 else "") for k,c in enumerate(stops))
    d='<radialGradient id="%s" cx=".4" cy=".3" r=".75">%s</radialGradient>'%(i,st) if r else '<linearGradient id="%s" x1="0" y1="0" x2="%g" y2="%g">%s</linearGradient>'%(i,x2,y2,st)
    D.append(d); return "url(#%s)"%i
D=[]
def rect(x,y,w,h,r=0,f="#000",s="none",sw=1,o=1): return '<rect x="%g" y="%g" width="%g" height="%g" rx="%g" fill="%s" stroke="%s" stroke-width="%g" opacity="%g"/>'%(x,y,w,h,r,f,s,sw,o)
def circ(x,y,r,f="#000",s="none",sw=1,o=1): return '<circle cx="%g" cy="%g" r="%g" fill="%s" stroke="%s" stroke-width="%g" opacity="%g"/>'%(x,y,r,f,s,sw,o)
def ell(x,y,a,b,f,o=1): return '<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s" opacity="%g"/>'%(x,y,a,b,f,o)
def path(d,f="none",s="none",sw=1,o=1): return '<path d="%s" fill="%s" stroke="%s" stroke-width="%g" stroke-linecap="round" stroke-linejoin="round" opacity="%g"/>'%(d,f,s,sw,o)
def text(t,x,y,z,f="#222",w="bold",a="middle"): return '<text x="%g" y="%g" font-size="%g" fill="%s" font-weight="%s" font-family="Inter,Helvetica,sans-serif" text-anchor="%s">%s</text>'%(x,y,z,f,w,a,t)
def rot(a,x,y,*c): return '<g transform="rotate(%g %g %g)">%s</g>'%(a,x,y,"".join(c))
def move(x,y,k,*c): return '<g transform="translate(%g %g) scale(%g)">%s</g>'%(x,y,k,"".join(c))
def shadow(y=59,a=24): return ell(32,y,a,3,"#000",.18)
METAL=("#fdfdfd","#c4c7cb","#8f9398")
def ball(c1,c2,c3): # glossy sphere
    return shadow(60,20)+circ(32,31,27,G(c1,c2,c3,r=True),c3,1)+ell(32,17,19,11,G("#ffffffc8","#ffffff10"))
def tile(c1,c2,s): return shadow(60,24)+rect(6,5,52,52,11,G(c1,c2),s,1)+rect(7.5,6.5,49,23,10,G("#ffffff90","#ffffff18"))
def screen(inner,x=4,y=7,w=56,h=38): # aluminium display on a foot
    return shadow(60,18)+path("M25 45h14l2 11h-18z",G("#d9dbde","#8d9196"))+rect(19,55,26,3,1.5,G("#f4f5f6","#a2a6ab"),"#7d8186",.6)+rect(x,y,w,h,3,G("#e9ebed","#b3b7bc"),"#7b7f85",1)+rect(x+3,y+3,w-6,h-6,1,"#111")+inner
def sky(x=7,y=10,w=50,h=32): return rect(x,y,w,h,1,G("#0c2f6b","#2f7fd0","#9bd0f5"))+path("M%g %gq%g %g %g 0v%gh-%gz"%(x,y+h*.72,w/2,-h*.45,w,h*.28,w),G("#7fc4f2","#1b5fae"),o=.8)
def window(x,y,w,h,active=True,f="#fbfbfb"):
    s=rect(x,y,w,h,3,f,"#6f6f6f",1)+path("M%g %gv-6a3 3 0 0 1 3-3h%ga3 3 0 0 1 3 3v6z"%(x,y+9,w-6),G("#f2f2f2","#b9b9b9"),"#6f6f6f",1)
    return s+"".join(circ(x+5+i*5,y+4.6,1.7,c if active else "#c9c9c9","#00000060",.5) for i,c in enumerate(("#f4574d","#f8b62b","#43b649")))
def gear(x,y,r,n=12):
    import math
    pts=[]
    for i in range(n*4):
        a=2*math.pi*(i-.5)/(n*4); k=r if i%4<2 else r*.8; pts.append("%.2f %.2f"%(x+k*math.cos(a),y+k*math.sin(a)))
    return path("M"+"L".join(pts)+"z",G(*METAL),"#5b5f64",1)+circ(x,y,r*.55,"#5a5e63")+circ(x,y,r*.42,G("#c9ccd0","#f4f5f6"))
def person(c1,c2,s): return circ(20,14,9.5,G(c1,c2),s,1)+path("M2 44c0-13 7-18 18-18s18 5 18 18z",G(c1,c2),s,1)
def arrow(f="#111",s="#fff",sw=2): return path("M0 0v25l5.6-5.4 4 9.4 4.4-1.9-4-9.1h8z",f,s,sw)
def icons():
    import math
    I={}
    I["general"]=lambda:shadow()+rect(9,4,46,54,4,G("#ffffff","#dfe2e6"),"#8a8e93")+text("File",13,16,8.5,"#333","bold","start")+rect(12,20,40,9,1,G("#6fa5f2","#2f6cd8"))+text("New",15,27.3,7.5,"#fff","bold","start")+rect(12,33,40,9,4.5,G("#ececec","#c6c6c6"),"#8a8a8a",.8)+path("M44 37.5l2-2.4 2 2.4zM44 38.5l2 2.4 2-2.4z","#333")+rect(12,47,31,6,3,"#d3d7dc","#9a9a9a",.7)+circ(36,50,4.5,G("#ffffff","#b9d3f6"),"#5b7fae",.8)
    I["desktop"]=lambda:screen(sky()+rect(7,10,50,2.6,0,"#f0f0f0e0")+"".join(rect(18+i*6,37,4.6,4,1,c) for i,c in enumerate(("#e8e8e8","#f59a2f","#58b947","#d94f43","#4a86e0"))))
    I["appearance"]=lambda:shadow()+path("M32 5C15 5 4 16 4 30c0 13 10 22 22 22 6 0 5-5 4-8-1-4 2-7 7-7h9c9 0 14-5 14-12C60 13 48 5 32 5z",G("#f0c58c","#b97a3c"),"#7d4c1f")+"".join(circ(x,y,5,G(c,d,r=True),"#0004",.6) for x,y,c,d in((17,31,"#ff8b80","#c71f14"),(20,18,"#ffe27a","#e0a200"),(33,13,"#9ce07e","#2f8d1e"),(46,18,"#8cc4ff","#1a5cc4"),(16,42.5,"#d9a0f0","#7a2ca0")))
    I["language"]=lambda:shadow(59,20)+path("M10 4v54",s="#8d7452",sw=3.4)+path("M12 8c12-7 22 7 46 0v32c-22 7-34-7-46 0z",G("#5fb1ee","#2471bd"),"#174f8a")+circ(35,25,11,"none","#fff",1.6)+ell(35,25,5,11,"none")+path("M24 25h22M35 14v22M27 18.5q8 4 16 0M27 31.5q8-4 16 0M35 14q-10 11 0 22M35 14q10 11 0 22",s="#fff",sw=1.2)
    I["lock"]=lambda:shadow()+path("M32 4l27 22h-6v31H11V26H5z",G("#fafafa","#c3c7cc"),"#74787d",1.2)+path("M32 4l27 22h-6L32 9 11 26H5z",G("#a7abb0","#6e7277"))+circ(32,38,12,G(*METAL),"#5b5f64")+circ(32,38,8,"#3a3d41")+"".join(rot(a,32,38,rect(31.4,31,1.2,3,0,"#eee")) for a in range(0,360,45))+circ(32,38,3,G("#fff","#aaa"))
    I["spotlight"]=lambda:ball("#a9d4ff","#3c86e6","#164a9c")+circ(29,27,10,"#ffffff30","#fff",4)+path("M37 35l10 10",s="#fff",sw=6)
    I["notifications"]=lambda:shadow()+rect(6,8,52,46,6,G("#fdfdfd","#cfd3d8"),"#84888d")+"".join(circ(15,y,2.6,c)+rect(21,y-2,w,4,2,"#8f949a") for y,w,c in((20,28,"#3f7fe0"),(31,24,"#8f949a"),(42,29,"#8f949a")))+circ(53,12,9.5,G("#ff8a7e","#d3190d"),"#fff",2)+text("1",53,16.3,12,"#fff")
    I["displays"]=lambda:screen(rect(7,10,50,32,1,G("#7fc0ff","#2a66c8","#0c2c74",x2=1))+path("M7 10h50L7 38z","#ffffff",o=.22))
    I["energy"]=lambda:shadow(60,12)+circ(32,25,20,G("#fffef2","#ffe98a","#f0b52a",r=True),"#c58d14")+path("M24 36c-1 4 0 6 1 8h14c1-2 2-4 1-8z","#ffe07a","#c58d14",.8)+path("M27 38l-3-12 5 4 3-5 3 5 5-4-3 12",s="#b06f00",sw=1.4)+rect(24,44,16,12,2,G("#e4e6e8","#8d9196",x2=1,y2=0),"#666a6f",.8)+path("M24 48h16M24 52h16",s="#666a6f",sw=1.2)+rect(28,56,8,3,1.5,"#4a4d51")+ell(26,17,6,8,"#fff",.55)
    I["keyboard"]=lambda:shadow(50,28)+rect(2,16,60,32,4,G("#f4f5f6","#b4b8bd"),"#777b80")+"".join(rect(5.5+i*6.7+(r%2)*1.2,20+r*6.4,5.3,5,1.1,"#fff","#8d9196",.6) for r in range(3) for i in range(8 if r else 8))+rect(5.5,39.4,9,5,1.1,"#fff","#8d9196",.6)+rect(16.5,39.4,30,5,1.1,"#fff","#8d9196",.6)+rect(48.5,39.4,9.5,5,1.1,"#fff","#8d9196",.6)
    I["mouse"]=lambda:shadow(59,15)+path("M32 4c11 0 15 9 15 27s-4 27-15 27-15-9-15-27S21 4 32 4z",G("#ffffff","#f2f3f4","#c3c7cc"),"#8d9196",1.1)+path("M21 14c2-6 6-8 11-8s9 2 11 8c-6 8-16 8-22 0z","#fff",o=.8)+circ(32,16,3,G("#9a9ea3","#dcdfe2"),"#7d8186",.7)
    I["trackpad"]=lambda:shadow(57,27)+rect(5,9,54,46,5,G("#fbfbfc","#d4d7da","#b4b8bd"),"#7b7f85",1.1)+rect(8,12,48,35,2.5,"none","#a5a9ae",.9)+path("M8 47h48",s="#a5a9ae",sw=.9)+circ(27,27,4,"#5a93e6",o=.55)+circ(38,24,4,"#5a93e6",o=.55)
    I["printers"]=lambda:shadow()+rect(16,5,32,22,1,G("#ffffff","#dfe3e8"),"#9a9ea3")+rect(4,23,56,24,5,G("#f1f2f3","#a4a8ad"),"#6d7176",1.1)+rect(11,27,42,4,2,"#4b4e52")+circ(53,37,2,"#57c84d")+path("M14 38h36l4 18H10z","#fff","#8d9196")+path("M17 42h30l2.4 11H14.6z",G("#65b1f2","#7cc35c"))
    I["sound"]=lambda:shadow(59,20)+path("M5 23h11L33 8v48L16 41H5z",G("#f3f4f5","#a6aab0","#73777c"),"#4f5257",1.3)+"".join(path("M%g %gq%g %g 0 %g"%(39+i*6,24-i*6,7+i*3,8+i*6,16+i*12),s="#3c7fdf",sw=3.4,o=1-.15*i) for i in range(3))
    I["game"]=lambda:shadow(53,26)+path("M17 15h30c9 0 15 14 15 26 0 9-9 10-14 2l-4-6H20l-4 6c-5 8-14 7-14-2 0-12 6-26 15-26z",G("#6a6e74","#2b2d30"),"#17181a",1.2)+path("M18 21v10M13 26h10",s="#d5d8db",sw=4)+"".join(circ(x,y,2.6,c) for x,y,c in((46,20.5,"#f3c53a"),(46,31.5,"#5cbf52"),(40.5,26,"#4b8fe8"),(51.5,26,"#e4574b")))
    I["accounts"]=lambda:ball("#a4d6ff","#2f86e4","#0f438f")+text("@",32,43,34,"#fff")
    I["network"]=lambda:ball("#d8e6f5","#7393b8","#35506f")+path("M5 31h54M32 4v54M11 15q21 12 42 0M11 47q21-12 42 0M32 4q-24 27 0 54M32 4q24 27 0 54",s="#ffffff",sw=1.6,o=.85)
    I["bluetooth"]=lambda:tile("#5aa8f5","#1553b8","#0d3a86")+path("M22 21l20 20-10 9V12l10 9-20 20",s="#fff",sw=4)
    I["sharing"]=lambda:shadow()+path("M4 14a3 3 0 0 1 3-3h15l5 5h30a3 3 0 0 1 3 3v33a3 3 0 0 1-3 3H7a3 3 0 0 1-3-3z",G("#7fb9e8","#3f7fb8"),"#2b5f90")+rect(4,21,56,34,3,G("#b4dafa","#69a7dc"),"#2b5f90")+path("M32 25l16 14-16 14-16-14z",G("#ffe067","#f2ae15"),"#9b6a00",1.2)+path("M25 39h13M34 34.5l5 4.5-5 4.5",s="#3a2a00",sw=2.8)
    I["firewall"]=lambda:shadow()+rect(5,8,54,48,2,"#e9dccd","#6e2a17")+"".join('<g>'+rect(max(6,x),9+r*9.4,min(58,x+16)-max(6,x),8,0,G("#dd7a57","#a83c20"))+'</g>' for r in range(5) for x in ([6+i*17.5 for i in range(3)] if r%2==0 else [-3+i*17.5 for i in range(4)]) if min(58,x+16)-max(6,x)>1)
    I["users"]=lambda:shadow()+move(26,8,.92,person("#c9ccd1","#83878d","#5b5f64"))+move(2,11,1.02,person("#7db4f5","#2a62bd","#1c4589"))
    I["clock"]=lambda:shadow()+circ(32,31,27,G(*METAL),"#5b5f64")+circ(32,31,23,G("#ffffff","#e6e9ec"),"#7d8186",.8)+"".join(rot(a,32,31,rect(31,10,2,5 if a%90==0 else 3,0,"#333")) for a in range(0,360,30))+path("M32 31V17M32 31l10 6",s="#1d1d1d",sw=3)+path("M32 36l-2-22" if 0 else "M29 39L38 15",s="#d8281c",sw=1.3)+circ(32,31,2.6,"#d8281c")
    I["accessibility"]=lambda:ball("#93c8ff","#2f7ee4","#123f92")+circ(32,16,4.4,"#fff")+path("M17 24l11 2.6v8L23.5 49M47 24l-11 2.6v8L40.5 49",s="#fff",sw=4.2)+rect(28,25,8,13,2,"#fff")
    I["defaults"]=lambda:shadow()+rect(7,5,50,52,5,G("#fdfdfd","#d5d9dd"),"#84888d")+"".join(rect(13+20*(i%2),11+21*(i//2),18,18,4.5,G(a,b),c,.9) for i,(a,b,c) in enumerate((("#8cc6ff","#2468cf","#164a99"),("#ffd77a","#ea9311","#a7650a"),("#a4e38c","#3b9b2b","#26701a"),("#e0b0f5","#8b3cb5","#5f2580"))))+path("M17 20l4 4 7-8",s="#fff",sw=3)
    I["startup"]=lambda:ball("#f5f6f7","#a9adb3","#5e6268")+path("M23.5 20a15 15 0 1 0 17 0",s="#2f6fd6",sw=4.4)+path("M32 13v16",s="#2f6fd6",sw=4.4)
    I["login"]=lambda:screen(rect(7,10,50,32,1,G("#9aa0a8","#4d5157"))+move(23.4,13,.42,person("#ffffff","#cfd5dc","#5b5f64"))+rect(22,34,20,4.6,2.3,"#fff","#555",.5))
    I["icons"]=lambda:shadow()+rect(5,6,24,24,5.5,G("#8cc6ff","#2468cf"),"#164a99")+rect(35,6,24,24,5.5,G("#ffd77a","#ea9311"),"#a7650a")+rect(5,34,24,24,5.5,G("#a4e38c","#3b9b2b"),"#26701a")+rect(35,34,24,24,5.5,G("#f5a097","#cf2c1e"),"#8c180d")+path("M10 18.500h14M17 11.500v14",s="#fff",sw=3)+circ(47,18,6,"none","#fff",3)+path("M11 51l6-11 6 11z","#fff")+path("M42 41l10 10M52 41l-10 10",s="#fff",sw=3)
    I["pointer"]=lambda:shadow(60,14)+move(17,4,1.75,arrow())
    I["fonts"]=lambda:shadow()+rect(8,4,48,54,3,G("#ffffff","#e2e5e9"),"#84888d")+text("Aa",32,36,27,"#222","normal")+path("M15 44h34M15 50h24",s="#a5aab0",sw=2.4)
    I["frames"]=lambda:shadow()+window(16,6,44,34,False)+window(4,18,46,38)
    I["blur"]=lambda:shadow(59,22)+rect(6,8,34,34,6,G("#ffd36b","#f0693a"),"#b8461c",1)+circ(23,25,9,"#fff6d8")+rect(22,22,36,34,7,G("#f4f8fcd8","#b9c9dab8"),"#7f8d9b",1)+rect(24,24,32,12,5,G("#ffffff90","#ffffff10"))+circ(27,29,7,"#ffe9b0",o=.35)
    I["effects"]=lambda:shadow(59,18)+rot(45,32,32,rect(29,20,6,40,2,G("#5a5e64","#1d1f21",x2=1,y2=0),"#111",.8),rect(29,20,6,8,2,"#f4f5f6","#777",.8))+"".join(path("M%g %gl%g %g %g %g-%g %g-%g %g-%g-%g-%g-%g %g-%gz"%(x,y-r,r*.28,r*.72,r*.72,r*.28,r*.72,r*.28,r*.28,r*.72,r*.28,r*.72,r*.72,r*.28,r*.72,r*.28),G("#fff3b0","#f3b21c"),"#c98a08",.7) for x,y,r in((44,16,12),(24,14,7),(54,34,7)))
    I["switcher"]=lambda:shadow(52,28)+rect(2,14,60,34,6,G("#4a4d52","#1f2123"),"#0c0d0e")+rect(23,18,18,26,3,"#ffffff38","#ffffffb0",1.2)+"".join(rect(x,24,13,13,3.4,G(a,b),"#0006",.6) for x,a,b in((7,"#8cc6ff","#2468cf"),(25.5,"#ffd77a","#ea9311"),(44,"#a4e38c","#3b9b2b")))
    I["shortcuts"]=lambda:shadow()+rect(6,6,52,51,8,G("#cfd2d6","#8b8f95"),"#5b5f64",1.1)+rect(11,8,42,40,6,G("#ffffff","#e2e5e8"),"#a7abb0")+path("M26 23h12v12H26zM26 23h-4a4 4 0 1 1 4-4zM38 23v-4a4 4 0 1 1 4 4zM38 35h4a4 4 0 1 1-4 4zM26 35v4a4 4 0 1 1-4-4z",s="#333",sw=2.6)
    I["all"]=lambda:shadow()+rect(4,4,56,54,8,G("#6d7176","#36393c"),"#1f2123")+gear(26,27,17)+gear(46,45,10,10)
    return I
def build(out):
    os.makedirs(out,exist_ok=True)
    for k,f in icons().items():
        D.clear(); body=f()
        open("%s/cupertino-%s.svg"%(out,k),"w").write('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs>%s</defs>%s</svg>'%("".join(D),body))

def _save(path,body): open(path,"w").write('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="64" height="64" viewBox="0 0 64 64"><defs>%s</defs>%s</svg>'%("".join(D),body))
APPLE="M12.152 6.896c-.948 0-2.415-1.078-3.96-1.04-2.04.027-3.91 1.183-4.961 3.014-2.117 3.675-.546 9.103 1.519 12.09 1.013 1.454 2.208 3.09 3.792 3.039 1.52-.065 2.09-.987 3.935-.987 1.831 0 2.35.987 3.96.948 1.637-.026 2.676-1.48 3.676-2.948 1.156-1.688 1.636-3.325 1.662-3.415-.039-.013-3.182-1.221-3.22-4.857-.026-3.04 2.48-4.494 2.597-4.559-1.429-2.09-3.623-2.324-4.39-2.376-2-.156-3.675 1.09-4.61 1.09zM15.53 3.83c.843-1.012 1.4-2.427 1.245-3.83-1.207.052-2.662.805-3.532 1.818-.78.896-1.454 2.338-1.273 3.714 1.338.104 2.715-.688 3.559-1.701"
def apple(top,bottom,extra=""):
    """The logo as a shape, sharp at any size"""
    return '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="240" viewBox="0 0 24 24"><defs><linearGradient id="a" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>%s<path fill="url(#a)" d="%s"/></svg>'%(top,bottom,extra%dict(d=APPLE) if extra else "",APPLE)
def dialogs(out):
    """Pictures for the shut down dialog (src/logout)"""
    os.makedirs(out,exist_ok=True); m="#f6f7f8"
    for n,c,mark in(("halt",("#ff8d83","#e0382c","#a3170f"),path("M23 21.500a14.500 14.500 0 1 0 18 0",s=m,sw=5)+path("M32 13.500v17",s=m,sw=5)),
                    ("restart",("#ffc977","#f0901c","#b25c05"),path("M43.500 23a14.500 14.500 0 1 0 3 8.500",s=m,sw=5)+path("M48 13v14H34z",m)),
                    ("logout",("#8fc4ff","#3f86e4","#1b51a8"),path("M36 18H20v27h16",s=m,sw=4.500)+path("M29 31.500h13",s=m,sw=4.500)+path("M41 23l9.500 8.500L41 40z",m))):
        D.clear(); _save(out+"/%s.svg"%n,ball(*c)+mark)
def login(out):
    """Pictures for the login screen (src/login)"""
    os.makedirs(out,exist_ok=True); open(out+"/apple.svg","w").write(apple("#e4e7eb","#a9afb8",'<path transform="translate(0 .14)" fill="#000" fill-opacity=".45" d="%(d)s"/>'))
    D.clear(); _save(out+"/user.svg",rect(0,0,64,64,0,G("#dfe5ec","#9fadbd"))+circ(32,25,12.5,G("#8b98a8","#5f6c7c"))+path("M8 64c0-17 10-23 24-23s24 6 24 23z",G("#8b98a8","#566272")))
    def button(n,mark): D.clear(); _save(out+"/%s.svg"%n,circ(32,33,29,"#000",o=.35)+circ(32,31,29,G("#f4f5f7","#a9aeb6"),"#4c5057",1)+circ(32,31,25.500,G("#c9cdd3","#eceef1"))+mark)
    button("sleep",path("M37 17a15 15 0 1 0 10 21a13 13 0 0 1-10-21z","#3a3e45"))
    button("restart",path("M43.500 23.500a14 14 0 1 0 2.500 8",s="#3a3e45",sw=4.4)+path("M47 15v12H35z","#3a3e45"))
    button("shutdown",path("M23.500 21.500a14 14 0 1 0 17 0",s="#3a3e45",sw=4.4)+path("M32 14v16",s="#3a3e45",sw=4.4))
def apps(out):
    """App icons the artwork folder has no picture for"""
    import shutil
    wave="M9 31h9l3-11 5 21 5-27 5 24 3-7h16"
    A={"utilities-system-monitor org.kde.plasma-systemmonitor ksysguard org.kde.ksysguard":lambda:screen(rect(7,10,50,32,1,G("#123018","#041208"))+path("M7 20.500h50M7 31.500h50M19.500 10v32M32 10v32M44.500 10v32",s="#2b6b38",sw=.6)+path(wave,s="#6bf07c",sw=2)),
       "spectacle org.kde.spectacle accessories-screenshot":lambda:screen(sky())+rect(12,14,27,20,0,"#ffffff30","#fff",1.4)+circ(46,44,14,G("#e9ebee","#8b9097"),"#4c5057",1)+circ(46,44,9.500,"#23262b")+circ(46,44,6.500,G("#7fb4f0","#1b3f8c",r=True))+ell(44,41,2.6,1.8,"#fff",.8),
       "org.kde.plasma-welcome plasma-welcome start-here-kde-plasma":lambda:ball("#cfe6ff","#5a9bea","#1f57ab")+text("Hi",32,42,27,"#fff"),
       "kmenuedit org.kde.kmenuedit":lambda:shadow()+rect(8,5,48,53,4,G("#fdfdfd","#dfe2e6"),"#84888d")+rect(8,5,48,9,3,G("#6fa5f2","#2f6cd8"))+"".join(rect(14,20+i*9,5,5,1.2,c)+rect(23,21+i*9,26,3,1.5,"#9fa4aa") for i,c in enumerate(("#e4574b","#f3b21c","#5cbf52","#4b8fe8"))),
       "kvantum":lambda:shadow()+rect(6,5,52,52,11,G("#4a4d52","#1f2123"),"#0c0d0e")+"".join(rect(12,14+i*13,40,7,3.5,"#0a0b0c","#666",.6)+circ(x,17.500+i*13,5.500,G("#ffffff","#b4b8bd"),"#333",.6) for i,x in enumerate((22,41,30)))}
    for names,f in A.items():
        D.clear(); n=names.split(); _save("%s/%s.svg"%(out,n[0]),f())
        for o in n[1:]: shutil.copy("%s/%s.svg"%(out,n[0]),"%s/%s.svg"%(out,o))

def follow(m):
    tag,at=m[1],m[2]; back=re.search(r'"(#e3e8ee|#fff)"',at)
    if not back and "#ffffff" in at: return m[0]                                # the white magnifier stays white
    # The colour must be in style="": as an attribute it is read before the class is known, and turns black
    st="".join("%s:currentColor;"%k for k in("fill","stroke") if re.search(r'\b%s="#'%k,at)); at=re.sub(r'\b(fill|stroke)="#[0-9a-f]{3,6}"',"",at)
    if not(back or "#2b2b2b" in m[2] or "#3a3a3a" in m[2]): st+="fill-opacity:.72;stroke-opacity:.72;"
    return '<%s class="ColorScheme-%s" style="%s"%s/>'%(tag,"Background" if back else "Text",st,at)
def glyphs(out):
    """Small one-color pictures: the magnifier, the gear and the Finder sidebar"""
    c="#5d6672"; P=lambda d,w=1.5,f="none":path(d,f,c,w); S={}
    folder=path("M1.500 4.200q0-1.200 1.200-1.200h3.200l1.300 1.500h6q1.300 0 1.300 1.200v6.800q0 1-1 1h-11q-1 0-1-1z",c)
    S["user-home folder-home go-home"]=path("M8 1.500L.800 8.300h2v6h3.700v-4h3v4h3.700v-6h2z",c)
    # Openings are real holes, so any background shows through
    cut=lambda *d:'<path fill-rule="evenodd" fill="%s" d="%s"/>'%(c,"".join(d))
    box=lambda x,y,w,h,r=0:"M%g %gh%ga%g %g 0 0 1 %g %gv%ga%g %g 0 0 1 %g %gh%ga%g %g 0 0 1 %g %gv%ga%g %g 0 0 1 %g %gz"%(x+r,y,w-2*r,r,r,r,r,h-2*r,r,r,-r,r,2*r-w,r,r,-r,-r,2*r-h,r,r,r,-r) if r else "M%g %gh%gv%gh%gz"%(x,y,w,h,-w)
    disc=lambda x,y,r:"M%g %ga%g %g 0 1 0 %g 0a%g %g 0 1 0 %g 0z"%(x-r,y,r,r,2*r,r,r,-2*r)
    S["user-desktop folder-desktop"]=cut(box(1.5,2.5,13,11,1.5),box(3,4,10,6.2,.5),*(box(3.4+i*2.5,11.300,1.700,1.200) for i in range(4)))
    S["folder-documents"]=cut("M5.500 1h5l3 3v8h-8z",*(box(7,y-.45,w,.9) for y,w in((6,5),(8,5),(10,3.5))))+path("M2.500 4h2v9h6v2h-8z",c)
    S["folder-downloads folder-download"]=cut(disc(8,8,7),"M7.100 3.700h1.800v5l1.500-1.500 1.250 1.250-3.650 3.650-3.650-3.650 1.250-1.250 1.500 1.500z")
    S["folder-music folder-sound folder-music-symbolic"]=path("M6 3.200l7-1.700v9.300",s=c,sw=1.500)+path("M6 3.200v9.300",s=c,sw=1.500)+path("M6 3.200l7-1.700v2.200l-7 1.700z",c)+ell(4.300,12.700,2.300,1.800,c)+ell(11.300,11,2.300,1.800,c)
    S["folder-pictures folder-images folder-image"]=cut("M1 4.500h3l1.200-2h5.600l1.200 2h3v9h-14z",disc(8,8.700,3.800),disc(8,8.700,2.500))
    S["folder-videos folder-video folder-movies"]=cut(box(1.5,2,13,12,1),box(4.6,3,6.8,4.5),box(4.6,8.5,6.8,4.5),*(box(x,3+i*2.7,1.2,1.5) for x in(2.4,12.4) for i in range(4)))
    S["user-trash user-trash-full"]=cut("M3 4.500h10l-1 10h-8z",*(box(x,6.300,.9,6.400) for x in(5.500,7.550,9.600)))+rect(2,2.500,12,1.300,.6,c)+rect(6,1,4,1.500,.5,c)
    S["folder-network network-workgroup folder-remote network-server folder-network-symbolic"]=circ(8,8,6.300,"none",c,1.400)+path("M1.700 8h12.600M8 1.700q-5 6.300 0 12.600M8 1.700q5 6.300 0 12.600",s=c,sw=1)
    S["document-open-recent folder-open-recent view-history"]=circ(8,8,6.300,"none",c,1.500)+path("M8 4.200V8l2.800 1.700",s=c,sw=1.500)
    S["drive-harddisk drive-harddisk-root drive-harddisk-solidstate drive-harddisk-symbolic"]=path("M3 3h10l2 7h-14z",c,o=.75)+cut(box(1,10,14,4,1),disc(12.700,12,.8))
    S["drive-removable-media drive-removable-media-usb media-flash phone"]=rect(4,5,8,10,1.5,c)+rect(5.5,1,5,4,.5,c,o=.7)
    S["media-optical media-optical-data drive-optical"]=cut(disc(8,8,7),disc(8,8,2.200),disc(8,8,1))
    S["folder inode-directory folder-favorites folder-publicshare folder-templates folder-git folder-development"]=folder
    S["tag folder-tag"]=cut("M1.500 8L7 2.500h7.500v11H7z",disc(12,8,1.200))
    S["computer"]=cut(box(1,2,14,9,1),box(2.300,3.300,11.400,6.400,.3))+rect(5,12.500,6,1.500,.5,c)
    def save(n,body):
        # KDE paints these in the colours of the scheme in use, light or dark
        body=re.sub(r"<(path|rect|circle|ellipse)([^>]*)/>",follow,body); D.clear(); open("%s/%s.svg"%(out,n),"w").write('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16"><defs><style type="text/css" id="current-color-scheme">.ColorScheme-Text{color:#262626;}.ColorScheme-Background{color:#ffffff;}</style></defs>%s</svg>'%body)
    for names,body in S.items():
        for n in names.split(): save("cupertino-side-"+n,body)
    look=lambda k:circ(6.500,6.500,4.600,"none",k,1.800)+path("M10 10l4.200 4.200",s=k,sw=2.300)
    save("cupertino-search",look("#2b2b2b")); save("cupertino-search-white",look("#ffffff"))
    import math
    t=[]
    for i in range(32):
        a=math.pi*2*(i-.5)/32; r=7.300 if i//2%2 else 5.400; t.append("%.2f %.2f"%(8+r*math.cos(a),8+r*math.sin(a)))
    # Finder's toolbar
    sq=lambda *b:"".join('<rect x="%g" y="%g" width="%g" height="%g" fill="#3a3a3a"/>'%q for q in b)
    save("cupertino-back",'<path fill="#3a3a3a" d="M12 3V13L3.500 8Z"/>'); save("cupertino-forward",'<path fill="#3a3a3a" d="M4 3V13L12.500 8Z"/>')
    save("cupertino-view-icons",sq((2,3,5,4),(9,3,5,4),(2,9,5,4),(9,9,5,4)))
    save("cupertino-view-list",sq(*((1.5,y,13,1.4) for y in (2.8,5.8,8.8,11.8))))
    save("cupertino-view-columns",'<path fill-rule="evenodd" fill="#3a3a3a" d="M1.500 2.500H14.500V13.500H1.500ZM2.700 3.700V12.300H5.200V3.700ZM6.400 3.700V12.300H9.600V3.700ZM10.800 3.700V12.300H13.300V3.700Z"/>')
    save("cupertino-view-compact",sq((1.5,3,3,3),(5.5,3.8,3,1.4),(9,3,3,3),(13,3.8,2,1.4),(1.5,10,3,3),(5.5,10.8,3,1.4),(9,10,3,3),(13,10.8,2,1.4)))
    save("cupertino-gear",'<path fill-rule="evenodd" fill="#3a3a3a" d="M%sZM8 5.600a2.400 2.400 0 1 0 .01 0z"/>'%"L".join(t))
