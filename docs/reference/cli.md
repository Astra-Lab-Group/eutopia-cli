# One task, one run, one output

The command-line shell for Eutopia. It takes a task, runs it against an instance, and writes
the answer to standard output. There is no interactive mode, no resume, and no second output
channel.

A shell contains no harness logic. It translates, forwards and renders; a feature that needs
the harness's internal state means the protocol is missing a capability.

`eutopia-cli` is the component this repository ships.

## Scope

This document covers what the command accepts, how a run is started, what it writes, and
what its exit status means. It does not cover the protocol the shell speaks — that belongs
to the protocol repository — nor which instance, model or identity the run uses, which are
values the composition carries. It does not cover how a task is executed once started.

## What the command accepts

One task. The task is the argument; the shell does not read a file of tasks, and it does not
read a prompt from standard input unless the caller passes it.

**A task that cannot be started is an error, not an empty run.** The shell reports what it
could not do and exits non-zero. It does not produce an empty answer and exit zero, because
an empty answer is indistinguishable from a task the model declined to answer.

## What a run writes

The answer, to standard output, as the model produced it. The shell does not reformat the
answer, does not add a header, and does not wrap it.

**Progress and diagnostics go to standard error.** A caller that pipes the answer to a file
gets the answer and nothing else; a caller that reads the terminal sees both.

## The exit status is the answer's status

| Status | Meaning |
|:--|:--|
| zero | A run produced an answer |
| non-zero | A run did not |

**The status says whether the task was answered, not whether the model was pleased.** A run
that produced a refusal is a run that produced an answer, and it exits zero: the shell
delivered what the model said, and whether that was what the caller wanted is not the
shell's to judge.

**A run that could not start exits non-zero.** No answer was produced, so there is nothing
to deliver.

## What the shell does not do

It does not decide which instance, model or identity a run uses. Those are values the
composition carries; the shell reads them and passes them on.

It does not resume a run. A run that is interrupted is over; starting again starts a new
task.

It does not hold state between runs. The shell is a process that starts, runs one task and
exits.

## Composition

`cli` is named in the composition alongside the instance it talks to, so a deployment that
runs no command line — one reached only through a protocol surface — carries no shell.

## Form in this release

**0.1.0 ships the shell as a program**, because there is no protocol to be reached through.
It takes an instance path and a task, and exits with the answer's status:

```sh
eutopia --instance ./local.scm "list the files here"
```

**Booting is the composition's work, called by the program.** The shell does not read an
instance document itself: it asks the composition for a running instance and hands the task
to the loop, so what the shell decides is still only what to run and what to write.

**The program is the run's entry, and it is named `eutopia-main`.** It takes the arguments,
asks the composition to load the instance at that path, and builds the engine the shell runs
from the loop's service:

```sh
eutopia --instance ./local.scm "list the files here"
```

**An argument the program does not recognise is reported, not ignored.** A misspelled flag
that is silently skipped changes which instance runs, and the run then answers from a document
nobody named.

**No `--instance` is an error before anything starts.** There is no default document, in the
same way there is no default role.

**The row form arrives with the protocol layer.** Once a client can reach the harness through
protocol, `cli` becomes a row like any other frontend, and a deployment that runs no command
line names no shell. Until then the program is the entry, because nothing else can be.

## The obligation it carries

The layer this belongs to is necessary: a complete agent can be run from a command line.
`cli` ships with the harness, and it has no "disabled" configuration — a deployment that
runs no command line names no shell, rather than switching the component off.

## When the answer is streamed

**A delta is progress, not the answer.** The model may produce text before it produces its reply;
those pieces go to the progress stream, because the answer stream carries the answer once. A
consumer that pipes the output receives exactly what the model concluded, which is the contract
this program already had; a reader watching the terminal sees the text arrive.

**A surface ends on the terminating event, not on the last piece of text.** The call emits its
terminating event after the format has produced everything, and a surface that closed on the last
piece would close one event early.
