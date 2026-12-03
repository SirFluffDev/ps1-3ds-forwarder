# BreadBox Portable

A native Windows CMD CIA builder for BreadBox. It uses the included Makerom and BannerTool executables and the included prebuilt BreadBox ELF. WSL, Docker, Python and devkitPro are not required.

## Usage

1. Extract the complete ZIP archive.
2. Run `Start.bat`.
3. Select `Build a game CIA`.
4. Enter the short title name, full title name, publisher and a unique four-character ID.
5. Select the main PlayStation game file.
6. Select the icon PNG, banner PNG and WAV sound.
7. The builder stages the game inside BreadBox's ROMFS, generates the SMDH icon and banner, packages the CIA and checks the CIA structure.
8. The output is saved in `output`.

## Supported PlayStation formats

- `.m3u`
- `.chd`
- `.pbp`
- `.cue`
- `.iso`
- `.img`
- `.mdf`
- `.bin`

When an `.m3u` playlist is selected, every referenced disc is copied into the staged ROMFS. Referenced `.cue` files are processed too, and every track named by each CUE is copied. The playlist and CUE references are rewritten to match the staged filenames. This includes multi-disc playlists that reference multiple CHD files.

The builder writes the selected game's relative path to `ps1/startup.txt`, which BreadBox reads at startup. The game is bundled under `romfs:/ps1/games/`.

## Artwork and audio

- Icon: PNG, final size 48 x 48 pixels.
- Banner: PNG, final size 256 x 128 pixels.
- Sound: WAV 2.9 seconds maximum.

Images with different dimensions are center-cropped and resized. Original files are never modified. File dialogs open in the current user's `Downloads` folder by default.

## Unique ID

Enter exactly four alphanumeric characters. The ID is used to generate a 3DS UniqueId and ProductCode. Use a different ID for each CIA that you intend to install alongside another copy.

## Packaging

The builder rejects WAV files longer than 2.9 seconds and asks you to trim them before continuing.

The package uses the included BreadBox ELF and `apps/breadbox/app.rsf`. The builder copies `assets/romfs` to a temporary staging directory, adds the selected game and startup manifest, and points the generated RSF to that staged ROMFS. It does not modify the original ROMFS or the selected game files.

No external RetroArch core is injected. The builder packages the included BreadBox executable; it does not compile the source code.

## Main files

- `Start.bat`: launches the CMD interface.
- `portable.ps1`: interface, file selection, validation and packaging.
- `resources/makerom.exe`: CIA packager.
- `resources/bannertool.exe`: SMDH and banner generator.
- `resources/title.ans`: console title art.
- `apps/breadbox/app.rsf`: BreadBox metadata and ROMFS configuration.
- `assets/romfs`: BreadBox ROMFS source files.
- `build/3ds/BreadBox.elf`: prebuilt executable.
