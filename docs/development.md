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

## Package and release

`bash build.sh` packs the files in the Git index into `dist/csyos.run`. The same file installs on Proxmox and
updates a csyOS VM. `csyos update` downloads `csyos.run` from the newest GitHub release and installs it if its
version is higher. While the repository is private, that works only on a VM that is signed in with `gh`.

For a release: raise `VERSION`, run the tests, commit, build, then
`gh release create vX.Y.Z dist/csyos.run`. The checksum inside the file finds a damaged download. It does not
prove who made the file; that rests on GitHub and HTTPS.

On a new VM the service `csyos-setup` installs the agents at the first start. To watch it:
`journalctl -fu csyos-setup`. It tries three times.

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
bash test/install-test.sh   # a fake Proxmox server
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
- Start every run from a clean system. A second run on the same system finds the packages of the first one
  and looks faster (104 s instead of 146 s). On csyOS: `csyos restore ready-...`, then restart. On the others:
  go back to a Proxmox snapshot.
- Machine errors (missing tool, no permission, browser or screen, machine limit, timeout) are counted apart from
  errors that belong to a job, such as a failing test. `bench.py errors ~/bench-work/csyos-*` shows every counted
  line. The count finds known messages only. Read the lines before you publish a number.
- One run is not a result. The same agent works differently each time. Do at least three.
- Plain Ubuntu for comparison: `PLAIN=1 RAM=8192 DISK=64 bash csyos.run key.pub`
- The first run of 2026-12-26 (618 s) used the same jobs in Turkish, 4 GB RAM and no Chrome. Do not mix it with new runs.
