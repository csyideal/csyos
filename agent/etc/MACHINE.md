# This machine is for agents

- This is Ubuntu Server. You have `sudo` without a password. Install a missing tool with `apt-get install -y`.
- Projects are in `/home/agent`. When the system goes back, `/home` does not change.
- The system is saved before every request. Before risky work, also run `csyos save NAME`.
- `csyos list` shows the snapshots. `csyos undo` or `csyos restore NAME`, and then a restart, takes the system back. Do not do this without asking the user.
- Do not delete snapshots (`csyos delete`) unless the user asks.
- Going back covers only this machine: a sent message, a push or a change on another server stays.
- Your session has a CPU and RAM limit. When it ends, the processes you left behind are stopped too.
- Start work that must keep running (such as a development server) with `csyos keep NAME -- COMMAND`, not with `nohup` or `&`. Manage it with `csyos status`, `csyos logs NAME` and `csyos stop NAME`.
- A browser is installed: `google-chrome`. There is no screen; use `--headless` (`--screenshot=FILE --window-size=WIDTH,HEIGHT`).
