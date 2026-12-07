# Eutopia CLI

One task, one run, one output. The command-line shell for Eutopia: it takes a task, runs it
against an instance, and writes the answer to standard output.

| Component | Responsibility |
|:--|:--|
| [`eutopia-cli`](reference/cli.md) | One task, one run, one output |

A shell contains no harness logic. It translates, forwards and renders; a feature that needs
the harness's internal state means the protocol is missing a capability.
