"""GTK 3, GTK 4 and libadwaita programs like Windows 7: buttons, fields, progress bars, scroll bars, menus and lists."""
import build as b

INK, EDGE = "#000000", "#707070"


def css(v):
    four = v == 4
    btn = "linear-gradient(to bottom, #f2f2f2, #ebebeb 49%, #dddddd 50%, #cfcfcf)"
    hot = "linear-gradient(to bottom, #eaf6fd, #d9f0fc 49%, #bee6fd 50%, #a7d9f5)"
    down = "linear-gradient(to bottom, #e5f4fc, #c4e5f6 49%, #98d1ef 50%, #68b3db)"
    pick = "linear-gradient(to bottom, #dcebfc, #c1dbfc)"
    bar = "linear-gradient(to bottom, #fbfcfe, #e6eefa 49%, #dae7f5 50%, #dce9f7)"
    names = dict(theme_bg_color="#f0f0f0", theme_fg_color=INK, theme_base_color="#ffffff", theme_text_color=INK, theme_selected_bg_color="#3399ff", theme_selected_fg_color="#000000", borders="#a0a0a0",
                 insensitive_fg_color="#838383", window_bg_color="#f0f0f0", window_fg_color=INK, view_bg_color="#ffffff", view_fg_color=INK, headerbar_bg_color="#dce9f7", headerbar_fg_color=INK, headerbar_backdrop_color="#eef3fa",
                 sidebar_bg_color="#f3f6fb", sidebar_fg_color=INK, sidebar_backdrop_color="#f3f6fb", secondary_sidebar_bg_color="#f3f6fb", card_bg_color="#ffffff", card_fg_color=INK, popover_bg_color="#f0f0f0", popover_fg_color=INK,
                 dialog_bg_color="#ffffff", dialog_fg_color=INK, accent_bg_color="#3399ff", accent_fg_color="#000000", accent_color="#0066cc", destructive_bg_color="#d9674f", destructive_fg_color="#ffffff", success_color="#1a7a1a", warning_color="#8a5a00", error_color="#b01212")
    out = ["/* Made by gtk.py */"] + ["@define-color %s %s;" % x for x in names.items()]
    rule = lambda sel, body: out.append("%s { %s }" % (sel, body))
    font = 'font-family: "Segoe UI", "Noto Sans", sans-serif;'
    rule("window, dialog, popover, tooltip", font)
    rule("window.background, dialog.background, .background", "background-color: #f0f0f0; color: #000;")
    rule("headerbar, .titlebar", "background: %s; color: #000; border-bottom: 1px solid #a0afc3; box-shadow: none; min-height: 32px; padding: 2px 6px; text-shadow: none;" % bar)
    rule("headerbar .title, headerbar .subtitle", "font-weight: normal; color: #000;")
    # A program that draws its own title gets the buttons of the window frame
    ctl = "windowcontrols > button" if four else "headerbar button.titlebutton"
    rule(ctl, "min-width: 26px; min-height: 17px; margin: 0; padding: 0; border-radius: 0 0 4px 4px; border: 1px solid #51647e; background: linear-gradient(to bottom, #dfe9f5, #bccde2 49%, #a2b8d3 50%, #c4d6eb); color: #1b2c44; box-shadow: inset 0 0 0 1px alpha(white,.6);")
    rule(ctl + ":hover", "background: linear-gradient(to bottom, #d5ecfb, #8fc7ee 49%, #3f92d2 50%, #8fdcfa); color: white;")
    rule(ctl + ".close", "min-width: 42px; color: white; background: linear-gradient(to bottom, #e6a99b, #d2705c 49%, #b9341d 50%, #d3694b);")
    rule(ctl + ".close:hover", "background: linear-gradient(to bottom, #fbb3a0, #ef6d50 49%, #d6260a 50%, #fb9a55);")
    # Buttons
    plain = "button:not(.flat):not(.titlebutton):not(.close)" if not four else "button:not(.flat):not(.close)"
    rule("button", "border-radius: 3px; min-height: 21px; padding: 1px 11px; color: #000; text-shadow: none; -gtk-icon-shadow: none; font-weight: normal; transition: 120ms ease;" + (" outline-offset: -4px;"))
    rule(plain, "background: %s; border: 1px solid %s; box-shadow: inset 0 0 0 1px alpha(white,.85);" % (btn, EDGE))
    rule(plain + ":hover", "background: %s; border-color: #3c7fb1;" % hot)
    rule(plain + ":active, " + plain + ":checked", "background: %s; border-color: #2c628b; box-shadow: inset 0 1px 2px alpha(black,.25);" % down)
    rule(plain + ":disabled", "background: #f4f4f4; border-color: #adb2b5; color: #838383;")
    rule(plain + ".suggested-action, " + plain + ".default, " + plain + ":focus-visible" if four else plain + ".suggested-action, " + plain + ".default, " + plain + ":focus", "border-color: #3c7fb1; box-shadow: inset 0 0 0 1px #48d8fb;")
    rule(plain + ".destructive-action", "border-color: #a03423; color: #8c1505;")
    rule("button.flat, headerbar button:not(.titlebutton):not(.suggested-action), toolbar button", "background: transparent; border: 1px solid transparent; box-shadow: none;")
    rule("button.flat:hover, headerbar button:not(.titlebutton):not(.suggested-action):hover, toolbar button:hover", "background: linear-gradient(to bottom, #f8fbfe, #e2edfa 49%, #d3e3f6 50%, #e4effb); border-color: #a9c2dd;")
    rule("button.flat:active, button.flat:checked, toolbar button:checked", "background: linear-gradient(to bottom, #d6e4f3, #c2d5ea); border-color: #8aa9ca;")
    # Fields
    rule("entry, spinbutton" + (", text" if False else ""), "background: #fff; color: #000; border: 1px solid #abadb3; border-top-color: #8e9197; border-radius: 1px; min-height: 22px; padding: 1px 5px; box-shadow: none; outline: none;")
    rule("entry:hover, spinbutton:hover", "border-color: #7eb4ea;")
    rule("entry:focus-within, spinbutton:focus-within" if four else "entry:focus, spinbutton:focus", "border-color: #3d7bad;")
    rule("entry:disabled", "background: #f0f0f0; color: #838383;")
    rule("selection, *:selected" if not four else "selection", "background-color: #3399ff; color: #000;")
    # Check marks and options
    rule("check, radio", "min-width: 13px; min-height: 13px; background: linear-gradient(135deg, #d2d7dc, #fbfcfc); border: 1px solid #8e8f8f; box-shadow: inset 0 0 0 1px #f4f4f4; color: #21407c; padding: 0;")
    rule("check", "border-radius: 0;")
    rule("radio", "border-radius: 50%;")
    rule("check:hover, radio:hover", "border-color: #3c7fb1; background: linear-gradient(135deg, #b9dff7, #eaf6fd);")
    rule("switch", "background: linear-gradient(to bottom, #c8c8c8, #e6e6e6); border: 1px solid #8e8f8f; border-radius: 3px; min-height: 20px; box-shadow: none;")
    rule("switch:checked", "background: linear-gradient(to bottom, #7ad68c, #0fb52f 50%, #35d052);")
    rule("switch > slider" if four else "switch slider", "background: %s; border: 1px solid %s; border-radius: 3px; min-width: 20px; min-height: 18px; box-shadow: none; margin: 0;" % (btn, EDGE))
    # Progress: a gray glass tube with the green filling
    rule("progressbar > trough" if four else "progressbar trough", "min-height: 13px; border: 1px solid #b2b2b2; border-radius: 3px; background: linear-gradient(to bottom, #f3f3f3, #dcdcdc 45%, #c9c9c9 50%, #dadada); box-shadow: inset 0 0 2px alpha(black,.2); padding: 0;")
    rule("progressbar > trough > progress" if four else "progressbar progress", "min-height: 13px; border: none; border-radius: 2px; background: linear-gradient(to bottom, #cdf5d4, #8fe8a0 45%, #06b025 50%, #2ad14a); box-shadow: inset 0 0 0 1px alpha(white,.25); margin: 0;")
    rule("levelbar block.filled", "background: linear-gradient(to bottom, #9fdcf9, #26a0da 50%, #4cc0ec); border: none;")
    rule("scale > trough" if four else "scale trough", "min-height: 3px; min-width: 3px; background: #e7eaea; border: 1px solid #b0b0b0; border-radius: 0; box-shadow: none;")
    rule("scale highlight", "background: transparent; border: none;")
    rule("scale slider", "min-width: 10px; min-height: 18px; margin: -8px 0; background: %s; border: 1px solid %s; border-radius: 2px; box-shadow: inset 0 0 0 1px alpha(white,.8);" % (btn, EDGE))
    rule("scale slider:hover", "background: %s; border-color: #3c7fb1;" % hot)
    # Scroll bars
    rule("scrollbar", "background: linear-gradient(to right, #e3e3e3, #f1f1f1 30%, #f0f0f0); border: none;")
    rule("scrollbar slider", "min-width: 13px; min-height: 13px; margin: 0; border-radius: 2px; border: 1px solid #979797; background: linear-gradient(to right, #f5f5f5, #e9e9eb 49%, #d9dadc 50%, #c0c0c4); box-shadow: inset 0 0 0 1px alpha(white,.7);")
    rule("scrollbar.horizontal slider", "background: linear-gradient(to bottom, #f5f5f5, #e9e9eb 49%, #d9dadc 50%, #c0c0c4);")
    rule("scrollbar slider:hover", "border-color: #3c7fb1; background: linear-gradient(to right, #e3f4fc, #d6eefb 49%, #a9dbf5 50%, #a4d5ef);")
    # Menus
    rule("popover > contents, popover > arrow" if four else "menu, .menu, .context-menu, popover", "background: #f1f1f1; color: #000; border: 1px solid #979797; border-radius: 0; padding: 2px; box-shadow: 2px 2px 4px alpha(black,.35);")
    rule("popover modelbutton, menuitem" if four else "menuitem, popover modelbutton", "border-radius: 3px; padding: 3px 8px; min-height: 18px; color: #000; border: 1px solid transparent;")
    rule("popover modelbutton:hover, menuitem:hover", "background: linear-gradient(to bottom, alpha(#eaf3fd,.9), #d7e8fb); border-color: #aecff7; color: #000;")
    # Lists, tabs, tooltips
    rule("list, listview, treeview.view, .view, textview" + (" text" if False else ""), "background-color: #fff; color: #000;")
    rule("row:hover, listview > row:hover" if four else "row:hover", "background: linear-gradient(to bottom, #fafbfd, #ebf3fd); color: #000;")
    rule("row:selected, listview > row:selected, treeview.view:selected, .view:selected, .navigation-sidebar > row:selected", "background: %s; color: #000; border-radius: 2px;" % pick)
    rule(".boxed-list, .card", "border-radius: 2px; border: 1px solid #d5dfe5; box-shadow: none;")
    rule("notebook > header", "background: transparent; border-bottom: 1px solid #898c95; box-shadow: none; padding: 2px 2px 0;")
    rule("notebook > header tab", "background: linear-gradient(to bottom, #f2f2f2, #ebebeb 49%, #dddddd 50%, #cfcfcf); border: 1px solid #898c95; border-bottom: none; min-height: 18px; padding: 2px 8px; margin: 2px 0 0; color: #000; box-shadow: none; font-weight: normal;")
    rule("notebook > header tab:checked", "background: #fff; margin-top: 0;")
    rule("notebook > stack", "background: #fff;")
    rule("tooltip, tooltip.background", "background: linear-gradient(to bottom, #fff, #e4e5f0); color: #575757; border: 1px solid #767676; border-radius: 2px;")
    rule("tooltip *", "color: #575757; background: transparent;")
    rule("frame > border, frame", "border-color: #d5dfe5; border-radius: 2px;")
    if four:
        rule("window.csd, dialog-host > dialog sheet, window.dialog.csd, window.messagedialog", "border-radius: 6px 6px 0 0; box-shadow: 0 0 0 1px #3f5673, 0 4px 16px alpha(black,.5);")
        rule("window.messagedialog .response-area > button, dialog.alert .response-area > button", "min-height: 21px; border-radius: 3px; margin: 4px;")
    else:
        rule("decoration", "border-radius: 6px 6px 0 0; box-shadow: 0 0 0 1px #3f5673, 0 4px 14px alpha(black,.5);")
        rule("menubar", "background: linear-gradient(to bottom, #fff, #f5f7fb 50%, #dfe5f2); color: #000;")
    return "\n".join(out) + "\n"


def gtk():
    for v in (3, 4):
        t = "" if v == 4 else '@import url("resource:///org/gtk/libgtk/theme/Adwaita/gtk-contained.css");\n'
        b.wr("themes/%s/gtk-%d.0/gtk.css" % (b.ID, v), ('@import url("resource:///org/gtk/libgtk/theme/Default/Default-light.css");\n' if v == 4 else t) + '@import url("widgets.css");\n')
        b.wr("themes/%s/gtk-%d.0/widgets.css" % (b.ID, v), css(v))
    b.wr("themes/%s/index.theme" % b.ID, "[Desktop Entry]\nType=X-GNOME-Metatheme\nName=%s\nEncoding=UTF-8\n\n[X-GNOME-Metatheme]\nGtkTheme=%s\nIconTheme=%s\nCursorTheme=%sPointer\n" % ((b.NAME,) + (b.ID,) * 3))
