#!/usr/bin/env python3
"""Builds the Cupertino Surf theme into dist/ from assets/. Usage: ./build.py"""
import sys,os,json,shutil,glob,subprocess
from concurrent.futures import ProcessPoolExecutor
ROOT=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,ROOT+"/tools")
from art import *
ID="CupertinoSurf"; NAME="Cupertino Surf"; LNF="org.cupertinosurf.desktop"; OUT=ROOT+"/dist"
def T(n):
    kind="keep" if n.startswith(("WindowFrame","ProgressIndicatorBar")) else "field" if n.startswith("TextField") else "flip" if n.startswith(("GroupBox","ScrollBar","Slider_SliderTrack")) else "mark" if n.startswith(("CheckBox","RadioButton")) else "button"
    return darken(Img.load("%s/assets/textures/system/%s@2x.png"%(ROOT,n)),kind)
def go_dark():
    """Everything built after this, in this process, is the dark version"""
    global ID,NAME,LNF,COLORS; import art
    art.DARK=True; ID+="Dark"; NAME+=" Dark"; LNF="org.cupertinosurf.dark"; COLORS=colors()
night=lambda light,dark:dark if __import__("art").DARK else light
M=lambda n:Img.load(glob.glob("%s/assets/textures/misc/%s__id*@2x.png"%(ROOT,n))[0])
def mk(p): p=OUT+"/"+p; os.makedirs(p,exist_ok=True); return p
def wr(p,s): os.makedirs(os.path.dirname(OUT+"/"+p),exist_ok=True); open(OUT+"/"+p,"w").write(s)
META=lambda i,cat,desc,**k:json.dumps({"KPlugin":{"Authors":[{"Name":"Jose"}],"Category":cat,"Description":desc,"EnabledByDefault":True,"Id":i,"License":"Personal use","Name":NAME,"Version":"0.1"},**k},indent=2)
# Values read from the original gradients: title bar EAEAEA..B0B0B0, menu highlight 6483F8..254DF0
HI,LO=(234,)*3,(176,)*3; MID=(208,)*3; SEL1,SEL2=(100,131,248),(37,77,240); AQ1,AQ2=(88,156,240),(36,104,220)
W=(255,)*3; K=(0,)*3

