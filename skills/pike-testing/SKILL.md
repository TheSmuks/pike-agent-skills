---
name: pike-testing
description: >
  Write and run Pike tests with stock Pike: testsuite.in files, expanding them with
  mktestsuite (m4), running them with pike -x test_pike, and two ways without m4. Use when
  adding tests to a Pike project, running an existing Pike test suite, wiring Pike tests
  into CI, or when a Pike test run reports zero tests or passes suspiciously.
  Triggers on: testsuite, testsuite.in, test_pike, mktestsuite, Tools.Testsuite, Pike
  tests, pike test runner, red green, zero tests, Pike CI.
---

# Pike Testing

## Two ways to pass without testing anything

1. `testsuite.in` is m4 source. `pike -x test_pike testsuite.in` does not expand it: it runs
   nothing, prints `Total tests: 0` and exits 0.
2. `test_pike` prints everything, the total too, on **stderr**. `test_pike … | tee log`
   leaves the log empty, and the pipe replaces the exit code with that of `tee`.

## Write

Put `testsuite.in` beside the code it tests, in the module's directory. Pike's own source
tree does that; an installed Pike has no testsuites to copy from.

```
test_eq(1+1, 2)
test_equal(({1,2}), ({1,2}))
test_true(arrayp(({1,2})))
test_false(stringp(5))
test_any([[ int x = 3; return x*2; ]], 6)
test_eval_error([[ error("Expected.\n"); ]])
dnl test_eq(1, 2)
```

- `test_eq` compares with `==`, which is identity for arrays, mappings and multisets. Use
  `test_equal` for those.
- `test_any` runs statements and compares what they `return`; `test_eval_error` passes when
  its statements throw.
- Put `[[ ]]` around an argument with a comma inside a string: `test_eq([["a,b"]], x)`.
  Commas inside `()` are safe.
- Only `dnl` disables a line. A test behind `//` or `#` still runs.

## Run

```bash
"$(pike -x module --query=include_path)/mktestsuite" testsuite.in > testsuite
pike -M lib -x test_pike testsuite
```

`-M` names the directory that holds your `.pmod`. Without it every test of your own module
fails with `Undefined identifier`. `testsuite` is generated: do not commit it.

The exit code is 0 when all tests pass, 1 when one fails, 2 when the file is missing. See a
new test fail once before you trust it.

## CI

```bash
set -e
"$(pike -x module --query=include_path)/mktestsuite" testsuite.in > testsuite
pike -M lib -x test_pike testsuite > log 2>&1 || { cat log; exit 1; }
cat log
grep -q 'Total tests: [1-9]' log    # fails when nothing ran
```

`mktestsuite` needs `m4`. On Debian and Ubuntu it is in the package `pike8.0-dev`, like
`pike -x module`.

## Without m4

`test_pike` reads this expanded format, which you can write by hand or generate:

```
mymodule:1: test 1, expected result: EQ
mixed a() { return 1+1; }
mixed b() { return 2; }
....
mymodule:2: test 2, expected result: TRUE
mixed a() { return stringp("x"); }
....
```

When tests need setup or fixtures, a plain program is simpler. **You must return the exit
code yourself**; `Tools.Testsuite.report_result()` only prints:

```pike
int main() {
  int ok, fail;
  void check(string name, int cond) {
    if (cond) ok++;
    else { fail++; werror("FAIL: %s\n", name); }
  };
  check("upper_case", upper_case("pike") == "PIKE");
  Tools.Testsuite.report_result(ok, fail);
  return fail ? 1 : 0;
}
```

More macros, the kinds of the expanded format and flags: `references/testsuite-format.md`.
