<p align="center">
  <a href="README.md"><img alt="한국어" src="https://img.shields.io/badge/%ED%95%9C%EA%B5%AD%EC%96%B4-%ED%95%9C%EA%B5%AD%EC%96%B4%EB%A1%9C%20%EB%B3%B4%EA%B8%B0-6e7681?style=for-the-badge"></a>
  <a href="README.en.md"><img alt="English (this page)" src="https://img.shields.io/badge/English-This%20page-1f6feb?style=for-the-badge"></a>
</p>

# SPT-ToolPackage

One EXE with 8 management tools for SPT 4.1 and 5.0. Python is not needed.

![SPT-ToolPackage screen](preview/SPT-ToolPackage-en.gif)

## Download and run

Get the zip from the [latest release](https://github.com/danyhappy564-cmyk/SPT-ToolPackage/releases/latest).

1. Put `SPT-ToolPackage.exe` in your top SPT folder, where SPT_Runtime and BepInEx are.
2. Double-click it, pick a tool on the left, and press Run.
3. Choose Auto, Korean, or English at the top.

## Tools

| Tool | What it does |
|---|---|
| Backup and Restore | Backs up profiles, mod settings and saved data, and game settings to a zip, and restores them |
| Doctor | Checks your install and logs and lists likely causes of errors. Also finds mods built for a different SPT version (4.x vs 5.0) |
| Log Pack | Packs logs for a bug report into a zip |
| Mod List | Saves your installed mods and versions to a txt file |
| Mod Toggle | Turns mods on and off, and helps find a problem mod |
| Junk Cleaner | Deletes caches, logs, and mod records |
| Item Tweaker | Adjusts weight, flea market rules, penalties, and more for mod items |
| Trader Quest Clear | Sets modded trader quests to the status you choose, with no rewards |

See the [guide](guide/README.en.txt) for details.

## Notes

- Close the game and server before using tools that change profiles or mod files.
- This program is unsigned, so Windows Security or antivirus may warn you. It extracts tools to a temp folder and runs them with PowerShell.

## Build

Run this with Python on Windows. No separate SDK is needed.

```bash
python build.py
```

Tool sources are in `tools/`. English versions are generated from `i18n/en.txt` during the build, and the build fails if a translation is missing.

## Changelog

The full changelog (4 entries) is in the [`changelog/`](changelog/) folder, 10 per file (higher number = newer, latest: [`CHANGELOG-001.md`](changelog/CHANGELOG-001.md)). Per-release summaries: [Releases](../../releases).

## License

[MIT](LICENSE)
