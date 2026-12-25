# pike-agent-skills

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Pike 8.0](https://img.shields.io/badge/pike-8.0.1116_%7C_8.0.1956-informational.svg)](https://pike.lysator.liu.se/)
[![Verify](https://github.com/TheSmuks/pike-agent-skills/actions/workflows/verify.yml/badge.svg?branch=main)](https://github.com/TheSmuks/pike-agent-skills/actions/workflows/verify.yml)
[![Agents](https://img.shields.io/badge/agents-Copilot_%7C_Codex_%7C_Claude-8957e5.svg)](#install)

Skills that teach coding agents to work on [Pike](https://pike.lysator.liu.se/) code. For
GitHub Copilot, Codex, Claude, and anything that reads `SKILL.md` or `AGENTS.md`.

**Stock Pike only**: no third-party package, formatter or test framework.

| Skill | Answers |
|-------|---------|
| [`pike-module-layout`](skills/pike-module-layout/) | What `.pike`, `.pmod` and `module.pmod` become, how names resolve, why a module is not found |
| [`pike-runtime-discovery`](skills/pike-runtime-discovery/) | Does this API exist, what does it take, where is it defined |
| [`pike-testing`](skills/pike-testing/) | Writing and running `testsuite.in`, and the ways a Pike test run passes without testing |
| [`pike-build-and-docs`](skills/pike-build-and-docs/) | Does it compile, `//!` documentation, `.cmod` modules, installing a module |

They cover workflow. For syntax and types they tell the agent to ask the compiler.

## Install

**With an agent:** *"read [`INSTALL.md`](INSTALL.md) and install these skills"*. It picks the
method for its host and checks that the skills are found.

**As a plugin** for Claude Code or Codex:

```sh
claude plugin marketplace add TheSmuks/pike-agent-skills
claude plugin install pike-agent-skills@smuks-pike

codex plugin marketplace add https://github.com/TheSmuks/pike-agent-skills
codex plugin add pike-agent-skills@smuks-pike
```

**With the script**, from a clone:

```sh
cd your-project
../pike-agent-skills/install.sh --dry-run     # auto-detects what you use; shows what it would do
../pike-agent-skills/install.sh claude        # one target
../pike-agent-skills/install.sh --list        # what is installed where, and whether it is stale
../pike-agent-skills/install.sh --uninstall claude
```

| Target | Installs to | For |
|--------|-------------|-----|
| `copilot` | `./.github/skills/` and `./.github/instructions/` | GitHub Copilot, this project |
| `copilot-user` | `~/.copilot/skills/` | Copilot, all projects |
| `claude` | `~/.claude/skills/` | Claude, all projects |
| `claude-project` | `./.claude/skills/` and `CLAUDE.md` | Claude, this project |
| `codex` | `./.agents/skills/` and `AGENTS.md` | Codex, this project |
| `agents-user` | `~/.agents/skills/` | any agent, all projects |
| `agents` | `AGENTS.md` only | Cursor, Zed, Amp, anything that reads `AGENTS.md` |
| `/path/to/dir` | that directory | anything else |

`copilot skill add <clone>/skills` and `gh skill install TheSmuks/pike-agent-skills` also
work. Do not give `copilot skill add` a URL: it fetches only `SKILL.md`, without the
`references/`.

## What is in the repository

| File | Role |
|------|------|
| `skills/*/SKILL.md` | the skills, loaded when a task needs them |
| `AGENTS.md` | the most important rules, for tools that load rules at all times |
| `.github/instructions/pike.instructions.md` | the same text for Copilot, applied to Pike files |
| `verify.sh` | checks the skills against the Pike on your `PATH` |
| `EVAL.md` | questions to ask an agent by hand, with and without the skills |

## Verify

```sh
./verify.sh
```

It takes the commands and examples out of the skill text, runs them, and exits non-zero when
a statement no longer holds. Run it after a Pike upgrade. CI runs it on Ubuntu's packaged
Pike and on Pike 8.0.1116 built from source. Some checks need `m4`, `gcc`, `make`, `autoconf`
(on Debian and Ubuntu also `libnsl-dev`) or the `claude` command. What is skipped is counted
in the last line.

## Related

- [roxen-agent-skills](https://github.com/TheSmuks/roxen-agent-skills): skills for Roxen
  WebServer. Roxen modules are Pike programs, so both are useful together.
- [spec-kit-brownfield-pike](https://github.com/TheSmuks/spec-kit-brownfield-pike): Spec Kit
  brownfield extension with a Pike profile.

## License

MIT
