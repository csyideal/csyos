# Changelog

## 0.1.1 (not released yet)

A security and code review found these problems in 0.1.0.

- `csyos undo` right after an update went back to a snapshot of the update's own test. It goes back to your last request again.
- An update could overwrite your changes in `~/.codex/AGENTS.md`. It now leaves a changed file alone.
- An update takes its snapshot before it replaces the undo tool, not after.
- `csyos.run finish` also goes on when the terminal closed while the agents were being installed.
- `csyos.run finish` recognizes its VM by its identity and changes no other VM.
- An Ubuntu ISO that is already on the server is checked too. Before, only a new download was checked.
- Two installs at the same time no longer use the same VM number.
- The install stops if it cannot read the disk. Before, it took such a disk for an empty one.
- Undo swaps the two systems in one step, so stopping it halfway cannot leave the VM without a system.
- `csyos save` refuses names that start with `auto-`, because old automatic snapshots are deleted.

## 0.1.0 (2026-12-27)

First release.
