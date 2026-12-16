# GitHub Privacy and Security Audit

Date: 2026-12-16  
Project: Kedarnath Trek / Kedarnath Dham  
Engine: Godot 4.7.2  
Publication type: First-time GitHub publication

## Result

**PASS for the proposed first public commit.** The user confirmed this project has never been uploaded to GitHub or committed to Git. The absence of a `.git` directory is therefore expected and is not treated as a security failure. No repository was initialized, and nothing was staged, committed, pushed, or uploaded.

This audit covers the current worktree and the exact candidate publication set described in [github_publication_manifest.md](github_publication_manifest.md). Exported Windows and Android builds remain pending verification; Android compatibility has not been verified on a real device.

| Check | Result | Evidence |
|---|---|---|
| Candidate manifest | PASS | All 193 non-ignored worktree files match the manifest exactly; there are no duplicate, missing, or extra entries. |
| Personal names and paths | PASS | No personal username, absolute Windows path, UNC path, Downloads/Desktop path, or absolute home-folder path occurs in candidate text or structured font/image metadata. A raw byte-string heuristic produced a non-path-shaped match in font glyph data; the font name table contains no path. |
| Credentials and secrets | PASS | No private-key markers, recognizable API/token signatures, credential-like assignments, or credential-named candidate files were found. No secret values are included in this report. |
| Signing material | PASS | No signing files or keystores are present. Android keystore, user, and password settings in `export_presets.cfg` are blank. |
| Ignore rules | PASS | `.gitignore` excludes `.godot/`, `.import/`, `exports/`, `build/`, `*.log`, export packages, local editor/Android configuration, environment files, and common signing-key formats. The current worktree contains 201 `.godot/`, 67 `exports/`, and 252 `build/` files; these are outside the manifest. |
| Game resources | PASS | All 92 unique `res://` references discovered in candidate text resolve to files. The Noto Sans Devanagari font, its OFL license, menu background, `project.godot`, and `export_presets.cfg` are present. No game scene, script, or project configuration requires a file under `exports/` or `build/`. |
| Export filtering | PASS | Windows and Android export presets are present and exclude `tests/**`, `exports/**`, and `build/**`. Test sources remain in the GitHub source set; generated test screenshots are in ignored `exports/`. |
| README and affiliation | PASS | The README includes the project description, features, controls, installation steps, screenshots section, known limitations, and the independent fan-made / not officially affiliated disclaimer. |
| Git history | NOT APPLICABLE | This is the user's first publication, with no prior repository history to inspect. No Git repository was created for this audit. |

## Files outside the publication set containing the local account name

The local account name appears in two generated files, both excluded from the manifest by `.gitignore`:

- `export_release.log`
- `.godot/editor/project_metadata.cfg`

Keep these files ignored; do not force-add them. No candidate publication file contains the account name or a local computer path.

## Scope and limitations

The publication manifest is the exact current worktree candidate set after applying `.gitignore`; it is not a Git index listing because the user asked not to initialize or stage a repository. The `.gitignore` rules and candidate set were checked directly against the worktree without creating Git state.

Windows and Android exported builds are not part of the candidate set and remain pending verification. Do not describe Android compatibility as verified until an Android build has been tested on a real device. The source project does not declare an overall license; the included SIL Open Font License covers the Noto font only.

No gameplay code, assets, or existing save data were changed during this audit. No GitHub repository was created, and nothing was uploaded or pushed.
