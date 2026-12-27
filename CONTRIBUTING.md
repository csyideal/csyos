# Contributing

csyOS is an early alpha. The most useful thing you can send is a report of what broke on your server.

- **Bug:** open an issue with the form. Remove addresses, names and keys from the logs first.
- **Small fix:** open a pull request. Say what went wrong and how you tested it.
- **Large change:** open an issue first, so that you do not work for nothing.

Before you send a change, run the tests. They need no VM:

```sh
for t in test/*.sh; do bash "$t" || break; done
python3 test/bench-test.py
```

A change to the install, the snapshots or the session limits also needs a try on a real VM. Say in the pull request
whether you did that. [docs/development.md](docs/development.md) explains how csyOS works.

Your change is published under the [MIT license](LICENSE).
