# Working agreement

Read this before changing anything in this repository. It states what must stay true, not how to
do a task.

## What this repository is

`eutopia-cli` — one task, one run, one output. The command-line shell for Eutopia.

The design this implements is [Eutopia's architecture](https://github.com/Astra-Lab-Group/eutopia).

## Hard rules

1. **A shell contains no harness logic.** It translates, forwards and renders. A feature
   that needs the harness's internal state means the protocol is missing a capability —
   add the capability to the protocol rather than reaching into the harness from here.
2. **One task, one run, one output.** The command takes a task, runs it against an
   instance, and writes the answer. There is no interactive mode, no resume, and no
   second output channel.
3. **The exit status is the answer's status.** A run that produced an answer exits zero; a
   run that did not exits non-zero. The status says whether the task was answered, not
   whether the model was pleased.
4. **Configuration is a value of `config`, not a file this component reads.** Which
   instance, which model, which identity are values the composition carries; the shell
   does not read a configuration file of its own.
5. **`master` receives nothing but merges.** Work on `feature/<topic>`, merge into
   `development`, reach `master` through a pull request.
6. **No private topology in committed content.**

## Document rules

- Type first: reference states *what*, explanation states *why*, how-to states *steps*.
- Each document has a scope section stating what it fixes and at what granularity.
- Links, never copies. Mermaid for diagrams.

## Commits

- Signed; the identity is in `AGENTS.local.md`.
