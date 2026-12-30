"""Icon theme and global theme package for build.py."""
import os,re,glob,json,shutil,subprocess,sys
from concurrent.futures import ThreadPoolExecutor
APPS={"system-file-manager org.kde.dolphin dolphin":"Finder","systemsettings org.kde.systemsettings preferences-system":"System_Preferences_PrefApp","plasmadiscover org.kde.discover system-software-install muondiscover":"App_Store",
"firefox firefox-esr":"Other_Icons_Firefox_24_firefox","web-browser internet-web-browser applications-internet org.kde.falkon org.kde.konqueror konqueror":"Safari_compass","gwenview org.kde.gwenview":"Preview_Preview","okular org.kde.okular":"iBook_iBooksAppIcon","ark org.kde.ark":"BetterZip_BetterZip",
"kate org.kde.kate accessories-text-editor text-editor":"TextEdit_Edit","accessories-calculator kcalc org.kde.kalk":"Calculator","office-calendar korganizer org.kde.merkuro.calendar org.kde.kalendar":"Calendar_App",
"kaddressbook office-address-book x-office-address-book org.kde.merkuro.contact":"Contacts_Contacts","kmail internet-mail org.kde.kmail2 thunderbird":"Mail_Mail","accessories-dictionary goldendict":"Dictionary",
"elisa org.kde.elisa juk amarok multimedia-audio-player":"iTunes_iTunes","dragonplayer org.kde.dragonplayer haruna multimedia-video-player mpv":"QuickTime_Player_QuickTimePlayerX","kamoso org.kde.kamoso camera-web":"Photobooth_PhotoBooth",
"skanlite org.kde.skanlite scanner":"ImageCapture","font-viewer kfontview preferences-desktop-font preferences-desktop-font-installer":"Font_Book_appicon","timemachine kup org.kde.kup deja-dup preferences-system-time-machine":"TimeMachine",
"knights org.kde.knights gnome-chess":"Chess_Chess","knotes org.kde.knotes":"Stickies","internet-chat org.kde.neochat telegram":"Messages_Messages","map-globe marble org.kde.marble":"maps","xorg":"X11","transmission transmission-qt ktorrent org.kde.ktorrent":"Transmission_Transmission",
"launchpad view-app-grid":"Launchpad","mission-control":"Mission_Control","preferences-desktop-screensaver":"System_Preferences_ScreenSaverIcon","calibre foliate org.kde.arianna":"iBook_iBooksAppIcon","facetime linphone":"FaceTime","tasks org.kde.zanshin":"Reminders_Reminders","notes kwrite org.kde.kwrite":"Notes_Notes","dashboard":"Dashboard"}
PLACES={"folder inode-directory":"GenericFolderIcon","folder-open":"OpenFolderIcon","user-home folder-home":"UsersFolderIcon","user-desktop folder-desktop":"DesktopFolderIcon","folder-documents folder-text":"DocumentsFolderIcon","folder-download folder-downloads":"DownloadsFolder",
"folder-videos folder-video":"MovieFolderIcon","folder-pictures folder-image folder-images":"PicturesFolderIcon","folder-publicshare folder-public":"PublicFolderIcon","folder-applications":"ApplicationsFolderIcon","folder-development folder-projects":"DeveloperFolderIcon","folder-remote folder-network network-workgroup":"GenericSharepoint",
"folder-saved-search folder-smart":"SmartFolderIcon","folder-system":"SystemFolderIcon","folder-library":"LibraryFolderIcon","folder-html folder-sites":"SitesFolderIcon","folder-utilities applications-utilities":"UtilitiesFolder","folder-group":"GroupFolder"}
MIMES={"text-plain text-x-generic unknown":"TextEdit_txt","text-html":"TextEdit_html","application-rtf text-rtf":"TextEdit_rtf","application-pdf":"Preview_pdf","image-png":"Preview_png","image-jpeg":"Preview_jpeg","image-gif":"Preview_gif","image-tiff":"Preview_tiff","image-bmp":"Preview_bmp","image-x-icon image-vnd.microsoft.icon":"Preview_ico",
"image-x-psd image-vnd.adobe.photoshop":"Preview_psd","image-x-eps application-postscript":"Preview_eps","image-x-generic":"Preview_Preview","video-x-generic":"QuickTime_Player_Movie","video-mp4":"QuickTime_Player_MPEG-4","video-mpeg":"QuickTime_Player_MPEG","video-x-msvideo":"QuickTime_Player_AVI","video-quicktime":"QuickTime_Player_QuickTime_Movie",
"audio-x-generic":"QuickTime_Player_Audio","audio-mpeg audio-mp3":"iTunes_iTunes-mp3","audio-x-wav audio-wav":"iTunes_iTunes-wav","audio-mp4 audio-aac":"iTunes_iTunes-mpeg4","audio-x-mpegurl":"iTunes_iTunes-playlist","application-zip":"BetterZip_Zip","application-x-tar":"BetterZip_Tar","application-gzip application-x-gzip":"BetterZip_GZ","application-x-compressed-tar":"BetterZip_TGZ",
"application-x-bzip application-x-bzip2":"BetterZip_BZ2","application-x-bzip-compressed-tar application-x-bzip2-compressed-tar":"BetterZip_TBZ","application-x-7z-compressed":"BetterZip_7Z","application-x-rar application-vnd.rar":"BetterZip_RAR","application-x-xar":"BetterZip_XAR","package-x-generic application-x-archive":"BetterZip_Plain",
"font-x-generic application-x-font-ttf font-ttf":"Font_Book_ttf","application-x-font-otf font-otf":"Font_Book_otf","font-collection":"Font_Book_ttc","text-calendar":"Calendar_ics","text-vcard text-x-vcard":"Contacts_vCard","application-x-bittorrent":"Transmission_TransmissionDocument","application-epub+zip":"iBook_iBooksBookIcon","application-xml text-xml":"Other_Icons_Sublime_Text_2_XML",
"text-css":"Other_Icons_Sublime_Text_2_CSS","application-javascript text-javascript":"Other_Icons_Sublime_Text_2_JS","application-json":"Other_Icons_Sublime_Text_2_JS","text-x-python":"Other_Icons_Sublime_Text_2_PYTHON","application-x-shellscript text-x-script":"Other_Icons_Sublime_Text_2_SHELL","text-x-csrc":"Other_Icons_Sublime_Text_2_C","text-x-c++src":"Other_Icons_Sublime_Text_2_C++","text-x-java":"Other_Icons_Sublime_Text_2_JAVA",
"text-markdown":"Other_Icons_Sublime_Text_2_MARKDOWN","application-sql":"Other_Icons_Sublime_Text_2_SQL","application-x-ruby":"Other_Icons_Sublime_Text_2_RUBY","application-x-php":"Other_Icons_Sublime_Text_2_PHP","application-yaml":"Other_Icons_Sublime_Text_2_YAML","text-x-makefile":"Other_Icons_Sublime_Text_2_MAKEFILE","application-x-cue application-x-cd-image":"DVDPlayer_DVD"}
DEVS={"media-optical media-optical-dvd":"DVDPlayer_DVD"}
SIZES={16:(16,20),32:(21,36),64:(37,72),128:(73,160),256:(161,512)}
def icons():
    import build as b
    shutil.rmtree(b.OUT+"/icons/"+b.ID,ignore_errors=True)   # icons dropped from the list must not linger
    base=b.mk("icons/"+b.ID); src=b.ROOT+"/assets/icons-png/"; jobs=[]; missing=[]
    # Anything dropped into assets/drop-in/icons/<icon-name>.png wins over the pack
    # src/icons/*.svg are our own drawings for what the pack lacks
    own={}
    for f in glob.glob(b.ROOT+"/src/icons/*.svg"):
        n=os.path.splitext(os.path.basename(f))[0]; own[n]="/tmp/%s-%d.png"%(n,os.getpid()); subprocess.run(["rsvg-convert","-w","512","-h","512","-o",own[n],f],check=True)
    # The pack has no Music folder: press a note into the plain one
    big=max(glob.glob(glob.escape(src+"Folders_GenericFolderIcon")+"/*.png"),key=lambda f:int(os.path.basename(f)[:-4])); own["folder-music"]="/tmp/folder-music-%d.png"%os.getpid()
    note='<g transform="translate(0 %d)" fill="none" stroke="%s" stroke-opacity="%s"><path d="M212 366V214l112-26v152" stroke-width="15"/><path d="M212 222l112-26v22l-112 26z" stroke-width="15" stroke-linejoin="round" fill="%s" fill-opacity="%s"/><g fill="%s" fill-opacity="%s" stroke="none"><ellipse cx="188" cy="368" rx="32" ry="24"/><ellipse cx="300" cy="342" rx="32" ry="24"/></g></g>'
    svg='<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512"><g opacity=".55">%s</g><g opacity=".62">%s</g></svg>'%(note%(4,"#fff",1,"#fff",1,"#fff",1),note%(0,"#3f7da3",1,"#3f7da3",1,"#3f7da3",1))
    subprocess.run(["magick",big,"-resize","512x512","-background","none","svg:-","-composite","PNG32:"+own["folder-music"]],input=svg.encode(),check=True)
    drop={os.path.splitext(os.path.basename(f))[0]:f for f in glob.glob(b.ROOT+"/assets/drop-in/icons/*.png")}
    AL={"folder-music":"folder-music folder-sound","utilities-terminal":"utilities-terminal Alacritty org.kde.konsole konsole terminal","user-trash":"user-trash trash-empty","user-trash-full":"user-trash-full trash-full","drive-harddisk":"drive-harddisk drive-harddisk-root drive-harddisk-system drive-partition","drive-removable-media":"drive-removable-media drive-removable-media-usb drive-removable-media-usb-pendrive drive-harddisk-usb"}
    drop={AL.get(n,n):f for n,f in {**own,**drop}.items()}
    for ctx,tab,pre in(("apps",APPS,""),("places",PLACES,"Folders_"),("mimetypes",MIMES,""),("devices",DEVS,"")):
        for z in SIZES: os.makedirs("%s/%s/%d"%(base,ctx,z),exist_ok=True)
        rows=list(tab.items())
        if ctx=="apps": rows+=[(n,f) for n,f in drop.items() if not n.startswith(("user-trash","folder","drive"))]
        if ctx=="places": rows+=[(n,f) for n,f in drop.items() if n.startswith(("user-trash","folder"))]
        if ctx=="devices": rows+=[(n,f) for n,f in drop.items() if n.startswith("drive")]
        for names,ic in rows:
            have={}
            if not ic.startswith("/"):
                have={int(os.path.basename(f)[:-4]):f for f in glob.glob(glob.escape(src+pre+ic)+"/*.png")}
                if not have: missing.append(ic); continue
            for z in SIZES:
                f=ic if ic.startswith("/") else have.get(z) or have[min((k for k in have if k>z),default=max(have))]
                names_=names.split(); o="%s/%s/%d/%s.png"%(base,ctx,z,names_[0])
                if have.get(z): shutil.copy(f,o)
                else: jobs.append((f,z,o))
                for a in names_[1:]:
                    l="%s/%s/%d/%s.png"%(base,ctx,z,a)
                    if os.path.lexists(l): os.unlink(l)
                    os.symlink(names_[0]+".png",l)
    if missing: raise SystemExit("icon sources missing: %s"%missing)
    with ThreadPoolExecutor(6) as ex: list(ex.map(lambda j:subprocess.run(["magick",j[0],"-resize","%dx%d"%(j[1],j[1]),"-strip","PNG32:"+j[2]],check=True),jobs))
    sys.path.insert(0,b.ROOT+"/tools"); from foldercolors import tint; tint(base+"/places",205,("blue",))
    # KDE maps unknown audio-*, video-*, ... names to file type icons before trying Breeze, so carry Breeze's own copies
    import re; extra=[]
    for f in glob.glob("/usr/share/icons/breeze/*/*/*.svg"):
        c,z,n=f.split("/")[-3:]
        if "@" not in z and c=="preferences" and not os.path.exists("%s/apps/32/%s.png"%(base,n[:-4])) or "@" not in z and c in("actions","status","devices","emblems") and re.match(r"(audio|video|image|text|application|package|font|inode|message|x-content|model|multipart)-",n):
            d="%s/breeze-%s"%(c,z); os.makedirs(base+"/"+d,exist_ok=True); shutil.copy(f,base+"/"+d+"/"+n); extra.append(d)
    extra=sorted(set(extra)); assert extra,"Breeze icons not found"
    for f in own.values(): os.unlink(f)
    # The apple in the menu bar
    os.makedirs(base+"/apps/scalable",exist_ok=True); import preficons
    svg='<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="-1.600 -1.600 27.200 27.200"><defs><style type="text/css" id="current-color-scheme">.ColorScheme-Text{color:#1a1a1a;}</style></defs><path class="ColorScheme-Text" style="fill:currentColor" d="%s"/></svg>'%preficons.APPLE
    for n in("start-here-cupertino",): open("%s/apps/scalable/%s.svg"%(base,n),"w").write(svg)
    C=dict(apps="Applications",places="Places",mimetypes="MimeTypes",devices="Devices"); dirs=["%s/%d"%(c,z) for c in C for z in SIZES]
    t="[Icon Theme]\nName=%s\nComment=Aqua icons, with Breeze for anything missing\nInherits=breeze,hicolor\nDirectories=%s,apps/scalable\nFollowsColorScheme=true\nDesktopDefault=48\nToolbarDefault=16\nMainToolbarDefault=16\nSmallDefault=16\nPanelDefault=48\nDialogDefault=32\n"%(b.NAME,",".join(dirs+extra))
    for d in dirs: c,z=d.split("/"); lo,hi=SIZES[int(z)]; t+="\n[%s]\nSize=%s\nMinSize=%d\nMaxSize=%d\nContext=%s\nType=Scalable\n"%(d,z,lo,hi,C[c])
    for d in extra: c,z=d.split("/breeze-"); t+="\n[%s]\nSize=%s\nContext=%s\nType=Fixed\n"%(d,z,dict(actions="Actions",status="Status",devices="Devices",emblems="Emblems",preferences="Categories")[c])
    open(base+"/index.theme","w").write(t+"\n[apps/scalable]\nSize=22\nMinSize=8\nMaxSize=512\nContext=Applications\nType=Scalable\n")
