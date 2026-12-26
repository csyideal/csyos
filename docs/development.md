# Developer notes

## How undo works

The install puts the system on Btrfs in three subvolumes: `@` (the system), `@home` (`/home`) and
`@snapshots`. A snapshot is a read-only copy of `@`. To go back, `csyos-snap` makes a new copy of the
snapshot, renames `@` to `@broken-DATE`, and puts the copy in its place. The next boot starts from it.

- `@broken-*` systems are not deleted by themselves and take space.
- If the VM does not start at all, boot an Ubuntu ISO and use `csyos-snap --root` (the command is at the
  top of `seed/csyos-snap`). This has not been tried on a real VM yet.
- If a snapshot fails, the agent still works and shows the error.
- Only SeaBIOS, the Proxmox default, is supported.

## Test on a VM

`csyos-selftest` breaks the system on purpose and checks that it comes back. Use it on a VM you can lose.

```sh
sudo csyos-selftest break --yes   # the VM restarts
sudo csyos-selftest check
```

`bash agent/update.sh` installs the current files on a VM and runs its own tests. It makes a `ready-*`
snapshot only if all of them pass.

## Test without a VM

```sh
bash test/snap-test.sh
bash test/csyos-test.sh
python3 test/bench-test.py
```

## Benchmark

```sh
python3 bench/bench.py run --system csyos      # or plain-ubuntu, t3os
python3 bench/bench.py compare result-*.json
```

- It uses your Claude account.
- RAM, cores, model and Claude Code version must be the same on all systems. The table warns about the
  model, the cores and the version, but not about RAM.
- CPU is the processor time of the whole machine during a job.
- Undo is not part of the jobs, because it needs a restart.
- One run is not a result. The same agent works differently each time. Do at least three.
- Plain Ubuntu for comparison: `PLAIN=1 RAM=8192 DISK=64 bash install.sh key.pub`
- The run of 2026-12-26 used the same jobs in Turkish, before the translation. Do not mix it with new runs.
