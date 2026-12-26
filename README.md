<img src="docs/header.svg" alt="csyOS: the undo button for AI agents" width="100%">

> [!WARNING]
> Early alpha. It has run on one virtual machine. Use it only on a machine you can lose.

## Agents break things. Let them.

An agent works best when it can install anything and change anything. That is also how it
breaks the machine. Most setups solve this by asking you for permission all day.

csyOS gives the agent full control and saves the system before every request. If a request
goes wrong, you take it back:

```sh
csyos undo
sudo reboot
```

The system is as it was before that request. Your projects in `/home` are not touched.

**Do not use csyOS** as your own desktop, on a machine with data you care about, or as your
only protection against an agent. It is a virtual machine for Claude Code and Codex, and
nothing else.

## Who sits at this machine? Nobody.

csyOS has no desktop. You keep working on your own laptop and send the job over SSH. Claude Code or
Codex is the only one who lives on the VM.

## Install in three steps

You need a [Proxmox VE](https://www.proxmox.com/en/products/proxmox-virtual-environment/overview)
server.

**1. Get Ubuntu.** In the Proxmox panel, open `local`, then ISO Images, then Download from
URL. Check the file against `SHA256SUMS` on the same site.

```text
https://releases.ubuntu.com/26.04/ubuntu-26.04.1-live-server-amd64.iso
```

**2. Create the VM.** Copy this folder and your **public** SSH key to the Proxmox server. In
this folder, as root:

```sh
bash install.sh key.pub
```

It asks for a new console password and installs Ubuntu by itself. The VM turns off when it is
done. Then run the two `qm` commands that the script printed. Delete the small
`csyos-seed` ISO after that, because it holds a hash of the password.

**3. Add the agents.** Copy this folder to the VM, connect as the user `agent`, and run this in
the folder:

```sh
bash agent/install-agents.sh
```

Sign in to `claude` or `codex` and give it work.

## What changes on the VM

- **It makes a new VM.** It does not change your other VMs. The default is 4 cores (limited to
  the work of 2), 4 GB of RAM and a 40 GB disk. To change it: `RAM=8192 DISK=64 KEYBOARD=de TIMEZONE=Europe/Berlin bash install.sh key.pub`
- **The agent is root** whenever it wants to be. It never waits for a password.
- **It saves the system before each request,** at most once every 10 seconds. The newest 20
  automatic snapshots stay. Snapshots that you make yourself stay until you delete them.
- **It limits each agent session** to one CPU core and half of the RAM. Change it in
  `/etc/csyos.conf`.
- **It cleans up.** When a session ends, the processes it left behind are stopped.
- **It installs the usual tools:** Chrome, Node, Python, git, gh, ripgrep and compilers.

Under all of this is the official Ubuntu Server 26.04 image.

## Commands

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

## What we know so far

As of 2026-12-26, this worked on one VM: the install, the self-tests, going back after the system was
broken on purpose (11 s from the command to the start of the new boot, one try), snapshots before
Claude Code and Codex requests, the session limits, and 10 of 10 benchmark jobs in every run.

Nobody has tried yet: other machines, going back after a kernel update, and the rescue from an
Ubuntu ISO.

The VM can get a new IP address when it restarts. We saw this on our network and do not know why yet.
Give it a fixed address in your router.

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
| csyOS | 10 of 10 | **2 min 54 s** | 3 |
| Ubuntu Server | 9 of 10 | 19 min 52 s | 3 |

**csyOS needed 85% less time than plain Ubuntu Server for the same jobs.** Times are medians. The runs took
146, 174 and 230 s on csyOS, and 1192, 1214 and 953 s on Ubuntu Server.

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
| `install.sh` | Creates the VM on Proxmox |
| `seed/` | Ubuntu install, disk layout and the undo tool |
| `agent/` | Agents, snapshots before requests, session limits |
| `bench/` | The benchmark |
| `test/` | Tests that run without a VM |
| `docs/` | The website and [developer notes](docs/development.md) |

## License

The csyOS code is under the [MIT license](LICENSE). The installer downloads Ubuntu, Claude Code,
Codex and Chrome from their official sources, each with its own license. None of those companies,
nor Proxmox, is behind this project.

Made in Türkiye ❤️🤍