def aurorae():
    d=mk("aurorae/themes/"+ID); s=Svg(); L,TP,R,B=56,38,56,74; TH=22; k=2; I=44 # room for the shadow on each side; I: how far a corner of it reaches along the edges
    for st,al,dy,sg,top,bot in(("",.6,18,20,HI,MID),("-inactive",.4,8,9,(247,)*3,(240,)*3)): # opacity, distance and blur, as on the Mac
        n=200; w,h=(L+n+R)*k,(TP+TH+n+B)*k; x0,y0,x1,y1=L*k,TP*k,(L+n)*k,(TP+TH+n)*k; r=(10,10,1,1)
        title=rr((x0,y0,x1,y0+TH*k),(10,10,0,0),top,bot)
        lite=lambda x,y,t=title:(255,255,255,night(.75,0)*t(x,y)[3]) if y0<=y<y0+2 else (0,0,0,0)
        f=paint(w,h,shadow((x0,y0+dy*k,x1,y1+dy*k),sg*k,al,(x0,y0,x1,y1),r),ring((x0-1,y0-1,x1+1,y1+1),(11,11,2,2),K,.28),title,lite)
        s.nine("decoration"+st,f,(L+I)*k,(TP+TH+I)*k,(R+I)*k,(B+I)*k,mid="-center")
        s.img("decoration-maximized%s-center"%st,paint(16,TH*k,lambda x,y,a=top,b=bot:(*mix(a,b,y/(TH*k)),1.)))
    s.nine("mask",paint(80,80,rr((0,0,80,80),(10,10,1,1),K)),20,20,20,20,mid="-center"); s.hint("hint-stretch-borders",4,4); s.save(d+"/decoration.svg")
    P="WindowFrame_WindowControlButtons_Regular__"; j=lambda *a:P+("_".join(x for x in a if x) or "0")
    for n,q in(("close",""),("minimize","d1"),("maximize","d2"),("restore","d2")):
        b=Svg()
        for st,t in(("active",j(q)),("hover",j("st1",q)),("pressed",j("st2",q)),("inactive",j("ps1",q)),("hover-inactive",j("st1","ps1",q)),("deactivated",j("ps1",q))): b.img(st+"-center",T(t))
        b.save("%s/%s.svg"%(d,n))
    wr("aurorae/themes/%s/%src"%(ID,ID),("""[General]
ActiveTextColor=@A
InactiveTextColor=@I
UseTextShadow=true
ActiveTextShadowColor=@S,190
InactiveTextShadowColor=@S,160
TextShadowOffsetX=0
TextShadowOffsetY=1
TitleAlignment=Center
TitleVerticalAlignment=Center
LeftButtons=XIA
RightButtons=
Shadow=true
Animation=0

[Layout]
BorderLeft=0
BorderRight=0
BorderBottom=0
TitleEdgeTop=2
TitleEdgeBottom=2
TitleEdgeLeft=7
TitleEdgeRight=7
TitleBorderLeft=8
TitleBorderRight=8
TitleHeight=18
ButtonWidth=16
ButtonHeight=16
ButtonSpacing=4
ButtonMarginTop=1
ExplicitButtonSpacer=8
PaddingTop=%d
PaddingBottom=%d
PaddingLeft=%d
PaddingRight=%d
TitleEdgeTopMaximized=2
TitleEdgeBottomMaximized=2
TitleEdgeLeftMaximized=7
TitleEdgeRightMaximized=7
"""%(TP,B,L,R)).replace("@A",night("60,60,60","222,222,222")).replace("@I",night("150,150,150","128,128,128")).replace("@S",night("255,255,255","0,0,0")))
    m=json.loads(META(ID,"Plasma 6 Window Decorations","Aqua window frames",KPackageStructure="aurorae")); m["KPlugin"]["ServiceTypes"]=["aurorae"]; wr("aurorae/themes/%s/metadata.json"%ID,json.dumps(m,indent=2))
    # System Settings only lists window decorations that also have the old style file
    wr("aurorae/themes/%s/metadata.desktop"%ID,"[Desktop Entry]\nName=%s\nX-KDE-PluginInfo-Name=%s\nX-KDE-PluginInfo-Version=1.0\nX-KDE-PluginInfo-License=GPL\nX-KDE-PluginInfo-EnabledByDefault=true\n"%(NAME,ID))

def box(s,p,fill,r,col=(150,)*3,ca=.6,n=48,bot=None,alpha=1.,m=None,kind="surface"):
    f=paint(n,n,rr((0,0,n,n),r,fill,bot,alpha),ring((0,0,n,n),r,col,ca,2),kind=kind); c=max(4,int(r)+2); s.nine(p,f,c,c,c,c,mid="-center" if p else "center")
    if m: s.margins(p+"-" if p else "",*m)
