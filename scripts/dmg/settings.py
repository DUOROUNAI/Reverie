# dmgbuild 的窗口排版：左边 App，右边「应用程序」。背景图由 scripts/dmg/background.swift 画。
app = defines["app"]
root = defines["root"]

format = "UDZO"
filesystem = "HFS+"
files = [app]
symlinks = {"Applications": "/Applications"}
background = root + "/scripts/dmg/background.tiff"
icon = root + "/app/Resources/Reverie.icns"

window_rect = ((240, 180), (640, 400))
default_view = "icon-view"
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
icon_size = 128
text_size = 13
icon_locations = {"Reverie.app": (176, 200), "Applications": (464, 200)}
