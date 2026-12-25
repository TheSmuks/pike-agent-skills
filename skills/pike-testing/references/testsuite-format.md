# Testsuite Format Reference

## More macros (`testsuite.in`)

| Macro | Passes when |
|-------|-------------|
| `test_any_equal([[ statements ]], value)` | the returned value is `equal()` to `value` |
| `test_do([[ statements ]])` | the statements run without an error |
| `test_compile([[ statements ]])` | they compile |
| `test_compile_error([[ statements ]])` | they do not compile |
| `test_compile_any([[ declarations ]])`, `test_compile_error_any` | the same for a whole file |
| `cond([[ expression ]], [[ tests ]])` | runs the tests only when the expression is true |

Each test is compiled by itself, so a variable of one is not visible in the next. Constants
added with `add_constant()` in a `test_do` are.

## Expanded format (`testsuite`)

```
<label>:<line>: test <n>, expected result: <KIND>
mixed a() { return ...; }
....
```

`EQ` and `EQUAL` also need `mixed b()`, the expected value. `TRUE`, `FALSE`, `RUN` and
`EVAL_ERROR` need only `a()`. `COMPILE`, `COMPILE_ERROR` and `COMPILE_WARNING` take code in
place of `a()`. A line of exactly four dots ends a test. Label and line appear in failure
messages only.

A failure prints both values:

```
o->a(): 2
o->b(): 3
Failed tests: 1.
```

## Flags of `pike -x test_pike`

| Flag | Effect |
|------|--------|
| `-v2` | names each test before it runs; `-v3` also prints its code |
| `-f` | stops at the first failure |
| `-a`, `--auto=<dir>` | finds and runs every file named `testsuite` below the directory |
| `--no-watchdog` | does not start the second process that watches for a hang |

Several files can be given at once.
