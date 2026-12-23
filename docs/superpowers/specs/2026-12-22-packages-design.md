# Packages release (2.19) — design

Status: draft, waiting for the author's approval.

## Intent

The author wants to see how many people download Fitter for Retail and for Forever, without maintaining two addons.

## Goals

1. Each release uploads one file for Retail and one for Forever to the existing CurseForge project.
2. Tests pass for both games before either file is uploaded.
3. The author still releases with one command and one tag.

**Non-goals:** a second project, different version numbers per game, new Forever features, and moving code into separate folders per game.

**Anti-goals:** a player getting the wrong game's file; one file uploaded twice.

## Approaches

- **A. One project, two files** (chosen by the author on 2026-12-22). CurseForge counts downloads per file, so the author adds up the files for each game.
- B. Two projects. Each gets its own total, but Forever starts from zero and its players must switch.
- C. Two codebases. Every fix is made twice.

For what goes in the files:

- **A. The same code in both** (proposed). Only the supported game version differs.
- B. Leave the other game's data out. The download is slightly smaller, but there are then two file lists to keep right, and the author's Forever folder is a link to the Retail one, so both must work from it anyway.

## Design

- `Fitter.toc` stays the only file list and keeps both game versions, so the linked folder keeps working.
- The release workflow runs the packager it already uses twice, with `-g retail` and `-g forever`. From reading its code, the packager writes only the matching game version into each file and names them `Fitter-2.19.0.zip` and `Fitter-2.19.0-forever.zip`. This hasn't been run yet.
- The two uploads are separate jobs, and one failing doesn't stop the other. GitHub's "Re-run failed jobs" then repeats only the one that failed.
- Both files get the same changelog. An entry for one game says so, such as "(Forever)".
- The test suite runs once per game. The Forever run starts with Forever's interface version, so `ns.Features` is set the way that game sets it.
- A check that runs on every push builds both files without uploading. It fails if a file has the wrong game version, is missing a listed file, or contains `dev` or `tests`.
- `docs` joins the packager's ignore list. It isn't there now, so these design files would be in the 2.16 download. This one line should go into 2.16.
- When a Forever-only feature arrives, its file can be listed in `Fitter.toc` with the game's own `[AllowLoadGameType camelot]` marker.

## Testing

Automated: the build check above, for both games.

By the author: after the first release, check on CurseForge that each file lists only its own game, then install each through the CurseForge app.

## Left to the builder

Workflow layout and how the tests are told which game to act as.
