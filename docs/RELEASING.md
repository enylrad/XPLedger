# Versions and releases

**One release per batch of work.** Changes land in `develop` and ship together, not after every pull request. **Always
ask the owner before publishing**: pushing a `v*` tag uploads the addon to CurseForge within seconds, and a published
file cannot be taken back.

**A beta** is written `0.6.0-beta.1`, and the next one `0.6.0-beta.2`, in the TOC, in the changelog and, after the `v`,
in the tag. The word in the tag is what makes the packager upload it as a beta, which the CurseForge app gives only to
who chose to get them, and which GitHub shows as a *Pre-release*. It takes the same steps as any other version. The
notes of 0.6.0 tell everything again, because who never had a beta reads only those.

## Each version

1. **Version**, on a `release/<version>` branch from `develop`. In `Levelkin.toc` and in
   `Legacy/XPLedger.toc`, raise `## Version:`: the middle
   number (`0.5.1` → `0.6.0`) for something new, the last one (`0.5.1` → `0.5.2`) for fixes only. It is what players see
   in the options.
2. **Notes.** Add the version at the top of `CHANGELOG.md`, twice: `## [version] - date` in English and
   `## [version] - date (Español)` in Spanish. CurseForge shows them to players as the notes of the file, so they are
   written for the player: what they will notice and which fault was fixed, told as what they saw. Nothing technical,
   and nothing a player cannot notice. See [texts.md](../.claude/rules/texts.md).
3. **If a new version of the game is out**, add its number to `## Interface:` in the TOC, after trying the addon on it.
4. **Read the README and [CURSEFORGE.md](CURSEFORGE.md)** against what the version does, and correct them in a pull
   request of their own if they are behind. The second one is the description of the addon on CurseForge, in English and
   in Spanish: Markdown written for players, with emojis, that says why they would want the addon.
5. **Commit** `chore(release): <version>` and open a pull request into `develop`. `npm run check` refuses a version on
   which the TOC and the changelog disagree, one written neither like `0.6.0` nor like `0.6.0-beta.1`, and notes that
   miss a language.
6. **The owner tries the build in the game**: the `Levelkin` artifact of that pull request's CI run is the addon exactly
   as it would be published. See [WORKFLOW.md](WORKFLOW.md).
7. **Into `master`.** Once it is merged:
   ```shell
   gh pr create --base master --head develop --title "chore(release): <version>" --body-file <notes>
   ```
   with the notes of the version as the description. The owner merges it with a merge commit.
8. **Tag**, when the owner says so, on the merge commit of `master`:
   ```shell
   git fetch origin && git switch master && git pull
   git tag -a v<version> -m "Levelkin <version>" && git push origin v<version>
   ```
   The tag starts `.github/workflows/release.yml`. It runs every check again on the tag, refuses one that is not in
   `master`, that does not match the TOC and the changelog, or whose TOC has no `## X-Curse-Project-ID: <number>` line,
   and then packages the addon and uploads it to CurseForge and to the releases of GitHub, with the notes of that version
   only. It also stops if the secret `CF_API_KEY` is missing. Without that line or that secret the packager would leave
   CurseForge out and say nothing.
9. **Confirm** that the Release run is green, that `gh release list` shows the version as *Latest*, or a beta as
   *Pre-release*, and that the file is on CurseForge with its notes. Then go back: `git switch develop`.
10. **Give the owner the description**, always, also when it did not change: `docs/CURSEFORGE.md`, whole and ready to
    paste into the description of the project on CurseForge, and what changed in it since the last version. Its API only
    takes files, so nobody else can update that page.

## If a release goes wrong

If the Release run failed before its "Package and upload" step, nothing was published. If all it missed was the
secret, the owner adds it and runs the failed job again, on the same tag.

A published file cannot be replaced. Fix the fault and publish the next version, with the last number raised. Never move
or delete a tag that was pushed.

## Secrets

| Secret | Lives in | If it leaks |
| --- | --- | --- |
| `CF_API_KEY`, the CurseForge API token | The secrets of the repository on GitHub | Anybody can upload files to the CurseForge project. Revoke it in CurseForge, under the account's API tokens, and create another |

Add a row for each new secret. None is ever in the repository, not even in a test. The owner creates them and types
them into GitHub; an AI assistant never does.
