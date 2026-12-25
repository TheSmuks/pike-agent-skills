---
name: pike-module-layout
description: >
  How Pike finds code: what .pike files, .pmod files and .pmod directories become, how the
  module path resolves dotted names, and how the files of one project refer to each other.
  Use when creating a Pike module or program, deciding where a file belongs, mapping an
  unfamiliar Pike project, or fixing "Undefined identifier X" for a module, "Index 'x' not
  present in module Y" or "Error looking up 'X' in module Y".
  Triggers on: pmod, module.pmod, module path, PIKE_MODULE_PATH, -M flag, namespace,
  inherit, import, module not found, Pike project layout, where to put.
---

# Pike Module Layout

For syntax and types, compile a small program with `pike`: the compiler decides. How to
compile without running is in the `pike-build-and-docs` skill.

## What a path becomes

| On disk | Is | Use |
|---------|----|-----|
| `Foo.pike` | a class `Foo` | `Foo()` makes an instance |
| `Foo.pmod` (file) | a module `Foo` | `Foo.fn()` |
| `Foo.pmod/` (directory) | a module `Foo` | `Foo.Bar`, one name per file inside |
| `Foo.pmod/module.pmod` | the directory module's own symbols | `Foo.fn()` |

**The extension decides, not a marker file.** `module.pmod` is optional: `Protocols.pmod/`
in Pike's own library has none, so a search for `module.pmod` files misses it.

Start with a `Foo.pmod` file. When something must nest inside it, move it to
`Foo.pmod/module.pmod`: every `Foo.fn()` keeps working.

When two things claim one name, Pike does not warn:

- `Foo.pmod` beats `Foo.pike` in the same directory.
- A symbol in `module.pmod` beats a file of that name beside it.
- An earlier module path root beats a later one, so a local module can hide a stdlib one.

## The module path

```bash
pike --show-paths                        # where Pike looks now
pike -M lib bin/run.pike                 # search lib/ first, for this run
PIKE_MODULE_PATH=lib pike bin/run.pike   # the same; -M goes before it
```

**The script's own directory is not searched.** With `Shop.pmod` beside `run.pike`,
`pike run.pike` says `Undefined identifier Shop.` Use `-M .`, or write `.Shop` in the code.
`add_module_path()` in the same file is too late: its names are looked up at compile time.

## Naming another file

| Written | Looked up |
|---------|-----------|
| `Shop.Cart` | on the module path; works from every file |
| `.Cart` | beside the file that says it. There is no `..Cart`: use the full name |
| `inherit "Helper";`, `(program)"Helper.pike"` | beside the file that says it, not in the current directory |
| `YMD::cYear` | in this file: `YMD` is the label of an `inherit Calendar.YMD:YMD;`, not a module |

`import Foo;` makes the names in module `Foo` usable without the prefix. `inherit Foo;` is
for a class or a `.pmod` file: when `Foo.pmod` is a directory it compiles but brings in none
of its functions.

## When a name does not resolve

| Pike says | Cause |
|-----------|-------|
| `Undefined identifier Foo.` | The directory holding `Foo.pmod` is not on the module path, or `Foo.pmod` itself does not compile. In the second case its own errors come first |
| `Index 'x' not present in module Foo.` | No such name; or a directory in between lacks the `.pmod` extension; or `Foo` is a `.pike`, so it is `Foo()->x()` |
| `Error looking up 'X' in module Foo.` | `Foo.pmod/X.pike` does not compile. Its errors are printed above |

The lines after the first one ("Attempt to call a non function value", "Calling a void
expression") are only consequences.

A bare name in unfamiliar code may come from an `import` or `inherit` at the top of the file:
read those lines before you call it missing. To find the file behind a name, or list what a
module holds, use the `pike-runtime-discovery` skill.

## Example

```
app/
├── bin/run.pike              pike -M lib bin/run.pike
└── lib/
    └── Shop.pmod/
        ├── module.pmod       Shop.with_vat()
        ├── testsuite.in      tests of Shop, see the pike-testing skill
        └── Cart.pmod/
            ├── module.pmod   Shop.Cart.make()
            └── Basket.pike   Shop.Cart.Basket()
```

Functions and variables are `lower_case`; classes and modules are `CamelCase`, and so are
their files. That mix is normal Pike: do not unify it. A file name must be a valid
identifier, so `foo-bar.pmod` cannot be reached.