def plasma():
    base="plasma/desktoptheme/"+ID; mk(base+"/widgets"); d=mk(base+"/dialogs"); w=OUT+"/"+base+"/widgets/"
    def popup(fn,fill,al,r,m,brd=K,n=64,kind="surface",under=0):
        s=Svg(); f=paint(n,n,lambda x,y:(0,0,0,under),rr((0,0,n,n),r,fill,None,al),ring((0,0,n,n),r,brd,.25,2),kind=kind); c=r+4
        s.nine("",f,c,c,c,c,mid="center"); s.nine("mask",paint(n,n,rr((0,0,n,n),r,K)),c,c,c,c,mid="-center"); s.margins("",*m)
        q=40; sh=paint(n+2*q,n+2*q,shadow((q,q+8,q+n,q+n+8),12,.42,(q,q,q+n,q+n),r)); s.nine("shadow",sh,q+c,q+c,q+c,q+c,mid="-center")
        s.margins("shadow-",q//2,q//2,q//2,q//2); s.margins("shadow-",*(q//2,)*4,kind="inset"); s.save(fn)
    popup(d+"/background.svg",(246,)*3,night(.80,.84),10,(6,6,6,6))
    if not night(0,1): popup(mk("osd")+"/bezel.svg",(28,28,30),.66,36,(0,)*4,(28,28,30),128,"keep",.13) # the volume pop-up, light and dark alike
    # Labels float: the shadow and 27 px of empty space below are part of the picture, so they clear the dock icons
    s=Svg(); n=48; l,t,b_=20,12,54+12; X=(l,t,l+n,t+n); c=12
    s.nine("",paint(n+2*l,n+t+b_,shadow((l,t+5,l+n,t+n+5),6,.4,X,8),rr(X,8,(250,)*3,None,.84),ring(X,8,K,.25,2)),l+c,t+c,l+c,b_+c,mid="center")
    s.nine("mask",paint(n+2*l,n+t+b_,rr(X,8,K)),l+c,t+c,l+c,b_+c,mid="-center"); s.margins("",l//2+6,t//2+4,l//2+6,b_//2+4); s.hint("hint-stretch-borders",4,4); s.save(w+"tooltip.svg")
    # Open menu bar items: Aqua blue, light enough for the black text and icons Plasma draws on it; elsewhere a thin blue line
    s=Svg(); s.nine("north-active-tab",paint(24,40,rr((0,0,24,40),0,(168,208,250),(104,166,242))),4,4,4,4,mid="-center")
    for p,hit in(("south",lambda x,y:y>=20),("east",lambda x,y:x<4),("west",lambda x,y:x>=20)): s.nine(p+"-active-tab",paint(24,24,lambda x,y,h=hit:(*SEL2,1. if h(x,y) else 0)),4,4,4,4,mid="-center")
    s.hint("hint-stretch-borders",4,4); s.save(w+"tabbar.svg")
    # Panels: menu bar on top, glass shelf at the bottom
    s=Svg(); flat=paint(24,24,rr((0,0,24,24),0,(236,)*3,(214,)*3,.76)); s.nine("",flat,4,4,4,4,mid="center"); s.nine("mask",paint(24,24,rr((0,0,24,24),0,K)),4,4,4,4,mid="-center"); s.margins("",4,4,4,4)
    bar=paint(24,56,rr((0,0,24,56),0,(250,)*3,(222,)*3,.72),lambda x,y:(0,0,0,.38 if y>54 else 0)); s.nine("north",bar,4,4,4,6,mid="-center"); s.margins("north-",4,0,4,0)
    SW,SH,CAP,TOP,LIP=300,128,44,54,10                 # one 64 px high dock at 2x; the glass starts at TOP
    def inside(x,y):
        e=CAP*(1-(y-TOP)/(SH-LIP-TOP)) if y<SH-LIP else 0
        return max(0,min(1,min(x-e,SW-e-x)+.5)) if y>=TOP else 0.
    glass=lambda x,y:(*mix((205,212,222),(236,240,246),(y-TOP)/(SH-TOP)),.62*inside(x,y)) if y<SH-LIP else (*mix((252,)*3,(150,158,170),(y-SH+LIP)/LIP),.92*inside(x,y))
    rim=lambda x,y:(255,255,255,night(.7,.9)*inside(x,y) if TOP<=y<TOP+2 else 0)
    dock=paint(SW,SH,glass,rim); s.nine("south",dock,CAP+4,TOP,CAP+4,LIP,mid="-center")
    s.nine("south-mask",paint(SW,SH,lambda x,y:(0,0,0,1. if inside(x,y)>.5 else 0)),CAP+4,TOP,CAP+4,LIP,mid="-center"); s.margins("south-",CAP//2,2,CAP//2,6)
    s.hint("hint-stretch-borders",4,4); s.save(w+"panel-background.svg")
    # Dock running lights: a soft glow on the shelf lip
    s=Svg(); n=96
    for p,c,a in(("normal",(190,226,255),1),("focus",(214,238,255),1),("hover",(190,226,255),1),("attention",(255,170,70),1),("minimized",(190,226,255),.65)):
        g=paint(n,n,lambda x,y,c=c,a=a:(*c,a*math.exp(-(((x-n/2)/9)**2+((y-n+5)/4.2)**2))),lambda x,y,a=a:(255,255,255,a*math.exp(-(((x-n/2)/5)**2+((y-n+5)/2.2)**2))),kind="keep")
        s.nine(p,g,2,2,2,24,mid="-center"); s.margins(p+"-",3,2,3,6)
    s.hint("hint-stretch-borders",4,4); s.save(w+"tasks.svg")
    # Controls straight from the original textures
    s=Svg(); N,PR,DF=(T("PushButton_Regular__"+x).trim() for x in("0","v1_st2","v1"))
    for p,i in(("normal",N),("hover",N),("pressed",PR),("focus",DF)): s.nine(p,i,12,12,12,12,mid="-center"); s.margins(p+"-",6,4,6,4)
    for p,a in(("toolbutton-hover",.10),("toolbutton-pressed",.22),("toolbutton-focus",.10)): box(s,p,night(K,(255,)*3),8,night(K,(255,)*3),.18,alpha=a,m=(4,4,4,4),kind="keep")
    s.save(w+"button.svg")
    s=Svg(); tf=T("TextField_Regular__0").trim(); s.nine("base",tf,8,8,8,8,mid="-center"); s.margins("base-",5,4,5,4)
    for p,a in(("hover",.35),("focus",.85)): s.nine(p,paint(48,48,ring((0,0,48,48),4,(82,150,235),a,5)),10,10,10,10,mid="-center"); s.margins(p+"-",5,4,5,4)
    s.save(w+"lineedit.svg")
    s=Svg()
    for p,a in(("normal",0),("hover",.28),("selected",.42),("selected+hover",.5)): box(s,p,(92,150,245),6,SEL2,a*.7,bot=(60,115,235),alpha=a)
    s.save(w+"viewitem.svg")
    s=Svg()
    for p,a in(("normal",0),("hover",.28),("pressed",.45),("section",.06)): box(s,p,(92,150,245),6,SEL2,a*.6,bot=(60,115,235),alpha=a,m=(4,4,4,4))
    s.save(w+"listitem.svg")
    s=Svg()
    for p,a in(("normal",0),("hover",1),("pressed",1)): box(s,p,SEL1,0,SEL2,0,bot=SEL2,alpha=a,m=(8,2,8,2))
    s.save(w+"menubaritem.svg")
    s=Svg()
    for p in("header","footer"): s.nine(p,paint(24,24,rr((0,0,24,24),0,(238,)*3,(222,)*3,.5),lambda x,y,p=p:(0,0,0,.22 if (y>22 if p=="header" else y<2) else 0)),4,4,4,4,mid="-center")
    s.margins("",4,4,4,4); s.hint("hint-stretch-borders",4,4); s.save(w+"plasmoidheading.svg")
    s=Svg(); tr=T("ScrollBarOverlay_Thumb_Regular_Vertical__0").trim(); c=tr.w//2-1
    for p,a in(("slider",.75),("mouseover-slider",1),("sunken-slider",1)): s.nine(p,tr.fade(a),c,c,c,c,mid="-center")
    for p in("background-vertical","background-horizontal"): s.nine(p,paint(16,16,lambda x,y:(0,0,0,0)),4,4,4,4,mid="-center")
    s.hint("hint-scrollbar-size",8,8); s.save(w+"scrollbar.svg")
    s=Svg(); g=T("Slider_SliderTrack_Regular_Horizontal__0").trim(); c=min(g.w,g.h)//2-1
    s.nine("groove",g,c,c,c,c,mid="-center"); s.nine("groove-highlight",paint(12,10,rr((0,0,12,10),4.5,AQ1,AQ2)),4,4,4,4,mid="-center"); kn=T("Slider_SliderKnob_Regular_Horizontal__0").trim()
    for o in("horizontal","vertical"): s.img(o+"-slider-handle",kn); s.img(o+"-slider-hover",kn); s.img(o+"-slider-focus",kn)
    s.hint("hint-handle-size",kn.w/2,kn.h/2); s.save(w+"slider.svg")
    s=Svg(); box(s,"bar-inactive",(196,)*3,6,K,.35,bot=(226,)*3); box(s,"bar-active",(120,178,246),6,AQ2,.8,bot=(74,170,250)); s.hint("hint-bar-size",8,8); s.save(w+"bar_meter_horizontal.svg")
    wr(base+"/metadata.json",META(ID,"","Aqua panels, dock shelf and popups",**{"X-Plasma-API":"5.0"})); wr(base+"/plasmarc","[ContrastEffect]\nenabled=false\n\n[BlurBehindEffect]\nenabled=true\n\n[AdaptiveTransparency]\nenabled=false\n"); wr(base+"/colors",COLORS)

SETS={"Window":("232,232,232","224,224,224"),"View":("255,255,255","241,245,250"),"Button":("245,245,245","228,228,228"),"Tooltip":("250,250,250","240,240,240"),"Header":("222,222,222","208,208,208"),"Header][Inactive":("244,244,244","238,238,238"),"Complementary":("58,60,64","48,50,54"),"Selection":("56,117,215","46,100,200")}
DSETS={"Window":("42,42,43","48,48,50"),"View":("30,30,31","37,37,39"),"Button":("74,74,76","64,64,66"),"Tooltip":("50,50,52","44,44,46"),"Header":("56,56,58","48,48,50"),"Header][Inactive":("44,44,46","42,42,44"),"Complementary":("30,31,34","38,40,44"),"Selection":("42,98,196","36,84,176")}
def cset(n):
    b,a=night(SETS,DSETS)[n]; dark=night(n in("Complementary","Selection"),True); fg=night("255,255,255" if dark else "38,38,38","255,255,255" if n in("Complementary","Selection") else "230,230,230")
    v=dict(BackgroundNormal=b,BackgroundAlternate=a,DecorationFocus="82,150,235",DecorationHover="110,170,245",ForegroundNormal=fg,ForegroundInactive=night("205,212,222","205,212,222" if n in("Complementary","Selection") else "152,152,155") if dark else "115,115,115",ForegroundActive=night("255,255,255","255,255,255" if n in("Complementary","Selection") else "110,175,255") if dark else "30,96,210",ForegroundLink="150,200,255" if dark else "20,80,200",ForegroundVisited="210,190,255" if dark else "100,60,160",ForegroundNegative="255,150,140" if dark else "190,30,25",ForegroundNeutral="255,215,130" if dark else "165,100,0",ForegroundPositive="160,235,160" if dark else "30,125,40")
    return "[Colors:%s]\n"%n+"\n".join("%s=%s"%x for x in v.items())+"\n"
def colors(): return """[ColorEffects:Disabled]
Color=120,120,120
ColorAmount=0
ColorEffect=0
ContrastAmount=0.55
ContrastEffect=1
IntensityAmount=0.1
IntensityEffect=2

[ColorEffects:Inactive]
ChangeSelectionColor=true
Enable=false

"""+"\n".join(map(cset,SETS))+"""
[General]
ColorScheme=%s
Name=%s
shadeSortColumn=true

[KDE]
contrast=4

[WM]
%s"""%(ID,NAME,night("activeBackground=222,222,222\nactiveForeground=60,60,60\ninactiveBackground=244,244,244\ninactiveForeground=150,150,150\n","activeBackground=56,56,58\nactiveForeground=222,222,222\ninactiveBackground=44,44,46\ninactiveForeground=128,128,128\n"))
COLORS=colors()

def kvantum():
    d=mk("Kvantum/"+ID); s=Svg(); cl=lambda n:T(n).trim(); PB="PushButton_Regular__"
    for e in("button","buttons"):
        for st,t in(("normal","0"),("pressed","v1_st2"),("toggled","v1_st2"),("toggled-inactive","v1_ps1")): s.nine("%s-%s"%(e,st),cl(PB+t),12,12,12,12)
    s.nine("button-default",cl(PB+"v1"),12,12,12,12); s.img("button-default-indicator",paint(8,8,lambda x,y:(0,0,0,0)))
    for st,t in(("normal","0"),("normal-inactive","ps1"),("pressed","st2"),("toggled","v1"),("toggled-inactive","v1_ps1")): i=cl("ToolbarButton__"+t); s.nine("tbutton-"+st,i,8,8,8,8)
    for e in("le","spinbox"):
        s.nine(e+"-normal",cl("TextField_Regular__0"),6,6,6,6)
        b=paint(48,48,rr((0,0,48,48),5,(130,180,240)),rr((4,4,44,44),2,W),kind="field"); s.nine(e+"-focused",b,6,6,6,6)
    # Toolbar fields are pills, like the search field in Finder
    pill=lambda ring_,w:paint(48,48,rr((0,0,48,48),22,ring_),rr((w,w,48-w,48-w),22-w,W),lambda x,y:(0,0,0,.10 if w<=y<w+3 and 12<x<36 else 0))
    
    for e,t in(("checkbox","CheckBox_CheckBox"),("radio","RadioButton_RadioButton")):
        t+="_Regular__"
        for st,x in(("normal","0"),("pressed","st2"),("checked-normal","v1"),("checked-normal-inactive","v1_ps1"),("checked-pressed","v1_st2"),("tristate-normal","v2"),("tristate-normal-inactive","v2_ps1")):
            s.img("%s-%s"%(e,st),T(t+x)); 
            if e=="checkbox" and "inactive" not in st and "pressed" not in st: s.img("item-checkbox-"+st[9:] if st[:9]=="checkbox-" else "item-checkbox-"+st,T(t+x))
    chk="M2 6 L5 10 L10 1 L11.2 2 L5.4 12 L1 7 Z"; dot="M6 3.2 A2.8 2.8 0 1 1 5.99 3.2 Z"
    for st in("normal","focused","toggled"):
        c="#fff" if st!="normal" else "#222"
        s.path("menu-checkbox-checked-"+st,12,12,chk,c); s.path("menu-radio-checked-"+st,12,12,dot,c); s.path("menu-checkbox-"+st,12,12,"M0 0Z",c,0); s.path("menu-radio-"+st,12,12,"M0 0Z",c,0)
    # Scroll bars, sliders, progress
    th=cl("ScrollBarOverlay_Thumb_Regular_Vertical__0"); c=th.w//2-1
    for st,a in(("normal",.8),("focused",1),("pressed",1)): s.nine("scrollbarslider-"+st,th.fade(a),c,c,c,c)
    tr=cl("Slider_SliderTrack_Regular_Horizontal__0"); c=min(tr.w,tr.h)//2-1; s.nine("slider-normal",tr,c,c,c,c); s.nine("slider-toggled",paint(12,10,rr((0,0,12,10),4.5,AQ1,AQ2)),4,4,4,4)
    for st,x in(("normal","0"),("pressed","st2"),("disabled","st4")): s.img("slidercursor-"+st,cl("Slider_SliderKnob_Regular_Horizontal__"+x))
    s.nine("progress-normal",paint(48,32,rr((0,0,48,32),6,(168,)*3,(214,)*3),ring((0,0,48,32),6,(110,)*3,.9,2)),8,8,8,8)
    fi=T("ProgressIndicatorBar_Fill_Regular__0"); s.nine("progress-pattern-normal",fi.crop(8,2,32,fi.h-4),8,8,8,8); fi=T("ProgressIndicatorBar_Fill_Regular__ps1"); s.nine("progress-pattern-normal-inactive",fi.crop(8,2,32,fi.h-4),8,8,8,8); s.nine("progress-pattern-disabled",fi.crop(8,2,32,fi.h-4),8,8,8,8)
    # Tabs: white segments, blue when selected
    for st,t in(("normal","0"),("pressed","st2"),("toggled","v1_st2"),("toggled-inactive","v1_ps1")): s.nine("tab-"+st,cl(PB+t),12,12,12,12)
    s.nine("tframe-normal",cl("GroupBox__0"),14,14,14,14); s.nine("group-normal",cl("GroupBox__0"),14,14,14,14); s.nine("common-normal",paint(32,32,rr((0,0,32,32),0,W),ring((0,0,32,32),0,(168,)*3,1,2),kind="field"),2,2,2,2)
    # Menus and tooltips: the box itself, then its shadow as separate pieces, which Kvantum passes to KWin
    q=20; n=60
    for e,r,sg,al,dy,fill,o in(("menu",10,8,.38,6,night((248,)*3,(185,)*3),night(.70,.74)),("tooltip",4,7,.34,5,(250,)*3,.86)):
        c=r+2; s.nine(e+"-normal",paint(n,n,rr((0,0,n,n),r,fill,None,o),ring((0,0,n,n),r,night(K,W),night(.22,.25),2)),c,c,c,c)
        s.nine(e+"-shadow",paint(n+2*q,n+2*q,shadow((q,q+dy,q+n,q+n+dy),sg,al,(q,q,q+n,q+n),r),rr((q,q,q+n,q+n),r,fill,None,o),ring((q,q,q+n,q+n),r,K,.22,2)),q+c,q+c,q+c,q+c,skip=("",))
        for h,w_,h_ in(("left",q/2,1),("right",q/2,1),("top",1,q/2),("bottom",1,q/2)): s.hint("%s-shadow-hint-%s"%(e,h),w_,h_)
    sel=paint(24,40,rr((0,0,24,40),0,SEL1,SEL2)); clear=paint(24,24,lambda x,y:(0,0,0,0))
    s.nine("menuitem-normal",clear,6,6,6,6)
    for e in("menuitem","menubaritem"):
        for st in("focused","pressed","toggled"): s.nine("%s-%s"%(e,st),sel,6,6,6,6)
    s.img("menuitem-separator",paint(24,24,lambda x,y:(*night(K,W),.16 if 11<y<13 else 0),kind="keep"))
    s.nine("itemview-focused",paint(24,40,rr((0,0,24,40),0,(110,165,245),(70,125,230),.25)),4,4,4,4)
    for st,a,b in(("pressed",(112,166,244),(72,130,230)),("toggled",(112,166,244),(72,130,230)),("toggled-inactive",(164,176,196),(136,150,174))): s.nine("itemview-"+st,paint(24,40,rr((0,0,24,40),0,a,b)),4,4,4,4)
    # Bars: the title bar gradient runs on through the toolbar
    bar=lambda a,b,l:paint(24,64,rr((0,0,24,64),0,a,b),lambda x,y:(*l,1. if y>62 else 0))
    for e in("toolbar","menubar"):
        lo=LO if e=="toolbar" else (200,)*3; s.nine(e+"-normal",bar(MID,lo,(110,)*3 if e=="toolbar" else lo),2,2,2,2); s.nine(e+"-normal-inactive",bar((240,)*3,(232,)*3,(180,)*3 if e=="toolbar" else (232,)*3),2,2,2,2)
    s.img("toolbar-separator",paint(8,24,lambda x,y:(0,0,0,0))); s.img("tbutton-separator",paint(12,24,lambda x,y:(*night(K,W),.18 if x>10 else 0),kind="keep")); s.img("button-separator-normal",paint(2,24,lambda x,y:(*night(K,W),.2),kind="keep"))
    s.nine("header-normal",paint(24,40,rr((0,0,24,40),0,(255,)*3,(240,)*3),lambda x,y:(178,178,178,1. if y>38 or x>22 else 0)),2,2,4,4); s.nine("header-pressed",paint(24,40,rr((0,0,24,40),0,(214,)*3,(200,)*3),lambda x,y:(150,150,150,1. if y>38 or x>22 else 0)),2,2,4,4)
    s.nine("dock-normal",paint(24,40,rr((0,0,24,40),0,(226,)*3,(206,)*3)),2,2,2,2); s.nine("titlebar-normal",bar(HI,MID,(120,)*3),2,2,2,2)
    back=paint(16,16,lambda x,y:(*night((232,)*3,(42,42,43)),1),kind="keep"); s.img("window-normal",back); s.img("dialog-normal",back)
    s.img("splitter-grip-normal",paint(4,48,lambda x,y:(*night(K,W),.18 if 1<x<3 else 0),kind="keep")); s.img("focus",paint(8,8,lambda x,y:(0,0,0,0)))
    s.path("resize-grip-normal",12,12,"M11 1L12 2L2 12L1 11ZM11 6L12 7L7 12L6 11Z","#888")
    A={"up":"M1 7.5L5 2L9 7.5Z","down":"M1 2.5L5 8L9 2.5Z","left":"M7.5 1L2 5L7.5 9Z","right":"M2.5 1L8 5L2.5 9Z","plus":"M4 1H6V4H9V6H6V9H4V6H1V4H4Z","minus":"M1 4H9V6H1Z"}
    P2="M1.5 4L5 0.4L8.5 4ZM1.5 6L5 9.6L8.5 6Z"
    for e in("arrow","flat-arrow","tarrow"):
        for g,p in A.items():
            for st,c,o in(("normal","#444",1),("focused","#222",1),("pressed","#111",1),("toggled","#111",1),("disabled","#888",.6)): s.path("%s-%s-%s"%(e,g,st),10,10,p,c,o)
    for e in("comboarrow","tcomboarrow","carrow"):
        for st,c in(("normal","#333"),("focused","#222"),("pressed","#111"),("toggled","#111"),("disabled","#999")): s.path("%s-%s"%(e,st),10,10,P2,c)
    for g in("up","down","plus","minus"):
        for st,c in(("normal","#444"),("focused","#222"),("pressed","#111"),("disabled","#aaa")): s.path("spin-%s-%s"%(g,st),10,10,A[g],c)
    for g,p in(("plus",A["right"]),("minus",A["down"])):
        for st,c in(("normal","#777"),("focused","#555"),("pressed","#fff"),("toggled","#fff"),("disabled","#aaa")): s.path("tree-%s-%s"%(g,st),10,10,p,c)
    x="M2 1L5 4L8 1L9 2L6 5L9 8L8 9L5 6L2 9L1 8L4 5L1 2Z"
    for st,c in(("normal","#777"),("focused","#333"),("pressed","#000"),("disabled","#aaa")): s.path("tab-close-"+st,10,10,x,c); s.path("mdi-close-"+st,10,10,x,c); s.path("mdi-maximize-"+st,10,10,A["plus"],c); s.path("mdi-restore-"+st,10,10,A["down"],c); s.path("mdi-minimize-"+st,10,10,A["minus"],c)
    s.save("%s/%s.svg"%(d,ID)); conf=open(ROOT+"/src/kvantum.kvconfig").read()
    if night(0,1):
        import re; from art import hexmap,ink,tone
        own={"window.color":"#2a2a2b","base.color":"#1e1e1f","alt.base.color":"#252527","button.color":"#4a4a4c","light.color":"#5a5a5c","mid.light.color":"#444446","dark.color":"#141415","mid.color":"#333335","highlight.color":"#2a62c4","inactive.highlight.color":"#4d5564","tooltip.base.color":"#323234"}
        conf=re.sub(r"(?m)^([\w.]+)=(#[0-9a-f]{6})$",lambda m:"%s=%s"%(m[1],own.get(m[1]) or hexmap(ink,m[2])),conf)
        conf=re.sub(r"(text\.(?:press|toggle)\.color)=#[0-9a-f]{6}",r"\1=#ffffff",conf)
    open("%s/%s.kvconfig"%(d,ID),"w").write(conf)
class Dark:
    """Builds one part in its dark version. Runs in a process of its own (see go_dark)"""
    def __init__(s,n): s.n=n
    def __call__(s):
        import build,gtk; build.go_dark(); getattr(gtk if s.n=="gtk" else build,s.n)()
if __name__=="__main__":
    sys.path.insert(0,ROOT); parts=sys.argv[1:] or ["aurorae","plasma","kvantum","gtk","icons","cursors","package"]
    import icons as ic, gtk as gk, cursors as cu
    F=dict(aurorae=aurorae,plasma=plasma,kvantum=kvantum,gtk=gk.gtk,icons=ic.icons,cursors=cu.cursors,package=ic.package)
    parts+=[p+"-dark" for p in parts if p in("aurorae","plasma","kvantum","gtk")]
    for p in("aurorae","plasma","kvantum","gtk"): F[p+"-dark"]=Dark(p)
    with ProcessPoolExecutor(9,max_tasks_per_child=1) as ex:
        # "package" collects files the others make, so it goes last
        for now in([p for p in parts if p!="package"],[p for p in parts if p=="package"]):
            for n,j in [(p,ex.submit(F[p])) for p in now]: j.result(); print("built",n)
    # Tells an installed theme from a newer build
    import hashlib
    h=hashlib.sha256()
    for f in sorted(glob.glob(OUT+"/**",recursive=True)):
        if os.path.isfile(f) and not f.endswith("/build") and "/previews/" not in f and not f.endswith("login.png"): h.update(os.path.relpath(f,OUT).encode()); h.update(open(f,"rb").read())
    open(OUT+"/build","w").write(h.hexdigest()+"\n")