def startup(out,sound,root):
    """startup.py and startup.wav, for the login screen (login/) and for the desktop (startup/). The Windows 7 skin uses this too"""
    shutil.rmtree(out+"/startup",ignore_errors=True)
    for d in("login","startup"):
        os.makedirs(out+"/"+d,exist_ok=True); shutil.copy(root+"/tools/startup.py",out+"/"+d+"/"); shutil.copyfile(sound,out+"/"+d+"/startup.wav")
    shutil.copy(root+"/src/shell/startupsound.conf",out+"/startup/"); shutil.copy(root+"/src/shell/koroui-startup.service",out+"/login/")

def package():
    import build as b
    p="plasma/look-and-feel/"+b.LNF; shutil.copytree(b.ROOT+"/src/look-and-feel",b.OUT+"/"+p,dirs_exist_ok=True)
    b.wr(p+"/metadata.json",b.META(b.LNF,"","Aqua desktop with a menu bar and a glass dock",KPackageStructure="Plasma/LookAndFeel",**{"X-Plasma-APIVersion":"2"}))
    import preficons,sys; from art import hexmap,tone,ink
    os.makedirs(b.OUT+"/"+p+"/contents/splash/images",exist_ok=True)
    b.wr("color-schemes/%s.colors"%b.ID,b.COLORS); open(b.OUT+"/"+p+"/contents/splash/images/apple.svg","w").write(preficons.apple("#1c1c1c","#1c1c1c"))
    # Apple menu, System Preferences and app settings
    shutil.rmtree(b.OUT+"/plasma/plasmoids",ignore_errors=True)
    shutil.copytree(b.ROOT+"/src/dock",b.OUT+"/plasma/plasmoids/org.cupertinosurf.dock")
    shutil.copytree(b.ROOT+"/src/volumes",b.OUT+"/plasma/plasmoids/org.cupertinosurf.volumes")
    g_=b.OUT+"/plasma/plasmoids/org.koroui.gauges"; shutil.copytree(b.ROOT+"/../../widgets/gauges",g_); shutil.copy(b.ROOT+"/src/gauges/Face.qml",g_+"/contents/ui/")
    import sounds; sounds.build(b.OUT+"/sounds/"+b.ID,b.NAME)
    A=b.OUT+"/icons/CupertinoSurf/apps/scalable"; preficons.build(A); preficons.apps(A)
    L=b.OUT+"/login"; shutil.rmtree(L,ignore_errors=True); preficons.login(L); shutil.copy(b.ROOT+"/src/login/Main.qml",L)
    # The chime of a starting Mac: yours if you have one, otherwise ours. The login screen and the desktop look for it here
    chime=b.ROOT+"/assets/drop-in/startup.wav"; startup(b.OUT,chime if os.path.exists(chime) else b.OUT+"/sounds/%s/stereo/desktop-login.wav"%b.ID,b.ROOT)
    # Shut down dialog, volume pop-up and the files that point Plasma to them
    X=b.OUT+"/extras"; shutil.rmtree(X,ignore_errors=True); sh=X+"/plasma/shells/org.cupertinosurf.shell"
    shutil.copytree(b.ROOT+"/src/logout",sh); preficons.dialogs(sh+"/contents/logout"); b.wr("extras/plasma/shells/org.cupertinosurf.shell/metadata.json",b.META("org.cupertinosurf.shell","","Only used for the shut down dialog and the lock screen",KPackageStructure="Plasma/Shell",**{"X-Plasma-APIVersion":"2"}))
    shutil.copytree(b.ROOT+"/src/osd",X+"/cupertino-surf/qml"); shutil.copy(b.OUT+"/osd/bezel.svg",X+"/cupertino-surf/qml/org/kde/plasma/workspace/osd/"); os.makedirs(X+"/dbus-1/services"); shutil.copy(b.ROOT+"/src/shell/org.kde.LogoutPrompt.service",X+"/dbus-1/services/")
    os.makedirs(X+"/systemd/user/plasma-plasmashell.service.d"); shutil.copy(b.ROOT+"/src/shell/plasmashell.conf",X+"/systemd/user/plasma-plasmashell.service.d/cupertino-surf.conf")
    lk=sh+"/contents/lockscreen"; preficons.login(lk)
    for f in("apple.svg","shutdown.svg","restart.svg"): os.unlink(lk+"/"+f)
    shutil.copytree(b.ROOT+"/src/spotlight",b.OUT+"/plasma/plasmoids/org.cupertinosurf.spotlight",dirs_exist_ok=True); preficons.glyphs(A)
    shutil.copytree(b.ROOT+"/src/applemenu",b.OUT+"/plasma/plasmoids/org.cupertinosurf.applemenu",dirs_exist_ok=True)
    # System Preferences: its window is compiled; without a compiler or on another computer the package brings it
    prefs=b.OUT+"/apps/preferences"; shutil.copytree(b.ROOT+"/src/preferences",prefs,dirs_exist_ok=True); shutil.copytree(b.ROOT+"/../../widgets/compiz/page",prefs,dirs_exist_ok=True)
    for f in("main.cpp","build.sh"): os.unlink(prefs+"/"+f)
    if shutil.which("g++") and subprocess.run(["bash",b.ROOT+"/src/preferences/build.sh",prefs+"/koroui-preferences"]).returncode: print("System Preferences could not be compiled; a simple window opens instead.")
    for d in("konsole","kxmlgui5","yakuake"): shutil.copytree(b.ROOT+"/src/apps/"+d,b.OUT+"/apps/"+d,dirs_exist_ok=True)
    shutil.copytree(b.ROOT+"/src/fonts",b.OUT+"/apps/fonts/cupertino-surf",dirs_exist_ok=True)
    # Yakuake's pictures in dark
    K=b.OUT+"/apps/yakuake/skins/cupertinosurf"
    for d in("title","tabs"):
        shutil.rmtree(K+"/%s-dark"%d,ignore_errors=True); os.makedirs(K+"/%s-dark"%d)
        for f in glob.glob(K+"/%s/*.svg"%d):
            t=open(f).read()
            if "quit" not in f:
                t=re.sub(r'(stop-color|rect [^>]*fill)="(#[0-9a-f]{6})"',lambda m:'%s="%s"'%(m[1],hexmap(tone,m[2])),t); t=re.sub(r'(stroke|g fill)="(#[0-9a-f]{3,6})"',lambda m:'%s="%s"'%(m[1],hexmap(ink,m[2])),t)
            open(K+"/%s-dark/%s"%(d,os.path.basename(f)),"w").write(t)
    # Cube between desktops
    e="kwin/effects/cupertinosurf_cube"; shutil.rmtree(b.OUT+"/"+e,ignore_errors=True); shutil.copytree(b.ROOT+"/../../widgets/cube",b.OUT+"/"+e)
    e="kwin/effects/koroui_dodge"; shutil.rmtree(b.OUT+"/"+e,ignore_errors=True); shutil.copytree(b.ROOT+"/../../widgets/dodge",b.OUT+"/"+e)
    # App switcher
    t="kwin/tabbox/"+b.ID; shutil.copytree(b.ROOT+"/src/tabbox",b.OUT+"/"+t,dirs_exist_ok=True)
    b.wr(t+"/metadata.json",b.META(b.ID,"","Dark row of large icons",KPackageStructure="KWin/WindowSwitcher"))
    # Pictures for the lists in System Settings
    v=b.OUT+"/"+p+"/contents/previews"; os.makedirs(v,exist_ok=True)
    spin="".join('<rect x="298.5" y="222" width="3" height="9" rx="1.5" fill="#555" opacity="%g" transform="rotate(%d 300 238)"/>'%(.15+.7*i/12,i*30) for i in range(12))
    subprocess.run(["rsvg-convert","-o",v+"/spin.png"],input=('<svg xmlns="http://www.w3.org/2000/svg" width="600" height="338"><rect width="600" height="338" fill="#dfdfdf"/>%s</svg>'%spin).encode(),check=True)
    subprocess.run(["rsvg-convert","-w","80","-h","80","-o",v+"/apple.png",b.OUT+"/"+p+"/contents/splash/images/apple.svg"],check=True)
    subprocess.run(["magick",v+"/spin.png","(",v+"/apple.png","-channel","A","-evaluate","multiply","0.62","+channel",")","-gravity","center","-geometry","+0-30","-composite",v+"/splash.png"],check=True); os.unlink(v+"/spin.png"); os.unlink(v+"/apple.png")
    shot=b.ROOT+"/preview/desktop.png"
    if os.path.exists(shot): subprocess.run(["magick",shot,"-resize","600x",v+"/preview.png"],check=True); shutil.copy(shot,v+"/fullscreenpreview.png")
    # The dark global theme: the same package with other names and a dark start picture
    dk="plasma/look-and-feel/org.cupertinosurf.dark"; Q=b.OUT+"/"+dk; shutil.rmtree(Q,ignore_errors=True); shutil.copytree(b.OUT+"/"+p,Q)
    meta=json.load(open(Q+"/metadata.json")); meta["KPlugin"].update(Id="org.cupertinosurf.dark",Name=b.NAME+" Dark",Description="Aqua desktop with a menu bar and a glass dock, in dark"); json.dump(meta,open(Q+"/metadata.json","w"),indent=2)
    t=open(Q+"/contents/defaults").read()
    for a_,b_ in(("widgetStyle=kvantum","widgetStyle=kvantum-dark"),("ColorScheme=CupertinoSurf","ColorScheme=CupertinoSurfDark"),("name=CupertinoSurf","name=CupertinoSurfDark"),("__aurorae__svg__CupertinoSurf","__aurorae__svg__CupertinoSurfDark"),("org.cupertinosurf.desktop","org.cupertinosurf.dark")): assert t.count(a_)==1,a_; t=t.replace(a_,b_)
    open(Q+"/contents/defaults","w").write(t)
    t=open(Q+"/contents/splash/Splash.qml").read(); assert "#dfdfdf" in t and '"#555"' in t; open(Q+"/contents/splash/Splash.qml","w").write(t.replace("#dfdfdf","#1d1d1f").replace('"#555"','"#c8c8c8"'))
    open(Q+"/contents/splash/images/apple.svg","w").write(preficons.apple("#d8d8da","#d8d8da"))
    for f in glob.glob(Q+"/contents/previews/*"): subprocess.run(["magick",f,"-channel","RGB","-brightness-contrast","-45x0","+channel",f],check=True)
    shot=b.ROOT+"/preview/desktop-dark.png"
    if os.path.exists(shot): subprocess.run(["magick",shot,"-resize","600x",Q+"/contents/previews/preview.png"],check=True); shutil.copy(shot,Q+"/contents/previews/fullscreenpreview.png")
    subprocess.run([sys.executable,"-c","import build; build.go_dark(); build.wr('color-schemes/%s.colors'%build.ID,build.COLORS)"],cwd=b.ROOT,check=True)
    # Login background: dark woven linen, used until assets/drop-in/login.* exists
    subprocess.run(["magick","-seed","7","-size","640x360","xc:gray50","+noise","Gaussian","-colorspace","Gray","(","+clone","-motion-blur","0x3+0",")","(","-clone","0","-motion-blur","0x3+90",")","-delete","0","-evaluate-sequence","Mean","-normalize","+level","36%,46%","-fill","#4a5262","-tint","60","-write","mpr:t","+delete","-size","3840x2160","tile:mpr:t","(","-size","3840x2160","radial-gradient:#ffffff-#a4a4a4",")","-compose","multiply","-composite","-depth","8",b.OUT+"/login.png"],check=True)
