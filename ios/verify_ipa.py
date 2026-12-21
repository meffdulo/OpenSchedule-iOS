import plistlib
from pathlib import Path
from zipfile import ZipFile


def verify(path: Path) -> None:
    with ZipFile(path) as archive:
        app = "Payload/OpenSchedule.app/"
        extension = app + "PlugIns/Timetable.appex/"
        names = set(archive.namelist())
        plist = plistlib.loads(archive.read(app + "Info.plist"))
        widget = plistlib.loads(archive.read(extension + "Info.plist"))
        assert plist["CFBundleIdentifier"] == "org.meffdulo.OpenSchedule"
        assert widget["CFBundleIdentifier"] == "org.meffdulo.OpenSchedule.Timetable"
        assert widget["NSExtension"]["NSExtensionPointIdentifier"] == "com.apple.widgetkit-extension"
        assert plist["CFBundleShortVersionString"] == widget["CFBundleShortVersionString"] == "1.3.1"
        assert plist["CFBundleVersion"] == widget["CFBundleVersion"] == "2"
        assert app + plist["CFBundleExecutable"] in names
        assert extension + widget["CFBundleExecutable"] in names
        assert extension + "Metadata.appintents/extract.actionsdata" in names
        assert archive.getinfo(extension + "Metadata.appintents/extract.actionsdata").file_size > 0
        assert app + "glass_amethyst.jpg" in names
        assert extension + "glass_amethyst.jpg" in names
        assert app + "unifont.otf" in names
        assert app + "macintosh-chime.wav" in names
        assert app + "glass-chime.wav" in names
        extensions = {name.split("/")[3] for name in names
                      if name.startswith(app + "PlugIns/") and name.count("/") >= 3
                      and name.split("/")[3]}
        assert extensions == {"Timetable.appex"}, extensions
        print("IPA: 1.3.1 (2), one WidgetKit extension, App Intents and all new assets verified.")


if __name__ == "__main__":
    verify(Path("OpenSchedule-unsigned.ipa"))
