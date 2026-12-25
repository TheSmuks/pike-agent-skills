---
applyTo: "**/*.pike,**/*.pmod,**/*.cmod,**/*.inc,**/*.rjs,**/testsuite,**/testsuite.in"
---

# Pike Working Rules

The rules that prevent the most mistakes in Pike code. The full skills are in `skills/` of
[pike-agent-skills](https://github.com/TheSmuks/pike-agent-skills).

## Ask Pike, do not recall

```sh
pike -e 'write("%O\n", undefinedp(master()->resolv("Standards.JSON")));'  # 0 = exists
pike -e 'write("%O\n", _typeof(Stdio.File()->read));'                     # signature
pike -e 'write("%O\n", Function.defined(Stdio.read_file));'               # file:line of a function
pike -e 'write("%O\n", Program.defined(Stdio.File));'                     # file:line of a class
pike -M lib -e 'compile_file("lib/Foo.pmod");'                            # does it compile?
```

## Modules

- `Foo.pike` is a class (`Foo()`). `Foo.pmod`, a file or a directory, is a module
  (`Foo.fn()`). The extension decides: `module.pmod` inside the directory is optional and
  holds the module's own symbols.
- Names resolve from the module path, not from the script's directory. Use
  `pike -M <dir> script.pike`; `pike --show-paths` prints the path.
- `Undefined identifier Foo.` means that `Foo` is not on the path, or that its own file does
  not compile.
- Functions are `lower_case`, classes and modules `CamelCase`. Do not unify them.

## Tests

- Tests live beside the module as `testsuite.in`. That is m4 source, so expand it first:
  ```sh
  "$(pike -x module --query=include_path)/mktestsuite" testsuite.in > testsuite
  pike -M lib -x test_pike testsuite
  ```
- **Never run `test_pike` on `testsuite.in`**: it runs nothing and exits 0. Check that
  `Total tests:` is not 0.
- `test_pike` prints on stderr. `| tee` misses the output and hides the exit code.
- `Tools.Testsuite.report_result()` does not set the exit code: `return fail ? 1 : 0;`.

## Documentation and builds

- `//!` comments stand directly above the declaration, with a blank line before the block.
  Without that blank line `extract_autodoc` fails; with one after the block, the text
  documents the whole module.
- Pure Pike has no build step. Only `.cmod` files do: `pike -x precompile` makes the `.c`,
  a C compiler makes the `.so`.

Roxen has its own module system, RXML tags and request handling: use
[roxen-agent-skills](https://github.com/TheSmuks/roxen-agent-skills) as well.
