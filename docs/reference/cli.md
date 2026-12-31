# One task, one run, one output

The command-line shell for Eutopia. It takes a task, runs it against an instance, and writes
the answer to standard output. There is no interactive mode, no resume, and no second output
channel.

A shell contains no harness logic. It translates, forwards and renders; a feature that needs
the harness's internal state means the protocol is missing a capability.

`eutopia-cli` is the package this repository ships: the program a command line runs.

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

**The program speaks UTF-8 whatever the environment says.** A port's encoding is fixed when
it is opened, and Guile takes it from the locale the process started with; a service manager
that passes no `LANG` leaves the process on `ANSI_X3.4-1968`, and every character above
U+007F becomes `?` before anything reads it back. The shell sets a UTF-8 locale itself at
start-up rather than trusting whoever started it.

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

## It is a program, not a component

**A component is loaded by an instance document; the program loads the document** — so the
shell is the program's, not a row: no document names it, and nothing reads a service from
it. A deployment reached only through a protocol surface carries no shell at all.

## Form in this release

**The shell is a program, and the command names one thing: the deployment's ipsitas.** The
form it runs in is the document's, not the launcher's — a profile and its patch decide whether
this deployment is a one-shot run or a surface a client drives, and a flag choosing between
them would be a second place the form is stated.

```sh
eutopia --instance ./agent.scm                     ; the form the document declares
eutopia --instance ./agent.scm "list the files"   ; one shot: a task is given
```

**A task on the command line is a one-shot run.** It is handed to the loop, and the process
exits with the answer's status.

**A command line naming no task asks the document what surface it declares.** A document that
assembles a protocol surface is served on the current input and output until the input ends;
a document that assembles none and was given no task has nothing to do, and the shell reports
that rather than exiting zero.

**Booting is the composition's work, called by the program.** The shell does not read an
instance document itself: it asks the composition for a running instance and hands it the
task, or the surface the document names, so what the shell decides is still only what to run
and what to write.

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
The shell ships with the harness, and it has no "disabled" configuration — a deployment that
runs no command line names no shell, rather than switching one off.

## When the answer is streamed

**A delta is progress, not the answer.** The model may produce text before it produces its reply;
those pieces go to the progress stream, because the answer stream carries the answer once. A
consumer that pipes the output receives exactly what the model concluded, which is the contract
this program already had; a reader watching the terminal sees the text arrive.

**A surface ends on the terminating event, not on the last piece of text.** The call emits its
terminating event after the format has produced everything, and a surface that closed on the last
piece would close one event early.
