"""GTK 3 and GTK 4 theme for build.py: GTK's own stylesheet for layout, the original textures on top."""
import os,re
BASE=":not(.flat):not(.osd):not(.titlebutton):not(.circular)"   # ordinary push buttons; also outranks the base sheet's state rules
OFF="border-image: none; "
def dark_css(css):
    """The light stylesheet's own colours -> dark. Colours read from (already dark) pictures are marked with ~ and stay"""
    from art import hexmap,ink,tone
    base={"#ffffff":"#1e1e1f","#e8e8e8":"#2a2a2b"}
    def names(m):
        n,c=m[1],m[2]
        if n.endswith(("fg_color","fg-color","text_color")): return m[0].replace(c,c if c=="#ffffff" else hexmap(ink,c))
        own={"accent_color":"#6fb0ff","accent-color":"#6fb0ff","borders":"#141415","card_bg_color":"#323234","card-bg-color":"#323234","popover_bg_color":"#333335","popover-bg-color":"#333335","sidebar_bg_color":"#2f3136","sidebar-bg-color":"#2f3136"}
        return m[0].replace(c,own.get(n) or base.get(c) or hexmap(tone,c))
    out=[]
    for line in css.split("\n"):
        if line.startswith("@define-color"): out.append(re.sub(r"@define-color (\S+) (#[0-9a-f]{6})",names,line)); continue
        if line.startswith(":root"): out.append(re.sub(r"--([\w-]+): (#[0-9a-f]{6})",names,line)); continue
        def decl(m):
            p,v=m[1],m[2]
            if p=="color": return "%s: %s;"%(p,re.sub(r"#[0-9a-f]{3,6}\b",lambda c:hexmap(ink,c[0]) if len(c[0])>4 or c[0] not in("#fff",) else c[0],v))
            if p=="text-shadow": return "%s: %s;"%(p,v.replace("rgba(255,255,255,0.7)","rgba(0,0,0,0.5)"))
            if p=="background-color":
                v={"white":"#1e1e1f"}.get(v.strip(),v)
                v="".join(base.get(x,x) for x in re.split(r"(#[0-9a-f]{6})",v)) if v.strip() in base else re.sub("#[0-9a-f]{6}",lambda c:c[0] if c[0]=="#1e1e1f" else hexmap(tone,c[0]),v)
                return "%s: %s;"%(p,v.replace("alpha(black","alpha(white").replace("rgba(0,0,0","rgba(255,255,255"))
            v=re.sub("#[0-9a-f]{6}",lambda c:hexmap(tone,c[0]),v)
            if p.startswith("box-shadow"): v=v.replace("rgba(255,255,255,0.75)","rgba(255,255,255,0.12)")
            return "%s: %s;"%(p,v)
        out.append(re.sub(r"([\w-]+): ([^;{}]*);",decl,line))
    return "\n".join(out)
def gtk():
    import build as b
    from art import rr,ring,paint
    for v in(3,4): build(v,b,rr,ring,paint)
    b.wr("themes/%s/index.theme"%b.ID,"[Desktop Entry]\nType=X-GNOME-Metatheme\nName=%s\nComment=Aqua controls\n\n[X-GNOME-Metatheme]\nGtkTheme=%s\nIconTheme=CupertinoSurf\nButtonLayout=close,minimize,maximize:\n"%(b.NAME,b.ID))
