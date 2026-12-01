import sys
import sysconfig
from importlib.metadata import distributions
from pathlib import Path
from urllib.request import urlopen


def python_license():
    framework = Path(sys.base_prefix)
    for path in (framework / "LICENSE.txt", Path(sysconfig.get_path("stdlib")) / "LICENSE.txt"):
        if path.is_file():
            return path.read_text(encoding="utf-8")
    version = ".".join(map(str, sys.version_info[:3]))
    url = f"https://raw.githubusercontent.com/python/cpython/v{version}/LICENSE"
    with urlopen(url, timeout=20) as response:
        return response.read().decode("utf-8")


def main():
    sections = ["Third-party notices for the Yidaobujian desktop installer", "Python\n" + python_license()]
    packages = sorted(distributions(), key=lambda package: package.metadata["Name"].casefold())
    for package in packages:
        names = ("LICENSE", "COPYING", "NOTICE")
        notices = []
        for file in sorted(package.files or ()):
            if file.name.upper().startswith(names) and any(part.endswith(".dist-info") for part in file.parts):
                text = package.locate_file(file).read_text(encoding="utf-8", errors="replace").strip()
                if text and text not in notices:
                    notices.append(text)
        if notices:
            sections.append(f"{package.metadata['Name']} {package.version}\n" + "\n\n".join(notices))
    sections.append("proxy_tools (MIT)\nhttps://github.com/jtushman/proxy_tools")
    output = Path("build/THIRD_PARTY_NOTICES.txt")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text("\n\n".join(sections) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
