import CraCore
import Testing

@Suite struct DesktopWallpaperTests {
    @Test func eachDesktopsOwn() {
        #expect(DesktopWallpaper.source(desktop: "KDE") == .plasma && DesktopWallpaper.source(desktop: "XFCE") == .xfce)
        #expect(DesktopWallpaper.source(desktop: "ubuntu:GNOME") == .settings(schema: "org.gnome.desktop.background", dark: "picture-uri-dark"))
        #expect(DesktopWallpaper.source(desktop: "X-Cinnamon") == .settings(schema: "org.cinnamon.desktop.background"))
        #expect(DesktopWallpaper.source(desktop: "MATE") == .settings(schema: "org.mate.background", key: "picture-filename"))
        #expect(DesktopWallpaper.source(desktop: "LXQt") == .lxqt && DesktopWallpaper.source(desktop: "LXDE") == .lxde && DesktopWallpaper.source(desktop: "COSMIC") == .cosmic)
        #expect(DesktopWallpaper.source(desktop: "Hyprland") == nil && DesktopWallpaper.source(desktop: "") == nil)
    }

    @Test func whatTheySay() {
        #expect(DesktopWallpaper.path("'file:///home/me/My%20Pictures/a.jpg'\n") == "/home/me/My Pictures/a.jpg")
        #expect(DesktopWallpaper.path("''") == nil && DesktopWallpaper.path("https://a.example/b.jpg") == nil)
        let plasma = """
        [Containments][1][Wallpaper][org.kde.color][General]
        Image=/no.png
        [Containments][2]
        wallpaperplugin=org.kde.image
        [Containments][2][Wallpaper][org.kde.image][General]
        Image=file:///usr/share/wallpapers/Next/
        """
        #expect(DesktopWallpaper.plasma(plasma) == "/usr/share/wallpapers/Next/" && DesktopWallpaper.plasma("[General]\nImage=/x.png") == nil)
        #expect(DesktopWallpaper.xfce(#"<property name="last-image" type="string" value="/usr/share/x.jpg"/>"#) == "/usr/share/x.jpg")
        #expect(DesktopWallpaper.xfce("<channel/>") == nil)
        #expect(DesktopWallpaper.pcmanfm("[Desktop]\nWallpaper=/usr/share/lxqt/a.png\nWallpaperMode=stretch\n") == "/usr/share/lxqt/a.png")
        #expect(DesktopWallpaper.pcmanfm("[*]\nwallpaper_mode=crop\nwallpaper=/etc/alternatives/b.jpg\n") == "/etc/alternatives/b.jpg")
        #expect(DesktopWallpaper.pcmanfm("[*]\nwallpaper_mode=color\nwallpaper=/a.jpg") == nil && DesktopWallpaper.pcmanfm("Wallpaper=\n") == nil)
        #expect(DesktopWallpaper.cosmic("(\n    output: \"all\",\n    source: Path(\"/usr/share/backgrounds/cosmic/orion.jpg\"),\n    filter_by_theme: true,\n)") == "/usr/share/backgrounds/cosmic/orion.jpg")
        #expect(DesktopWallpaper.cosmic("(output: \"all\", source: Color(Single((0.1, 0.2, 0.3))))") == nil)
    }

    @Test func theSizeForTheScreen() {
        let names = ["5120x2880.png", "1920x1080.jpg", "440x247.png", "2560x1440.jxl", "readme.txt"]
        #expect(DesktopWallpaper.best(of: names, width: 1600, height: 900) == "1920x1080.jpg")
        #expect(DesktopWallpaper.best(of: names, width: 2560, height: 1440) == "5120x2880.png")
        #expect(DesktopWallpaper.best(of: ["440x247.png"], width: 2560, height: 1440) == "440x247.png" && DesktopWallpaper.best(of: [], width: 1, height: 1) == nil)
        #expect(DesktopWallpaper.isShown("/a.JPG") && !DesktopWallpaper.isShown("/a.xml") && DesktopWallpaper.isShown(DesktopWallpaper.windows(appData: #"C:\Users\me\AppData\Roaming"#)))
    }
}