def build(v,b,rr,ring,paint):
    B=BASE+(":not(.close):not(.minimize):not(.maximize)" if v==4 else "")
    d=b.mk("themes/%s/gtk-%d.0/assets"%(b.ID,v)); T=b.T; out=[]; R=lambda sel,body:out.append("%s { %s }"%(sel,body))
    def save(n,im): open("%s/%s.png"%(d,n),"wb").write(im.png()); return im
    def tex(n,im,s,edge=None):
        """border-image from a 2x texture with s-pixel corners"""
        save(n,im); return 'border-color: transparent; background-color: transparent; background-image: none; box-shadow: none; border-image: url("assets/%s.png") %d %d %d %d fill / %gpx stretch; '%(n,s,s,s,s,s/2)
    def face(im,radius=4):
        """The texture's own centre column as a CSS gradient plus its outline colour (GTK does not fill border images)"""
        x=im.w//4; col=[im.px[4*(y*im.w+x):4*(y*im.w+x)+4] for y in range(im.h)]
        top=max(c[3] for c in col); solid=[y for y in range(im.h) if col[y][3]>top*.8]; css=lambda c:b.night('#','~')+'%02x%02x%02x'%tuple(c[:3]) if c[3]>250 else b.night('rgba','~~')+'(%d,%d,%d,%.2f)'%(*c[:3],c[3]/255); y0,y1=solid[0],solid[-1]
        over=lambda c:[c[i]*c[3]/255+b.night(216,50)*(1-c[3]/255) for i in(0,1,2)]
        edge=[round(v) for v in min((over(c) for c in col if c[3]>90),key=sum)]+[255]; a,z=y0+4,y1-4; n=8
        st=", ".join("%s %d%%"%(css(col[a+(z-a)*i//n]),100*i//n) for i in range(n+1))
        return "border: 1px solid %s; border-radius: %dpx; border-image: none; background-color: transparent; background-image: linear-gradient(to bottom, %s); box-shadow: none; "%(css(edge),radius,st)
    cl=lambda n:T(n).trim(); P="PushButton_Regular__"; ex=lambda c:"#%02x%02x%02x"%tuple(c)
    push=face(cl(P+"0")); blue=face(cl(P+"v1")); down=face(cl(P+"v1_st2")); idle=face(cl(P+"ps1"))
    tb=face(cl("ToolbarButton__0")); tbd=face(cl("ToolbarButton__st2")); tbo=face(cl("ToolbarButton__v1")); tbi=face(cl("ToolbarButton__ps1")); tboi=face(cl("ToolbarButton__v1_ps1"))
    WHITE="background-color: white; "; field=tex("field",cl("TextField_Regular__0"),6)+WHITE; foc=tex("field-focus",paint(48,48,rr((0,0,48,48),5,(130,180,240)),rr((4,4,44,44),2,(255,)*3),kind="field"),6)+WHITE
   
    ink,HI,LO,MID=("#262626",)+tuple(map(ex,(b.HI,b.LO,b.MID))); sel="linear-gradient(to bottom, %s, %s)"%(ex(b.SEL1),ex(b.SEL2)); row="linear-gradient(to bottom, #70a6f4, #4882e6)"
    # Colours: classic names for every app, the named ones libadwaita reads for GTK 4
    C=dict(theme_bg_color="#e8e8e8",theme_fg_color=ink,theme_base_color="#ffffff",theme_text_color=ink,theme_selected_bg_color="#3875d7",theme_selected_fg_color="#ffffff",insensitive_bg_color="#e8e8e8",insensitive_fg_color="#9a9a9a",borders="#b0b0b0",
      window_bg_color="#e8e8e8",window_fg_color=ink,view_bg_color="#ffffff",view_fg_color=ink,accent_bg_color="#3875d7",accent_color="#1450c8",accent_fg_color="#ffffff",headerbar_bg_color=MID,headerbar_fg_color=ink,headerbar_backdrop_color="#f0f0f0",sidebar_bg_color="#dfe3ea",sidebar_fg_color=ink,card_bg_color="#ffffff",card_fg_color=ink,popover_bg_color="#f6f6f6",popover_fg_color=ink,dialog_bg_color="#e8e8e8",dialog_fg_color=ink)
    out+=["@define-color %s %s;"%x for x in C.items()]
    if v==4: R(":root","".join("--%s: %s; "%(k.replace("_","-"),x) for k,x in C.items() if not k.startswith(("theme","insens","borders")))+"--window-radius: 5px;")
    R("window.background, dialog, messagedialog" if v==3 else "window.background","background-color: #e8e8e8; color: %s;"%ink)
    # Push buttons
    n="button"+B
    R(n,push+"color: %s; text-shadow: none; -gtk-icon-shadow: none; padding-top: 2px; padding-bottom: 2px; transition: none;"%ink)
    R(n+":hover",push+"color: %s;"%ink); R(n+":backdrop",idle+"color: #555;")
    for s in(".suggested-action",".default"):
        R(n+s,blue+"color: #0a1430;"); R(n+s+":hover",blue+"color: #0a1430;"); R(n+s+":backdrop",idle+"color: #555;")
    for s in(":active",":checked",":checked:hover",".suggested-action:active"): R(n+s,down+"color: #0a1430;")
    R(n+":checked:backdrop",idle+"color: %s; background-color: #d4d4d4;"%ink)
    for s in(":disabled",":disabled:backdrop",".suggested-action:disabled"): R(n+s,idle+"color: #9a9a9a;"+b.night(""," opacity: 0.55;"))
    R(n+".destructive-action","color: #a01010;")
    g="background-image: linear-gradient(to bottom, #ffffff, #e6e6e6); background-color: transparent; border-color: #8c8c8c; box-shadow: none; color: %s;"%ink
    R("button.circular:not(.flat):not(.osd):not(.titlebutton)",g); R("button.circular:not(.flat):not(.osd):not(.titlebutton):active","background-image: linear-gradient(to bottom, #d0d0d0, #bcbcbc);")
    R("button.flat:hover:not(.titlebutton)","background-image: none; background-color: alpha(black, 0.08); border-color: transparent; box-shadow: none;")
    R("button.flat:active:not(.titlebutton), button.flat:checked:not(.titlebutton)","background-image: none; background-color: alpha(black, 0.18); border-color: transparent; box-shadow: none;")
    # Text fields
    e="entry:not(.flat)"; sp="spinbutton:not(.vertical):not(.flat)"; fw=":focus" if v==3 else ":focus-within"
    for x in(e,sp):
        R(x,field+"border-radius: 0; color: %s; min-height: 24px; outline: none;"%ink); R(x+":backdrop",field+"color: #555;"); R(x+fw,foc+"outline: none;"); R(x+":disabled",field+"color: #9a9a9a;")
    R("spinbutton > entry:not(.flat), "*(v==3)+"spinbutton > text",OFF+"background: none; box-shadow: none; border: none;")
    R(sp+" > button"+B,OFF+"background-image: linear-gradient(to bottom, #ffffff, #e6e6e6); border: none; border-left: 1px solid #b8b8b8; border-radius: 0; margin: 2px 0; padding: 0 2px;")
    R(sp+" > button"+B+":active","background-image: linear-gradient(to bottom, #d0d0d0, #bcbcbc);")
    R("searchbar entry, entry.search"+(", headerbar entry"),"border-radius: 3px;")
    # Check boxes and radio buttons
    for w,t in(("check","CheckBox_CheckBox"),("radio","RadioButton_RadioButton")):
        q=":not(menuitem):not(.menu)"
        for st,x in((":not(:checked):not(:indeterminate)","0"),(":not(:checked):not(:indeterminate):active","st2"),(":checked","v1"),(":checked:active","v1_st2"),(":indeterminate","v2"),(":checked:backdrop","v1_ps1"),(":indeterminate:backdrop","v2_ps1"),(":not(:checked):not(:indeterminate):backdrop","ps1")):
            f="%s-%s"%(w,x); save(f,T("%s_Regular__%s"%(t,x)))
            m=", ".join("%s%s%s"%(o,w,st) for o in("checkbutton ","radiobutton ","treeview.view ","treeview.view.","columnview ","list "))
            R(m,'min-width: 18px; min-height: 18px; padding: 0; border-color: transparent; border-width: 0; background-color: transparent; background-image: url("assets/%s.png"); background-size: 18px 18px; background-repeat: no-repeat; background-position: center; box-shadow: none; -gtk-icon-source: none; transition: none; outline: none;'%f)
        R("checkbutton > %s:disabled"%w,"opacity: 0.5;")
    # Sliders, progress bars, switches, scroll bars
    kn=save("knob",cl("Slider_SliderKnob_Regular_Horizontal__0")); save("knob-pressed",cl("Slider_SliderKnob_Regular_Horizontal__st2"))
    knob='background-color: transparent; background-image: url("assets/knob.png"); background-size: %gpx %gpx; background-repeat: no-repeat; background-position: center; border: none; box-shadow: none; '%(kn.w/2,kn.h/2)
    R("scale trough","min-height: 5px; min-width: 5px; border: 1px solid #6e6e6e; background-color: #9a9a9a; background-image: none; border-radius: 3px;")
    R("scale trough > highlight, scale trough highlight","border: none; margin: 0; min-width: 0; min-height: 0; background-image: linear-gradient(to bottom, %s, %s); border-radius: 3px;"%(ex(b.AQ1),ex(b.AQ2)))
    for s in("scale trough > slider","scale trough > slider:hover","scale trough > slider:backdrop"): R(s,knob+"min-width: 18px; min-height: 18px; margin: -8px; outline: none;")
    R("scale trough > slider:active",'background-image: url("assets/knob-pressed.png");')
    fi=T("ProgressIndicatorBar_Fill_Regular__0"); save("progress",fi.crop(8,2,32,fi.h-4)); fi=T("ProgressIndicatorBar_Fill_Regular__ps1"); save("progress-backdrop",fi.crop(8,2,32,fi.h-4))
    R("progressbar.horizontal > trough, progressbar > trough","min-height: 12px; border: 1px solid #7c7c7c; border-radius: 3px; background-color: transparent; background-image: linear-gradient(to bottom, #a8a8a8, #d6d6d6);")
    R("progressbar.horizontal > trough > progress, progressbar > trough > progress",'min-height: 12px; border: none; border-radius: 2px; margin: 0; background-color: transparent; background-image: url("assets/progress.png"); background-size: 16px 100%; background-repeat: repeat-x; box-shadow: none;')
    R("progressbar > trough > progress:backdrop",'background-image: url("assets/progress-backdrop.png");')
    R("progressbar.vertical > trough","min-width: 12px; min-height: 0; background-image: linear-gradient(to right, #a8a8a8, #d6d6d6);"); R("progressbar.vertical > trough > progress","min-width: 12px; min-height: 0; background-size: auto; background-image: linear-gradient(to right, #a6cdf8, #4da5f3 50%, #a5dcff);")
    R("switch","border: 1px solid #8c8c8c; border-radius: 14px; background-image: linear-gradient(to bottom, #b4b4b4, #dcdcdc); background-color: transparent; color: transparent;")
    R("switch:checked","border-color: #3a68a8; background-image: linear-gradient(to bottom, %s, #74b4fa); color: transparent;"%ex(b.AQ2)); R("switch:backdrop:checked","background-image: linear-gradient(to bottom, #a4b0c4, #c4ccda);")
    R("switch > slider, switch:checked > slider","border: 1px solid #8c8c8c; border-radius: 50%; background-image: linear-gradient(to bottom, #ffffff, #e2e2e2); background-color: white; box-shadow: none;")
    R("scrollbar, scrollbar > range > trough","background-color: transparent; border: none; box-shadow: none;" )
    R("scrollbar "+("slider" if v==3 else "> range > trough > slider"),"min-width: 7px; min-height: 7px; margin: 0; border: 2px solid transparent; border-radius: 8px; background-clip: padding-box; background-color: rgba(0,0,0,0.42);")
    R("scrollbar "+("slider" if v==3 else "> range > trough > slider")+":hover","background-color: rgba(0,0,0,0.6);")
    # Title bars and traffic lights
    hb="headerbar" if v==4 else "headerbar, .titlebar:not(headerbar)"
    R(hb,"min-height: 40px; padding: 0 7px; color: %s; background-color: %s; background-image: linear-gradient(to bottom, %s, %s); border: none; border-bottom: 1px solid #6e6e6e; box-shadow: inset 0 1px rgba(255,255,255,0.75); text-shadow: 0 1px rgba(255,255,255,0.7);"%(ink,MID,HI,LO))
    R(", ".join(x+":backdrop" for x in hb.split(", ")),"color: #8c8c8c; background-color: #f0f0f0; background-image: linear-gradient(to bottom, #f7f7f7, #ececec); border-bottom-color: #b4b4b4;")
    R("headerbar .title, windowtitle .title","font-weight: normal;")
    for bar in("headerbar","toolbar",".toolbar","actionbar"):
        x="%s button%s"%(bar,B)
        R(x,tb+"color: %s; margin-top: 4px; margin-bottom: 4px; min-height: 18px;"%ink); R(x+":hover",tb+"color: %s;"%ink); R(x+":backdrop",tbi+"color: #8c8c8c;"); R(x+":active",tbd+"color: %s;"%ink); R(x+":checked",tbo+"color: white; text-shadow: none;"); R(x+":checked:backdrop",tboi+"color: #6c6c6c;"); R(x+":disabled",tbi+"color: #a0a0a0;")
        R("%s button%s.suggested-action"%(bar,B),blue+"color: #0a1430;")
        R("%s %s"%(bar,e),"min-height: 20px; margin-top: 5px; margin-bottom: 5px;")
    R("toolbar, .toolbar, actionbar > revealer > box","background-image: none; background-color: #dcdcdc; border-color: #b0b0b0;")
    L="WindowFrame_WindowControlButtons_Regular__"; J=lambda *a:"_".join(x for x in a if x) or "0"
    for c,q in(("close",""),("minimize","d1"),("maximize","d2")):
        s=("button.titlebutton.%s" if v==3 else "windowcontrols > button.%s")%c
        for st,i in(("",J(q)),(":backdrop",J("ps1",q)),(":hover",J("st1",q)),(":active",J("st2",q)),(":backdrop:hover",J("st1","ps1",q))):
            f="light-%s-%s"%(c,i); save(f,T(L+i)); im='background-color: transparent; background-image: url("assets/%s.png"); background-size: 16px 16px; background-repeat: no-repeat; background-position: center; border: none; border-image: none; box-shadow: none; '%f
            R("headerbar %s%s%s"%(s,st,", .titlebar %s%s"%(s,st) if v==3 else ""),im+"min-width: 16px; min-height: 16px; padding: 0; margin: 0 2px; outline: none;")
        for h in("headerbar",)+((".titlebar",) if v==3 else ()): R("%s %s > image, %s %s image"%(h,s,h,s),"opacity: 0; background: none; box-shadow: none; padding: 0; min-width: 0; min-height: 0; -gtk-icon-size: 1px;" if v==4 else "opacity: 0; padding: 0;")
    if v==3:
        R("decoration","border-radius: 5px 5px 0 0; box-shadow: 0 18px 40px rgba(0,0,0,0.6), 0 0 0 1px rgba(0,0,0,0.28); margin: 24px;"); R("decoration:backdrop","box-shadow: 0 8px 18px rgba(0,0,0,0.4), 0 0 0 1px rgba(0,0,0,0.2);"); R("window.csd > headerbar, window.csd > .titlebar, headerbar:first-child","border-radius: 5px 5px 0 0;")
        R("window.maximized decoration, window.fullscreen decoration, window.tiled decoration","border-radius: 0; box-shadow: none;")
    else: R("window.csd:not(.maximized):not(.fullscreen)","border-radius: 5px 5px 2px 2px; box-shadow: 0 18px 40px rgba(0,0,0,0.6), 0 0 0 1px rgba(0,0,0,0.28);"); R("window.csd:backdrop:not(.maximized):not(.fullscreen)","box-shadow: 0 8px 18px rgba(0,0,0,0.4), 0 0 0 1px rgba(0,0,0,0.2);")
    # Menus and popovers
    item="menuitem" if v==3 else "popover.menu modelbutton"
    if v==3:
        R("menu, .menu, .context-menu","background-color: #f6f6f6; border: 1px solid rgba(0,0,0,0.22); border-radius: 5px; padding: 4px 0;"); R("menuitem","padding: 3px 14px; color: %s; border-radius: 0;"%ink); R("menubar","background-image: linear-gradient(to bottom, %s, #c8c8c8); box-shadow: none; color: %s;"%(MID,ink))
        R("menu > menuitem:hover, .menu > menuitem:hover, menubar > menuitem:hover","background-color: transparent; background-image: %s; color: white; box-shadow: none; border: none;"%sel)
        R("popover.background","background-color: #f6f6f6; border: 1px solid rgba(0,0,0,0.25); border-radius: 5px;"); R("popover.background modelbutton:hover","background-image: %s; color: white; border-radius: 0;"%sel)
    else:
        R("popover > contents","background-color: #f6f6f6; border: 1px solid rgba(0,0,0,0.25); border-radius: 5px;"); R("popover.menu > contents","padding: 4px 0;"); R(item,"border-radius: 0; min-height: 22px; padding: 1px 14px;"); R(item+":hover, "+item+":selected","background-color: transparent; background-image: %s; color: white;"%sel)
    R("tooltip"+(".background" if v==3 else " > contents"),"background-color: #fafafa; background-image: none; color: %s; border: 1px solid rgba(0,0,0,0.25); border-radius: 2px; box-shadow: none; text-shadow: none;"%ink); R("tooltip label, tooltip *","color: %s;"%ink)
    # Lists, headers, selections
    pick=["treeview.view:selected","iconview:selected","row:selected","list > row:selected"]+(["columnview > listview > row:selected","gridview > child:selected"] if v==4 else ["flowbox flowboxchild:selected"])
    for s in pick: R("%s, %s:focus"%(s,s),"background-color: #5c94ed; background-image: %s; color: white;"%("none" if "view:" in s or "child" in s else row)); R(s+":backdrop","background-color: #96a5be; background-image: none; color: white;")
    R("selection, *:selected > selection, entry selection, textview text selection","background-color: #b4d5fe; color: %s;"%ink)
    h="treeview.view header button"+B+(", columnview.view > header > button" if v==4 else "")
    for s,c1,c2 in(("","#ffffff","#f0f0f0"),(":hover","#ffffff","#f0f0f0"),(":active","#d6d6d6","#c8c8c8"),(":backdrop","#ffffff","#f6f6f6")): R(", ".join(x+s for x in h.split(", ")),OFF+"background-image: linear-gradient(to bottom, %s, %s); border: none; border-right: 1px solid #c4c4c4; border-bottom: 1px solid #b2b2b2; border-radius: 0; color: %s; font-weight: normal; padding: 1px 6px; min-height: 18px; margin: 0;"%(c1,c2,ink))
    # Tabs: white segments, blue when selected
    tab="notebook > header"; R(tab,"background-color: transparent; background-image: none; border: none; box-shadow: none; padding: 4px;"); R(tab+".top > tabs, "+tab+".bottom > tabs","margin: 0;")
    for s,t in(("",push),(":hover",push),(":backdrop",idle),(":checked",down),(":checked:backdrop",idle)):
        R(", ".join("%s.%s > tabs > tab%s"%(tab,p,s) for p in("top","bottom","left","right")),t+"min-height: 18px; margin: 0; padding: 2px 12px; border: 1px solid transparent; color: %s;"%("#0a1430" if s==":checked" else ink))
    R("notebook > stack","background-color: transparent;"); R("frame > border"if v==3 else "frame","border-color: #b8b8b8; border-radius: 0;"); R("stackswitcher.linked > button","margin: 0;")
    css="/* Generated by build.py (gtk.py). */\n"+"\n".join(out)+"\n"; css=b.night(css,dark_css(css) if b.night(0,1) else 0) .replace("~~","rgba").replace("~","#"); base="themes/%s/gtk-%d.0/"%(b.ID,v)
    b.wr(base+"widgets.css",css)
    b.wr(base+"gtk.css",'@import url("%s");\n@import url("widgets.css");\n'%("resource:///org/gtk/libgtk/theme/Adwaita/gtk-contained%s.css"%b.night("","-dark") if v==3 else "resource:///org/gtk/libgtk/theme/Default/Default-%s.css"%b.night("light","dark")))
