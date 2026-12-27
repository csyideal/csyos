# Security

## Report a problem

Please do not open a public issue. Use [private reporting on GitHub](https://github.com/csyideal/csyos/security/advisories/new)
or write to info@csysystems.com.tr. Tell us the version (`csyos version`) and the steps that show the problem.

We are a very small team. We read every report and answer as soon as we can, but we cannot promise a time.

## Versions

Only the newest release gets fixes. Update with `csyos update`.

## What csyOS does not protect

These are known and on purpose, or not solved yet:

- The agent has root on the VM. It can change everything there, the snapshots too.
- The VM can reach the other devices on your network.
- Undo does not take back what the agent did outside the VM, and does not touch `/home`.
- An Ubuntu limit on user namespaces is off, so that browsers can use their own sandbox.
- Docker containers are outside the session limits.

A way for the agent to get out of the VM, to change other VMs, or to read a password or key that csyOS handles
during the install is a security problem. Please report it.
