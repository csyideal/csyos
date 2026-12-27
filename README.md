<img src="docs/header.svg" alt="csyOS: the undo button for AI agents" width="100%">

> [!WARNING]
> Early alpha. It has run on one server so far. Use it only on a machine you can lose.

## Agents break things. Let them.

An agent works best when it can install anything and change anything. That is also how it
breaks the machine. Most setups solve this by asking you for permission all day.

csyOS gives the agent full control and saves the system before every request. If a request
goes wrong, you take it back:

```sh
csyos undo
sudo reboot
```

The system is as it was before that request. There is at most one new snapshot every 10 seconds. Requests
in between share it, and undo takes them back together. Your projects in `/home` are not touched.

**Do not use csyOS** as your own desktop, on a machine with data you care about, or as your
only protection against an agent. It is a virtual machine for Claude Code and Codex, and
nothing else.

## Who sits at this machine? Nobody.

csyOS has no desktop. You keep working on your own laptop and send the job over SSH. Claude Code or
Codex is the only one who lives on the VM.

## Install

You need a [Proxmox VE](https://www.proxmox.com/en/products/proxmox-virtual-environment/overview)
server and your **public** SSH key. Copy the key to the server:

```sh
scp ~/.ssh/id_ed25519.pub root@PROXMOX_SERVER:key.pub
```

Then, on the server, as root:

```sh
curl -fLO https://github.com/csyideal/csyos/releases/latest/download/csyos.run
bash csyos.run key.pub
```

It asks for a new password for the user `agent`, which you need only on the VM console. Then it does the rest:
it downloads Ubuntu if it is not there, creates the VM, installs Ubuntu, the agents and the tools, and tests
itself. Plan about half an hour, plus the 2.9 GB download. At the end it prints the address:

```sh
ssh agent@ADDRESS
```

Start `claude` or `codex` there, sign in and give it work.

If the terminal closes during the install, nothing is lost. Find the number of the VM with `qm list` and go on
with `bash csyos.run finish VM_ID`.

### What it expects and what it changes on the server

- It expects the network bridge `vmbr0` with DHCP, ISO images in `/var/lib/vz/template/iso` (the storage `local`)
  and the storage `local-lvm` for the disk. Another storage for the disk: `bash csyos.run key.pub STORAGE`.
- It creates one VM with the next free number. The Ubuntu ISO stays on the server for the next install. The ISO with
  the settings of the VM and the files in `/var/lib/csyos-boot/VM_ID` are removed during the install.
- You can read it before you run it. This repository holds the source; `bash build.sh` makes the same kind of file.

## Update

On the VM:

```sh
csyos update
```

You do not install the VM again. The update takes a snapshot first, renews the csyOS files and tests them.
Your projects, your sign-ins and `/etc/csyos.conf` stay. If a test fails, it prints the command that goes
back. Without internet: `csyos update csyos.run`.

[CHANGELOG.md](CHANGELOG.md) shows what is new. Before version 1.0 an update can change how a command works.

It updates csyOS only. Ubuntu, Claude Code and Codex have their own updates.

## What changes on the VM

- **It makes a new VM.** It does not change your other VMs. The default is 4 cores (limited to
  the work of 2), 4 GB of RAM and a 40 GB disk. RAM is in MB and DISK in GB. To change it: `RAM=8192 DISK=64 KEYBOARD=de TIMEZONE=Europe/Berlin bash csyos.run key.pub`
- **The agent is root** whenever it wants to be. It never waits for a password.
- **It saves the system before each request,** at most once every 10 seconds. The newest 20
  automatic snapshots stay. Snapshots that you make yourself stay until you delete them.
- **It limits each agent session** to one CPU core and half of the RAM. Change it in
  `/etc/csyos.conf` (`SESSION_CPU`, `SESSION_RAM`); it counts from the next session on.
- **It cleans up.** When a session ends, the processes it left behind are stopped.
- **It installs the usual tools:** Chrome, Node, Python, git, gh, ripgrep and compilers.

Under all of this is the official Ubuntu Server 26.04 image.

## Commands

Run these on the VM, as the user `agent`.

| Command | What it does |
|---|---|
| `csyos undo` | Go back to just before the last request. Then `sudo reboot`. |
| `csyos list` | Show the snapshots and the request behind each one. |
| `csyos save NAME` | Save the system now. |
| `csyos restore NAME` | Go back to a snapshot. Then `sudo reboot`. |
| `csyos delete NAME` | Delete a snapshot. |
| `csyos status` | Show running agents with their CPU, RAM and time. |
| `csyos stop NAME` | Stop an agent session or a kept job. |
| `csyos keep web -- npm run dev` | Run a job that stays after the session ends. |
| `csyos logs web` | Show the output of a kept job. |
| `csyos update` | Get the newest csyOS. |
| `csyos version` | Show the version. |

## Clean up and remove

After an undo, the broken system stays on the disk as `@broken-DATE`, so that you can still look at it. It takes
space until you delete it. On the VM, after the restart:

```sh
sudo mount -o subvolid=5 /dev/sda2 /mnt
ls /mnt
sudo btrfs subvolume delete /mnt/@broken-DATE
sudo umount /mnt
```

To remove csyOS, delete the VM in Proxmox. Its projects in `/home` go with it.

## What we know so far

As of 2026-12-26, this worked on one VM: the install, the self-tests, going back after the system was
broken on purpose (11 s from the command to the start of the new boot, one try), snapshots before
Claude Code and Codex requests, the session limits, and 10 of 10 benchmark jobs in every run.

On 2026-12-27, the one-file install made a new VM on a real Proxmox server (one try). The automatic agent
install at the first start took 16 min there and 12 min 21 s on the first VM. The new VM passed its self-tests
and 33 of 35 machine checks. `csyos update` worked on the first VM with a local package,
and on the new VM with the download from GitHub (0.1.0 over 0.1.0).

The same day, 0.1.1 made another new VM on that server. The agent install took 10 min 38 s. The VM passed its
self-tests and 33 of 35 machine checks, and came back after it was broken on purpose (11 s again). An update from
0.1.0 to 0.1.1 with a local package worked too.

Nobody has tried yet: other machines, `csyos.run finish` in a new terminal on a real server (it passes with a fake one), going back after a kernel update, and the rescue from an Ubuntu ISO.

The VM can get a new IP address when it restarts. We saw this on our network and do not know why yet.
Give it a fixed address in your router; the MAC address is on the VM's hardware page in Proxmox.

It cannot run on UEFI virtual machines or ARM processors.

## Where undo ends

- **Undo is not a backup.** The agent has root, so it can delete the snapshots too. Keep
  Proxmox backups.
- **Undo stays on this machine.** It cannot take back an email, a `git push` or a change on
  another server.
- **`/home` does not go back.** Use Git for your projects.
- **No network isolation.** The VM can reach the other devices on your network.
- **Requests are stored.** The first 80 characters of each one are kept next to its snapshot.
  Only root can read them.
- **Browsers get their own sandbox,** so we turn off an Ubuntu limit on user namespaces. That removes a
  layer of protection for the whole machine.
- **Docker is outside the session limits.**

## Benchmarks

Claude Code gets the same 10 jobs on each system, and a script checks the results.

| System | Jobs done | Total time | Runs |
|---|---|---|---|
| csyOS 0.1.0 | 10 of 10 | **2 min 39 s** | 3 |
| Ubuntu Server | 9 of 10 | 19 min 52 s | 3 |

**csyOS needed 86% less time than plain Ubuntu Server for the same jobs.** Times are medians. The runs took
134, 159 and 177 s on csyOS (2026-12-27), and 1192, 1214 and 953 s on Ubuntu Server (2026-12-26). An older
csyOS took 146, 174 and 230 s. Most of that change is download time in one job, so we do not call 0.1.0 faster.

The difference comes from two jobs. csyOS has Chrome and Node ready; on plain Ubuntu the agent installs them
during the job. Without those two jobs both systems took about the same time. Installing them during the
csyOS setup is not counted.

A job counts as done when most runs passed it. Cleaning up leftover processes passed in 1 of 3 runs on
Ubuntu Server and in 3 of 3 on csyOS.

Both had 8 GB RAM, 4 cores limited to the work of 2, the same model and Claude Code version, and `sudo`
without a password. Each run started from a clean system. The internet speed also changes the times.

We wrote the jobs, so read them: [`bench/bench.py`](bench/bench.py). Run them
only in a test VM, because the agent works without asking.

## What is in here

| Path | What |
|---|---|
| `build.sh` | Packs everything into one file, `csyos.run` |
| `install.sh` | Creates the VM on Proxmox |
| `seed/` | Ubuntu install, disk layout and the undo tool |
| `agent/` | Agents, snapshots before requests, session limits |
| `bench/` | The benchmark |
| `test/` | Tests that run without a VM |
| `docs/` | The website and [developer notes](docs/development.md) |

## Help and security

Something broke? [Open an issue](https://github.com/csyideal/csyos/issues/new/choose). Found a security problem?
Please do not open an issue; [SECURITY.md](SECURITY.md) says how to report it. To send a change, read
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

The csyOS code is under the [MIT license](LICENSE). The installer downloads Ubuntu, Claude Code,
Codex and Chrome from their official sources, each with its own license. csyOS is an independent project. It is not
affiliated with Canonical, Anthropic, OpenAI, Google or Proxmox.

A [CSY Systems](https://csysystems.com.tr) product. Made in Türkiye ❤️🤍
