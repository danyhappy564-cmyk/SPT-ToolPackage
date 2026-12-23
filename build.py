#!/usr/bin/env python3
"""SPT-ToolPackage.exe 빌드: bat 영어판 생성 → 빠진 번역 검사 → csc로 EXE 생성 → 배포 zip 생성.

  python build.py
결과: out/ (git 제외), release/SPT-ToolPackage-<버전>.zip
"""
import glob
import os
import re
import shutil
import subprocess
import sys
import zipfile

sys.stdout.reconfigure(encoding="utf-8")

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.join(HERE, "tools")
VERSION = "1.2"
OUT = os.path.join(HERE, "out")
CSC = r"C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
# 영어판에서도 한글로 남겨야 하는 값: 폴더 이름 판별, 백업 파일·설정 파일 이름, 분류 이름, 주석
ALLOWED = re.compile(
    r"바탕 화면\|다운로드|SPT_백업_|_복원직전|복원직전|ItemTweaker_제외목록|_ModToggle_짝|'프로필'|'클라 모드 설정'|'서버 모드 설정'|'모드 저장 자료'|'게임 설정'"
)


def load_table():
    tables, current = {}, None
    with open(os.path.join(HERE, "i18n", "en.txt"), encoding="utf-8") as handle:
        for line in handle:
            line = line.rstrip("\n")
            if line.startswith("@@ "):
                current = tables.setdefault(line[3:].strip(), [])
            elif current is not None and " => " in line:
                source, target = line.split(" => ", 1)
                current.append((source, target.rstrip(" ") + (" " if source.endswith(" ") else "")))
    return tables


def translate(path, table):
    with open(path, encoding="utf-8", newline="") as handle:
        text = handle.read()
    # LF로 저장된 bat은 cmd에서도 깨지고 번역도 통째로 건너뛴다 → 빌드를 멈춘다
    if text.count("\n") != text.count("\r\n"):
        raise SystemExit(f"{os.path.basename(path)}: 줄바꿈이 CRLF가 아님")
    lines = text.split("\r\n")
    pairs = sorted(table, key=lambda pair: len(pair[0]), reverse=True)
    used, left = set(), []
    for number, line in enumerate(lines):
        if line.lstrip().startswith("#") or line.startswith("<#"):
            continue
        for source, target in pairs:
            if source in line:
                line = line.replace(source, target)
                used.add(source)
        lines[number] = line
        code = re.split(r"\s#\s", line)[0]
        if re.search("[가-힣]", ALLOWED.sub("", code)):
            left.append(f"{number + 1}: {line.strip()[:110]}")
    return "\r\n".join(lines), used, left


def main():
    if os.path.exists(OUT):
        shutil.rmtree(OUT)
    os.makedirs(os.path.join(OUT, "en"))
    tables = load_table()
    files = sorted(os.path.basename(p) for p in glob.glob(os.path.join(TOOLS, "SPT-*.bat")))
    resources, problems = [], 0
    for name in files:
        source = os.path.join(TOOLS, name)
        resources.append((source, "ko/" + name))
        target = os.path.join(OUT, "en", name)
        if "TraderQuest" in name:
            shutil.copyfile(source, target)
        else:
            table = tables.get(name, []) + tables.get("*", [])
            text, used, left = translate(source, table)
            with open(target, "w", encoding="utf-8", newline="") as handle:
                handle.write(text)
            unused = [s for s, _ in tables.get(name, []) if s not in used]
            for item in left:
                print(f"번역 빠짐 {name} {item}")
            for item in unused:
                print(f"안 쓰인 번역 {name}: {item[:80]}")
            problems += len(left) + len(unused)
        resources.append((target, "en/" + name))
    for lang in ("ko", "en"):
        resources.append((os.path.join(HERE, "guide", f"README.{lang}.txt"), f"README.{lang}.txt"))
    args = [CSC, "/nologo", "/target:winexe", "/codepage:65001", "/optimize+", "/platform:anycpu",
            "/win32manifest:" + os.path.join(HERE, "src", "app.manifest"), "/win32icon:" + os.path.join(HERE, "assets", "icon.ico"),
            "/reference:System.Windows.Forms.dll", "/reference:System.Drawing.dll", "/reference:System.Core.dll",
            "/out:" + os.path.join(OUT, "SPT-ToolPackage.exe")]
    args += [f"/resource:{path},{name}" for path, name in resources]
    args.append(os.path.join(HERE, "src", "SPTToolPackage.cs"))
    result = subprocess.run(args, capture_output=True, text=True, errors="replace")
    print(result.stdout[-3000:], result.stderr[-1000:])
    print(f"번역 문제 {problems}건, 빌드 코드 {result.returncode}")
    if result.returncode or problems:
        return 1
    os.makedirs(os.path.join(HERE, "release"), exist_ok=True)
    with zipfile.ZipFile(os.path.join(HERE, "release", f"SPT-ToolPackage-{VERSION}.zip"), "w", zipfile.ZIP_DEFLATED) as archive:
        archive.write(os.path.join(OUT, "SPT-ToolPackage.exe"), "SPT-ToolPackage.exe")
        for lang in ("ko", "en"):
            archive.write(os.path.join(HERE, "guide", f"README.{lang}.txt"), f"README.{lang}.txt")
    return 0


if __name__ == "__main__":
    sys.exit(main())
