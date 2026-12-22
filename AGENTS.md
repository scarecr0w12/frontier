# Frontier development

Use the existing checkout in Codex Cloud. Each task already has an isolated environment. Create a Git worktree only when requested.

Run `./dev/start.sh` from the repository root to start the development environment. For a Codex HTTP preview, set `FRONTIER_PREVIEW_HOST` to the hostname of the configured port 3000 preview URL and set `FRONTIER_BIND_ADDRESS=0.0.0.0`. See the README for prerequisites and local credentials.

Work in focused commits and push completed work to `scarecr0w12/frontier` on the branch intended for the task. Use short-lived branches for larger changes. Stage only task files. Keep database credentials, local config, backups and generated files out of commits.

Update `CHANGELOG.md` in the same commit as each meaningful behavior, setup, or compatibility change. Add entries under Unreleased, grouped by impact. Keep implementation history in Git. When preparing an authorized release, move the entries under its dated semantic version and create a matching annotated tag. Do not renumber or rewrite past entries.
