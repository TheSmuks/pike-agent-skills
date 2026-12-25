---
name: pike-runtime-discovery
description: >
  Ask a live Pike what exists instead of recalling it: whether a module or function exists,
  what arguments it takes, what a module or class holds, which file and line define it, and
  how to read a run-time error. Uses only stock Pike (pike -e). Use before writing code
  against a Pike API, when locating the source of a symbol, or when Pike code fails at run
  time.
  Triggers on: what modules, does this function exist, function signature, Pike API,
  hilfe, indices, _typeof, describe_backtrace, Pike REPL, symbol lookup, resolv,
  Program.defined, Function.defined, where is this defined.
---

# Pike Runtime Discovery

`pike -e '<statements>'` asks the installed Pike. Do that before you write code against an
API: names and signatures differ between versions, and memory of Pike is unreliable. Add
`-M <dir>` to ask about the project's own modules.

## What is its signature?

```bash
pike -e 'write("%O\n", _typeof(Stdio.File()->read));'
# function(void | int, void | int(1bit) : string(8bit))
```

Arguments stand before the colon, the return type after it, `void |` marks an optional one.
For a class, `_typeof(Stdio.File)` gives the constructor.

## What is in it?

```bash
pike -e 'write("%O\n", indices(Standards.JSON));'   # a module
pike -e 'write("%O\n", indices(Stdio.File()));'     # a class: make an instance
```

`indices(Stdio.File)`, without the parentheses, is an empty array. `indices()` of a project
module leaves out the files that do not compile and prints their errors.

## Does it exist?

```bash
pike -e 'write("%O\n", undefinedp(master()->resolv("No.Such.Module")));'    # 1: missing
pike -e 'write("%O\n", undefinedp(master()->resolv("Standards.JSON")));'    # 0: exists
```

- Give the full dotted name. A name that code uses bare after `import A;` is `A.B` here.
- Do not use a plain truth test: an existing constant can be 0.
- When the file exists but does not compile, `resolv()` throws and prints its errors.

Inside a program, `#if constant(Foo.Bar)` tests the same at compile time.

## Where is it defined?

| For | Ask |
|-----|-----|
| a class | `Program.defined(Stdio.File)` |
| a function or method | `Function.defined(Stdio.read_file)` |
| a module that is one file | `Program.defined(object_program(Standards.JSON))` |
| a module that is a directory | no call: the answer is `master.pike`. Look for `<Name>.pmod/` under the roots of `pike --show-paths` |

```bash
pike -e 'write("%O\n", Function.defined(Stdio.read_file));'   # "<path>/Stdio.pmod/module.pmod:<line>"
```

The wrong one of the two throws `Bad argument 1`. A path to a `.c` or `.cmod` file is from
the machine that built Pike: the symbol is written in C and its source is not installed. `0`
means Pike does not know. The `//!` comment above the reported line is the documentation.

## Why did it fail?

An uncaught error prints its message and a backtrace. For a caught one:

```pike
mixed err = catch { risky(); };
if (err) werror("%s", describe_backtrace(err));    // message, then file:line of each call
werror("%O is %O\n", v, _typeof(v));               // any value and its type, to stderr
```

To learn whether a file compiles at all, see the `pike-build-and-docs` skill.

## Several statements that share state

`pike -e` takes several statements. For a session, pipe lines into the REPL:
`printf 'int x = 3;\nx*2;\n' | pike -x hilfe`. It prints each value as `(1) Result: 6` and
exits 0 even when a line fails, so read its output.
