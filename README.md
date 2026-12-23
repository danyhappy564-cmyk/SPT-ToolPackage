<p align="center">
  <a href="README.md"><img alt="한국어 (현재 문서)" src="https://img.shields.io/badge/%ED%95%9C%EA%B5%AD%EC%96%B4-%ED%98%84%EC%9E%AC%20%EB%AC%B8%EC%84%9C-1f6feb?style=for-the-badge"></a>
  <a href="README.en.md"><img alt="English" src="https://img.shields.io/badge/English-Read%20in%20English-6e7681?style=for-the-badge"></a>
</p>

# SPT-ToolPackage

SPT 4.1·5.0 관리 도구 8개를 EXE 하나로 묶은 프로그램입니다. 파이썬 없이 실행됩니다.

![SPT-ToolPackage 화면](preview/SPT-ToolPackage-ko.gif)

## 다운로드와 실행

[최신 릴리즈](https://github.com/danyhappy564-cmyk/SPT-ToolPackage/releases/latest)에서 zip을 받습니다.

1. `SPT-ToolPackage.exe`를 SPT 최상위 폴더(SPT_Runtime, BepInEx가 보이는 곳)에 넣습니다.
2. 더블클릭한 뒤 왼쪽 목록에서 도구를 고르고 실행을 누릅니다.
3. 언어는 위쪽에서 자동, 한국어, English 중에서 고릅니다.

## 도구

| 도구 | 하는 일 |
|---|---|
| 백업·복원 | 프로필, 모드 설정과 저장 자료, 게임 설정을 zip으로 백업하고 되돌립니다 |
| 오류 진단 | 설치와 로그를 검사해 오류 원인 후보를 알려 줍니다. SPT 판(4.x·5.0)이 다른 모드가 섞였는지도 찾습니다 |
| 로그 묶음 | 버그 제보용 로그를 zip으로 묶습니다 |
| 모드 목록 | 설치한 모드와 버전을 txt로 저장합니다 |
| 모드 켜고 끄기 | 모드를 켜고 끄며, 문제를 일으키는 모드를 찾습니다 |
| 찌꺼기 청소 | 캐시, 로그, 모드 기록을 지웁니다 |
| 아이템 조정 | 모드 아이템의 무게, 플리마켓, 페널티 등을 조정합니다 |
| 상인 퀘스트 일괄 변경 | 모드 상인 퀘스트를 보상 없이 원하는 상태로 바꿉니다 |

자세한 내용은 [설명서](guide/README.ko.txt)를 참고하십시오.

## 주의

- 프로필이나 모드 파일을 바꾸는 도구는 게임과 서버를 끈 뒤 실행하십시오.
- 서명되지 않은 프로그램이라 Windows 보안이나 백신이 경고할 수 있습니다. 실행할 때 임시 폴더에 도구를 풀어 PowerShell로 실행합니다.

## 빌드

Windows에서 Python으로 실행합니다. 별도 SDK는 필요 없습니다.

```bash
python build.py
```

도구 원본은 `tools/`에 있고, 영어판은 `i18n/en.txt`로 빌드 때 만듭니다. 번역이 빠지면 빌드가 실패로 끝납니다.

## 변경 이력

전체 변경 이력 4개는 [`changelog/`](changelog/) 폴더에 10개씩 나눠 있습니다 (번호가 클수록 최신, 최신 파일: [`CHANGELOG-001.md`](changelog/CHANGELOG-001.md)). 릴리즈별 요약은 [Releases](../../releases).

## 라이선스

[MIT](LICENSE)
