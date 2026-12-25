---
name: pike-build-and-docs
description: >
  Check that Pike code compiles, extract and render //! autodoc, build .cmod C modules, and
  install Pike modules, with stock tools only. Use when you want to check Pike files without
  running them, write or render Pike documentation comments, work with .cmod files, package
  or install a Pike module, or set up a Pike build, lint or docs step in CI.
  Triggers on: compile_file, does it compile, pike -x module, precompile, cmod, C module,
  autodoc, extract_autodoc, //! comments, Pike build, install Pike module, monger, refdoc.
---

# Pike Build and Docs

**Pure Pike has no build step.** `.pike` and `.pmod` files compile when they are loaded. Only
`.cmod` files need building.

`pike -x` lists the tools that come with Pike. On Debian and Ubuntu, `precompile`, `module`,
`monger`, `extract_autodoc` and `join_autodoc` are in the package `pike8.0-dev`; without it
`pike -x` says `Could not resolve Tools.Standalone.<tool>`.

## Does it compile?

```bash
pike -M lib -e 'compile_file("lib/Shop.pmod/module.pmod");'
```

Errors go to stderr as `file:line:message` and the exit code is 10; a clean file, or one with
only warnings, exits 0. Without `-M <root>` every module of the project is an
`Undefined identifier`. The file's `main()` does not run, but modules it refers to are
loaded, and their variable initialisers do run.

Not a compile check: `pike -c file` (`Unknown option -c.`) and `pike file`, which runs it.

A whole tree:

```bash
fail=0; n=0
for f in $(find . -type f \( -name '*.pike' -o -name '*.pmod' \)); do
  n=$((n + 1))
  out=$(pike -M lib -e "compile_file(\"$f\");" 2>&1) || { echo "$out" | head -5; fail=1; }
done
echo "$n files checked"
[ "$n" -gt 0 ] && [ "$fail" -eq 0 ]
```

`-type f` matters: `.pmod` is also the name of directories, and `compile_file()` of a
directory, or of a file that does not exist, fails with `Bad argument 1 to cpp()`.

Roxen modules need a running Roxen: that they fail here says nothing about them. See the
`roxen-modules` skill.

## Documentation

```pike
//! Prices and VAT.

constant VAT = 25;

//! Adds VAT.
//! @param net
//!   Price without VAT.
//! @returns
//!   Price with VAT.
float with_vat(float net) { return net * (100 + VAT) / 100; }
```

**Put a blank line before every `//!` block, and none between the block and its
declaration.**

- No blank line before it, after another declaration: extraction stops with
  `doc + decl + doc is forbidden!` or `decl + doc + decl is forbidden!`.
- A blank line after it: the text documents the whole module or class, without a warning.
  That is how the first block above works.

Extract, join and render:

```bash
X=$(mktemp -d)
pike -x extract_autodoc --srcdir=lib --builddir="$X"
grep -rq '<doc>' "$X" || { echo "no documentation extracted"; exit 1; }
pike -x join_autodoc "$X.xml" "$X"
pike -x autodoc_to_html "$X.xml" api.html
```

- The build directory must exist and lie outside the source tree. Inside it, nothing is
  extracted and the exit code is 0.
- Files without documentation also get an `.xml`, so look for `<doc>`, not for files.
- Keep the joined file outside the build directory, or the next join adds it to itself.
- The first bad file stops the run with exit code 1. `--keep-going` skips it, but exits 0.

Tags and the other ways to call the tools: `references/autodoc-tags.md`.

## C modules

```bash
pike -x precompile hello.cmod > hello.c
gcc -shared -fPIC $(pike -x cflags) -I"$(pike -x module --query=include_path)" hello.c -o hello.so
pike -M . -e 'write("%O\n", hello.add(2, 3));'
```

`precompile` is Pike; the second step needs a C compiler. `cflags` alone is not enough:
without the `-I`, `global.h` is not found.

When the project has `configure.in` and `Makefile.in`, run `pike -x module` in that directory
instead. It runs autoconf, configure and make. If configure says `C compiler cannot create
executables`, read `config.log`: on Debian and Ubuntu the packaged Pike links with `-lnsl`, so
install `libnsl-dev` as well.

## Installing

`pike -x module` does nothing for a module without a `Makefile.in`: it prints `No Makefile.`
and exits 0. **Install a pure Pike module by copying its `.pmod` into a directory on the
module path**, such as `pike -x module --query=system_module_path`, or point
`PIKE_MODULE_PATH` at it. For a C module, `pike -x module install` copies to that system
directory and `local_install` to `~/lib/pike/modules`, which Pike does not search by itself.

Check it from another directory:
`pike -e 'write("%O\n", undefinedp(master()->resolv("Shop")));'` prints 0.

`pike -x monger` downloads and installs published modules. Pike has no manifest or lockfile
per project.
