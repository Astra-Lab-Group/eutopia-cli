# Eutopia CLI

One task, one run, one output. The command-line shell for Eutopia: it takes a task, runs it
against an instance, and writes the answer to standard output.

A shell contains no harness logic. It translates, forwards and renders; a feature that needs
the harness's internal state means the protocol is missing a capability.

| Component | Responsibility |
|:--|:--|
| `eutopia-cli` | One task, one run, one output |

The contract for this component is in [`docs/reference/`](docs/reference/), in English and
Chinese, with a record that keeps the two sides in step.

## 中文

Eutopia 的命令行外壳：一个任务、一次运行、一份输出。它接下一个任务，对着一个实例运行它，
把答案写到标准输出。

**外壳不含 harness 逻辑。** 它翻译、转发与呈现；一个需要 harness 内部状态的功能，
说明协议缺一项能力。

| 组件 | 职责 |
|:--|:--|
| `eutopia-cli` | 一个任务、一次运行、一份输出 |

本组件的契约在 [`docs/reference/`](docs/reference/)，中英双语，并有记录文件保持两侧同步。
