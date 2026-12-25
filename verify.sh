#!/bin/sh
# Check what the skills say against the Pike on PATH. Exits non-zero when a statement no
# longer holds.
#
# Commands and examples are taken out of the skill text (block, line), not typed again
# here: a copy stays green when the text is wrong.
#
# Usage: ./verify.sh

set -u

ALL=$(mktemp -d)
trap 'rm -rf "$ALL"' EXIT

HERE=$(cd "$(dirname "$0")" && pwd)
LAYOUT=$HERE/skills/pike-module-layout/SKILL.md
DISCOVERY=$HERE/skills/pike-runtime-discovery/SKILL.md
TESTING=$HERE/skills/pike-testing/SKILL.md
FORMAT=$HERE/skills/pike-testing/references/testsuite-format.md
BUILD=$HERE/skills/pike-build-and-docs/SKILL.md
TAGS=$HERE/skills/pike-build-and-docs/references/autodoc-tags.md
RULES=$HERE/AGENTS.md

echo() { printf '%s\n' "$*"; }   # the echo of dash turns \n into a line break

# The results are counted from these lines at the end.
ok()   { printf '  ok   %s\n' "$1"; }
bad()  { printf '  FAIL %s\n' "$1"; [ $# -gt 1 ] && printf '       %s\n' "$2"; return 0; }
skip() { printf '  --   %s (skipped)\n' "$1"; }

is() { # is <label> <exact output> <command...>
  label=$1; want=$2; shift 2
  got=$("$@" 2>&1)
  if [ "$got" = "$want" ]; then ok "$label"
  else bad "$label" "expected '$want', got: $(printf '%s' "$got" | head -3 | tr '\n' '|')"; fi
}

has() { # has <label> <part of the output> <command...>
  label=$1; want=$2; shift 2
  got=$("$@" 2>&1)
  case "$got" in
    *"$want"*) ok "$label" ;;
    *) bad "$label" "expected '$want', got: $(printf '%s' "$got" | head -3 | tr '\n' '|')" ;;
  esac
}

exits() { # exits <label> <exit code> <command...>
  label=$1; want=$2; shift 2
  "$@" >/dev/null 2>&1; got=$?
  if [ "$got" -eq "$want" ]; then ok "$label"; else bad "$label" "expected exit $want, got $got"; fi
}

block() { # block <file> <marker>: the first fenced block that contains the marker
  out=$(awk -v m="$2" '
    /^ *```/ { if (inside) { if (hit) { printf "%s", buf; exit } inside = 0 } else { inside = 1; hit = 0; buf = "" } next }
    inside   { buf = buf $0 "\n"; if (index($0, m)) hit = 1 }' "$1")
  [ -n "$out" ] || echo "verify.sh: no block with '$2' in $1" >&2
  printf '%s\n' "$out"
}

line() { # line <file> <marker>: the first line that contains the marker
  grep -F -m 1 -- "$2" "$1" || echo "echo \"verify.sh: no line with '$2' in $1\"; false"
}

doc() { # doc <file> <marker>: run that line of the text as a command
  sh -c "$(line "$1" "$2")"
}

expr_of() { pike -M "${ROOT:-lib}" -e "write(\"%O\n\", $1);"; }   # the value of an expression

command -v pike >/dev/null 2>&1 || { echo "pike not found in PATH"; exit 1; }
echo "Pike: $(pike --version 2>&1 | head -1)"
echo

# The tree drawn in pike-module-layout. Each section makes its own and works inside it, so
# the sections can run at the same time.
project() { # project <name>
  TMP=$ALL/$1; APP=$TMP/app; SHOP=$APP/lib/Shop.pmod
  mkdir -p "$APP/bin" "$SHOP/Cart.pmod"
  block "$BUILD" 'float with_vat' > "$SHOP/module.pmod"
  echo 'object make(float p) { return Shop.Cart.Basket(p); }' > "$SHOP/Cart.pmod/module.pmod"
  echo 'float p; void create(float x) { p = x; } float gross() { return Shop.with_vat(p); }' \
    > "$SHOP/Cart.pmod/Basket.pike"
  echo 'int main() { write("%O\n", Shop.Cart.make(100.0)->gross()); return 0; }' > "$APP/bin/run.pike"
  cd "$APP" || exit 1
}
# Debian and Ubuntu put an empty site directory first, so the root that holds Stdio.pmod is meant.
STDLIB=$(pike -e 'foreach (master()->pike_module_path; ; string root)
  if (file_stat(root + "/Stdio.pmod")) { write("%s", root); break; }')
[ -d "$STDLIB" ] || { echo "no root on the module path holds Stdio.pmod"; exit 1; }

# ---------------------------------------------------------------- module layout
layout() {
echo "pike-module-layout"
project layout

is "pike -M lib runs the example project" 125.0 doc "$LAYOUT" "pike -M lib bin/run.pike   "
is "PIKE_MODULE_PATH does the same" 125.0 doc "$LAYOUT" "PIKE_MODULE_PATH=lib pike"
has "--show-paths prints the module path" "Module path" doc "$LAYOUT" "pike --show-paths"

mkdir -p k/NoMark.pmod k/Dir.pmod k/Two.pmod k/Sym.pmod k/Mid.pmod/Net k/Broken.pmod k/A.pmod k/sub
echo 'string w() { return "file"; }'        > k/Flat.pmod
echo 'string w() { return "in dir"; }'      > k/NoMark.pmod/G.pike
echo 'string w() { return "module.pmod"; }' > k/Dir.pmod/module.pmod
echo 'string w() { return "class"; }'       > k/Prog.pike
echo 'string w() { return "pmod"; }'        > k/Two.pmod/module.pmod
echo 'string w() { return "pike"; }'        > k/Two.pike
echo 'string Y() { return "symbol"; }'      > k/Sym.pmod/module.pmod
echo 'string w() { return "file"; }'        > k/Sym.pmod/Y.pike
echo 'int f() { return 1; }'                > k/Mid.pmod/Net/S.pike
echo 'int f() { return no_such(); }'        > k/Broken.pmod/X.pike
echo 'int f() { return 1; }'                > k/Broken.pmod/Fine.pike
echo 'int f() { return no_such(); }'        > k/BadFile.pmod
echo 'string w() { return "A.B"; }'         > k/A.pmod/B.pike
echo 'string w() { return .B()->w(); }'     > k/A.pmod/Sib.pike
echo 'string w() { return ..Flat.w(); }'    > k/A.pmod/Up.pike
echo 'constant ZERO = 0;'                   > k/Const.pmod
echo 'int f() { return 1; }'                > k/foo-bar.pmod
ROOT=k
is "Foo.pike is a class" '"class"' expr_of 'Prog()->w()'
is "a Foo.pmod file is a module" '"file"' expr_of 'Flat.w()'
is "a Foo.pmod directory needs no module.pmod" '"in dir"' expr_of 'NoMark.G()->w()'
is "module.pmod holds the directory module's symbols" '"module.pmod"' expr_of 'Dir.w()'
if [ -d "$STDLIB/Protocols.pmod" ] && [ ! -e "$STDLIB/Protocols.pmod/module.pmod" ]; then
  ok "Protocols.pmod in the stdlib has no module.pmod"
else bad "Protocols.pmod in the stdlib has no module.pmod"; fi
mkdir k/Tmp.pmod && mv k/Flat.pmod k/Tmp.pmod/module.pmod && mv k/Tmp.pmod k/Flat.pmod
is "moving Foo.pmod to Foo.pmod/module.pmod keeps Foo.fn()" '"file"' expr_of 'Flat.w()'
is "Foo.pmod beats Foo.pike" '"pmod"' expr_of 'Two.w()'
is "a symbol in module.pmod beats a file beside it" '"symbol"' expr_of 'Sym.Y()'
mkdir -p r1 r2
echo 'string w() { return "first"; }'  > r1/R.pmod
echo 'string w() { return "second"; }' > r2/R.pmod
is "an earlier root beats a later one" first pike -M r1 -M r2 -e 'write(R.w());'
is "-M goes before PIKE_MODULE_PATH" first env PIKE_MODULE_PATH=r2 pike -M r1 -e 'write(R.w());'

echo 'int main() { write(R.w()); return 0; }' > r1/plain.pike
echo 'int main() { write(.R.w()); return 0; }' > r1/dot.pike
echo 'int main() { add_module_path(__DIR__); write(R.w()); return 0; }' > r1/late.pike
has "the script's directory is not searched" "Undefined identifier R." pike r1/plain.pike
is "-M . makes it searched" first sh -c 'cd r1 && pike -M . plain.pike'
is ".Name finds the module beside the script" first pike r1/dot.pike
has "add_module_path() in the same file is too late" "Undefined identifier R." pike r1/late.pike

is ".Name finds a sibling inside a module" '"A.B"' expr_of 'A.Sib()->w()'
has "there is no ..Name" "Up.pike:1:syntax error" expr_of 'A.Up()'
echo 'string w() { return "root"; }' > k/Helper.pike
echo 'string w() { return "sub"; }'  > k/sub/Helper.pike
echo 'inherit "Helper"; int main() { write(w() + ((program)"Helper.pike")()->w()); return 0; }' > k/sub/U.pike
is "string paths resolve beside the file, not in the current directory" subsub \
  sh -c 'cd k && pike sub/U.pike'
if grep -q '^inherit Calendar.YMD:YMD;' "$STDLIB/Calendar.pmod/Gregorian.pmod" &&
   grep -q 'inherit YMD::cYear;' "$STDLIB/Calendar.pmod/Gregorian.pmod"; then
  ok "YMD::cYear is the label of an inherit in the same file"
else bad "YMD::cYear is the label of an inherit in the same file"; fi
echo 'import Dir; int main() { write(w()); return 0; }'   > k/imp.pike
echo 'inherit Dir; int main() { write(w()); return 0; }'  > k/inh.pike
echo 'inherit Const; int main() { write("%d", ZERO); return 0; }' > k/inhfile.pike
is "import brings in the names of a directory module" module.pmod pike -M k k/imp.pike
has "inherit of a directory module does not" "k/inh.pike:1:Undefined identifier w." pike -M k k/inh.pike
is "inherit of a .pmod file does" 0 pike -M k k/inhfile.pike

has "message for a module that is not on the path" "Undefined identifier Nope." expr_of 'Nope.x()'
has "a .pmod file that does not compile gives the same message" "Undefined identifier BadFile." expr_of 'BadFile.f()'
has "its own errors are printed" "BadFile.pmod:1:Undefined identifier no_such." expr_of 'BadFile.f()'
has "message for a missing name" "Index 'nope' not present in module Dir." expr_of 'Dir.nope()'
has "a directory without .pmod is not seen" "Index 'Net' not present in module Mid." expr_of 'Mid.Net.S()'
has "a class used as a module" "Index 'w' not present in module Prog." expr_of 'Prog.w()'
has "message for a member that does not compile" "Error looking up 'X' in module Broken." expr_of 'Broken.X()'
has "its errors come too" "X.pike:1:Undefined identifier no_such." expr_of 'Broken.X()'
has "a hyphen in a file name makes it unreachable" "Undefined identifier foo." expr_of 'foo-bar.f()'

cat > names.pike <<'EOP'
int main() {
  int f, lower, p, upper;
  foreach (({ "Stdio", "Array", "String", "Protocols.HTTP", "Process", "Calendar", "Thread" }), string m) {
    mixed o = master()->resolv(m);
    foreach (indices(o), string n) {
      mixed v = o[n];
      if (n[0] == '_') continue;
      if (programp(v)) { p++; upper += n[0] >= 'A' && n[0] <= 'Z'; }
      else if (functionp(v)) { f++; lower += n == lower_case(n); }
    }
  }
  write("%d %d\n", f && lower * 100 / f >= 95, p && upper * 100 / p >= 80);
  return 0;
}
EOP
is "stdlib functions are lower_case and classes CamelCase" "1 1" pike names.pike
MODFILES=$(find "$STDLIB" -name '*.pmod' ! -name module.pmod | wc -l)
LOWMODS=$(find "$STDLIB" -name '[a-z]*.pmod' ! -name module.pmod | wc -l)
if [ "$MODFILES" -gt 0 ] && [ $((LOWMODS * 5)) -lt "$MODFILES" ]; then ok "stdlib module files are CamelCase"
else bad "stdlib module files are CamelCase" "$LOWMODS of $MODFILES start in lower case"; fi
}

# ------------------------------------------------------------ runtime discovery
discovery() {
echo "pike-runtime-discovery"
project discovery
ROOT=k
mkdir -p k/A.pmod k/Broken.pmod
echo 'constant ZERO = 0;' > k/Const.pmod
echo 'int f() { return 1; }' > k/A.pmod/B.pike
echo 'int f() { return 1; }' > k/Broken.pmod/Fine.pike
echo 'int f() { return no_such(); }' > k/Broken.pmod/X.pike

is "_typeof() of a method, as documented" "$(line "$DISCOVERY" '# function(void | int' | cut -c3-)" \
  doc "$DISCOVERY" '_typeof(Stdio.File()->read)'
has "_typeof() of a class is its constructor" "object(is Stdio.File))" expr_of '_typeof(Stdio.File)'
has "indices() of a module" '"encode"' doc "$DISCOVERY" 'indices(Standards.JSON)'
has "indices() of an instance" '"read"' doc "$DISCOVERY" 'indices(Stdio.File())'
is "indices() of a class is empty" '({ })' expr_of 'indices(Stdio.File)'
IDX=$(pike -M k -e 'write("%O\n", indices(Broken));' 2>/dev/null)
case "$IDX" in *'"X"'*) bad "indices() leaves out a file that does not compile" "$IDX" ;;
  *'"Fine"'*) ok "indices() leaves out a file that does not compile" ;;
  *) bad "indices() leaves out a file that does not compile" "$IDX" ;; esac
has "and prints its errors" "Undefined identifier no_such." expr_of 'indices(Broken)'

is "resolv() of a missing module" 1 doc "$DISCOVERY" 'resolv("No.Such.Module")'
is "resolv() of an existing module" 0 doc "$DISCOVERY" 'resolv("Standards.JSON")'
is "a bare imported name does not resolve" 1 expr_of 'undefinedp(master()->resolv("B"))'
is "the full name does" 0 expr_of 'undefinedp(master()->resolv("A.B"))'
is "an existing constant can be 0" 0 expr_of 'undefinedp(master()->resolv("Const.ZERO"))'
is "so a truth test misses it" 1 expr_of '!master()->resolv("Const.ZERO")'
exits "resolv() throws when the file does not compile" 10 expr_of 'master()->resolv("Broken.X")'
printf '#if constant(No.Such)\nconstant a = 1;\n#else\nconstant a = 0;\n#endif\n#if constant(Stdio.File)\nconstant b = 1;\n#endif\nint main() { write("%%d%%d", a, b); return 0; }\n' > const.pike
is "#if constant() tests at compile time" 01 pike const.pike

DEF=$(expr_of 'Program.defined(Stdio.File)')
if printf '%s' "$DEF" | grep -Eq '^"/.*/Stdio.pmod/module.pmod:[0-9]+"$'; then ok "Program.defined() of a class"
else bad "Program.defined() of a class" "$DEF"; fi
DEF=$(doc "$DISCOVERY" "Function.defined(Stdio.read_file));'")
FILE=$(printf '%s' "$DEF" | tr -d '"'); LINE=${FILE##*:}; FILE=${FILE%:*}
# The reported line is the one where the body opens.
if sed -n "$((LINE - 2)),${LINE}p" "$FILE" 2>/dev/null | grep -q 'read_file('; then ok "Function.defined() names the line of a function"
else bad "Function.defined() names the line of a function" "$DEF"; fi
if sed -n "1,${LINE}p" "$FILE" 2>/dev/null | tail -30 | grep -q '//!'; then ok "its documentation stands above that line"
else bad "its documentation stands above that line"; fi
has "Program.defined() of a function throws" "Bad argument 1" expr_of 'Program.defined(Stdio.read_file)'
has "Function.defined() of a class throws" "Bad argument 1" expr_of 'Function.defined(Protocols.HTTP.Query)'
has "a one-file module" 'Standards.pmod/JSON.pmod' expr_of 'Program.defined(object_program(Standards.JSON))'
has "a directory module answers master.pike" 'master.pike' expr_of 'Program.defined(object_program(Protocols.HTTP))'
DEF=$(expr_of 'Program.defined(Stdio.Buffer)' | tr -d '"')
if printf '%s' "$DEF" | grep -q '\.cmod:' && [ ! -e "${DEF%:*}" ]; then
  ok "a symbol in C gives a path that does not exist here"
else bad "a symbol in C gives a path that does not exist here" "$DEF"; fi
is "0 when Pike does not know" 0 expr_of 'Function.defined(sizeof)'

{ echo 'void risky() { error("Oops.\n"); }'; echo 'int main() { mixed v = ({ 1 });'
  block "$DISCOVERY" 'describe_backtrace(err)'; echo 'return 0; }'; } > bt.pike
has "describe_backtrace() starts with the message" "Oops." pike bt.pike
has "and names file:line of the caller" "bt.pike:3: /main()->main()" pike bt.pike
has "%O and _typeof() show a value and its type" "is array(int" pike bt.pike
exits "an uncaught error exits 10" 10 pike -e 'error("x\n");'
HILFE=$(line "$DISCOVERY" 'pike -x hilfe`' | sed 's/^`\([^`]*\)`.*/\1/')
has "hilfe takes piped lines" "(1) Result: 6" sh -c "$HILFE"
exits "hilfe exits 0 after a failed line" 0 sh -c 'echo "no_such();" | pike -x hilfe'
}

# ---------------------------------------------------------------------- testing
testing() {
echo "pike-testing"
project testing
cd "$SHOP" || exit 1
block "$TESTING" 'test_eval_error([[ error' > testsuite.in
has "the unexpanded .in runs nothing" "Total tests: 0" pike -x test_pike testsuite.in
exits "and exits 0" 0 pike -x test_pike testsuite.in
is "test_pike prints nothing on stdout" "" sh -c 'pike -x test_pike testsuite.in 2>/dev/null'

MKTS=$(pike -x module --query=include_path 2>/dev/null)/mktestsuite
if [ -x "$MKTS" ] && command -v m4 >/dev/null 2>&1; then
  expand() { "$MKTS" "$1.in" > "$1"; }
  RUN=$(line "$TESTING" '/mktestsuite" testsuite.in > testsuite')
  exits "the documented command expands a testsuite" 0 sh -c "$RUN"
  WANT=$(grep -c '^test_' testsuite.in)
  has "every documented macro passes, and dnl disables a line" "Total tests: $WANT (" pike -x test_pike testsuite
  exits "exit 0 when all pass" 0 pike -x test_pike testsuite

  echo 'test_eq(Shop.with_vat(100.0), 125.0)' > testsuite.in; sh -c "$RUN"
  has "a test of your module needs -M" "Undefined identifier Shop." pike -x test_pike testsuite
  is "with -M it passes" 0 sh -c "cd ../.. && cp lib/Shop.pmod/testsuite . && $(line "$TESTING" 'pike -M lib -x test_pike testsuite') 2>/dev/null; echo \$?"
  rm -f ../../testsuite

  echo 'test_eq(({1}), ({1}))' > t.in; expand t
  exits "test_eq is identity for arrays" 1 pike -x test_pike t
  echo 'test_eval_error([[ 1+1; ]])' > t.in; expand t
  exits "test_eval_error fails when nothing is thrown" 1 pike -x test_pike t
  echo 'test_eq("a,b", "a,b")' > t.in; expand t
  exits "a comma in a string breaks a test" 1 pike -x test_pike t
  echo 'test_eq([["a,b"]], [["a,b"]])' > t.in; expand t
  exits "[[ ]] protects it" 0 pike -x test_pike t
  echo 'test_equal(([1:2, 3:4]), ([1:2, 3:4]))' > t.in; expand t
  exits "commas inside () are safe" 0 pike -x test_pike t
  printf '// test_true(0)\n# test_true(0)\n' > t.in; expand t
  has "// and # do not disable a test" "Failed tests: 2." pike -x test_pike t
  exits "exit 2 when the file is missing" 2 pike -x test_pike no-such-file

  # The CI block, run on three suites from the project root.
  { echo 'cd "$1"'; block "$TESTING" "grep -q 'Total tests: [1-9]' log"; } > "$TMP/ci.sh"
  mkdir -p "$TMP/ci"; ln -s "$APP/lib" "$TMP/ci/lib"
  echo 'test_true(1)' > "$TMP/ci/testsuite.in"
  exits "the CI block passes on a green suite" 0 bash -e "$TMP/ci.sh" "$TMP/ci"
  echo 'test_true(0)' > "$TMP/ci/testsuite.in"
  exits "the CI block fails on a red suite" 1 bash -e "$TMP/ci.sh" "$TMP/ci"
  echo 'dnl nothing' > "$TMP/ci/testsuite.in"
  exits "the CI block fails when nothing ran" 1 bash -e "$TMP/ci.sh" "$TMP/ci"

  cat > t.in <<'EOP'
test_any_equal([[ return ({ 1 }); ]], ({ 1 }))
test_do([[ add_constant("vt_shared", 3); ]])
test_eq(vt_shared, 3)
test_compile([[ int x = 1; ]])
test_compile_error([[ int x = "a"; ]])
test_compile_any([[ int f() { return 1; } ]])
test_compile_error_any([[ int f() { ]])
cond([[ 0 ]], [[ test_true(0) ]])
cond([[ 1 ]], [[ test_true(1) ]])
EOP
  expand t
  exits "the macros of the reference pass" 0 pike -x test_pike t
  echo 'test_any_equal([[ return 1; ]], 2) test_do([[ error("x"); ]]) test_compile([[ int x = "a"; ]]) test_compile_error([[ int x; ]])' | sed 's/) test/)\ntest/g' > t.in; expand t
  has "and each of them can fail" "Failed tests: 4." pike -x test_pike t
  printf 'test_any([[ int v = 1; return v; ]], 1)\ntest_eq(v, 1)\n' > t.in; expand t
  has "a variable of one test is not visible in the next" "Undefined identifier v." pike -x test_pike t
else
  bad "mktestsuite and m4 are installed" "looked for $MKTS; the m4 half of pike-testing is unchecked"
fi
is "an installed Pike has no testsuite.in" "" find "$STDLIB" -name testsuite.in

block "$TESTING" 'expected result: EQ' > hand
has "the expanded format, written by hand, runs" "Total tests: 2 (" pike -x test_pike hand
exits "and passes" 0 pike -x test_pike hand
sed 's/return 2;/return 3;/' hand > handfail
exits "exit 1 when a test fails" 1 pike -x test_pike handfail
has "a failure prints both values" "$(line "$FORMAT" 'o->b(): 3')" pike -x test_pike handfail
has "-v2 names each test" "Doing test 1 (1 total) at mymodule:1" pike -x test_pike -v2 hand
has "-v3 prints its code" "mixed a() { return 1+1; }" pike -x test_pike -v3 hand
cat handfail handfail > twofail
is "-f stops at the first failure" 1 sh -c 'pike -x test_pike -f twofail 2>&1 | grep -c "Test 1 .* failed"'
mkdir -p auto/a auto/b; cp hand auto/a/testsuite; cp hand auto/b/testsuite
has "--auto finds every testsuite below a directory" "Total tests: 4 (" pike -x test_pike --auto=auto
has "several files at once" "Total tests: 4 (" pike -x test_pike hand auto/a/testsuite
has "the watchdog is a second process" "Forked watchdog pid" pike -x test_pike hand
NOW=$(pike -x test_pike --no-watchdog hand 2>&1)
case "$NOW" in *"Forked watchdog"*) bad "--no-watchdog does not start it" ;; *"Total tests: 2"*) ok "--no-watchdog does not start it" ;;
  *) bad "--no-watchdog does not start it" "$NOW" ;; esac

block "$TESTING" 'Tools.Testsuite.report_result' > plain.pike
exits "the plain test program exits 0 when green" 0 pike plain.pike
sed 's/"PIKE"/"wrong"/' plain.pike > plainfail.pike
exits "and 1 when red" 1 pike plainfail.pike
grep -v 'return fail' plainfail.pike | sed 's/report_result(ok, fail);/&\n  return 0;/' > plainlie.pike
has "report_result() only prints" "failed 1" pike plainlie.pike
exits "it does not set the exit code" 0 pike plainlie.pike
}

# --------------------------------------------------------------- build and docs
build() {
echo "pike-build-and-docs"
project build
CC1=$(line "$BUILD" "compile_file(\"lib/Shop.pmod/module.pmod\")")
exits "compile_file() exits 0 on a clean file" 0 sh -c "$CC1"
echo 'int f() { return no_such(); }' > Broken.pike
has "it reports file:line:message" "Broken.pike:1:Undefined identifier no_such." pike -e 'compile_file("Broken.pike");'
is "on stderr" "" sh -c "pike -e 'compile_file(\"Broken.pike\");' 2>/dev/null"
exits "and exits 10" 10 pike -e 'compile_file("Broken.pike");'
echo 'int f() { int unused; return 1; }' > Warn.pike
has "a warning is printed" "Warning: Unused local variable" pike -e 'compile_file("Warn.pike");'
exits "and exits 0" 0 pike -e 'compile_file("Warn.pike");'
has "without -M the project's modules are undefined" "Undefined identifier Shop." pike -e 'compile_file("bin/run.pike");'
is "main() does not run" "" pike -M lib -e 'compile_file("bin/run.pike");'
echo 'int n = write("loaded\n"); int f() { return 1; }' > lib/Side.pmod
echo 'int g() { return Side.f(); }' > UseSide.pike
is "initialisers of modules it refers to do run" loaded pike -M lib -e 'compile_file("UseSide.pike");'
has "-c is not a Pike flag" "Unknown option -c." pike -c Warn.pike
is "pike <file> runs it" 125.0 pike -M lib bin/run.pike
has "compile_file() of a directory" "Bad argument 1 to cpp()" pike -e 'compile_file("lib/Shop.pmod");'
has "and of a missing file" "Bad argument 1 to cpp()" pike -e 'compile_file("no-such.pike");'

mkdir -p sweep/lib/M.pmod sweep/empty; block "$BUILD" 'files checked' > sweep.sh
echo 'int m() { return 1; }' > sweep/lib/M.pmod/module.pmod
echo 'int a() { return M.m(); }' > sweep/Good.pike
is "the tree check passes a good tree, directories excluded" "2 files checked" sh -c 'cd sweep && sh ../sweep.sh'
exits "with exit 0" 0 sh -c 'cd sweep && sh ../sweep.sh'
exits "it fails when no file matched" 1 sh -c 'cd sweep/empty && sh ../../sweep.sh'
cp Broken.pike sweep/
has "it prints the error of a broken file" "Broken.pike:1:Undefined identifier" sh -c 'cd sweep && sh ../sweep.sh'
exits "and exits 1" 1 sh -c 'cd sweep && sh ../sweep.sh'
printf '#include <module.h>\ninherit "module";\n' > Rox.pike
exits "a Roxen module fails here" 10 pike -e 'compile_file("Rox.pike");'

has "pike -x lists the tools" "extract_autodoc" pike -x
has "message for a tool that is missing" "Could not resolve Tools.Standalone.nosuch" pike -x nosuch

# Documentation. $X in the documented block is the build directory.
rm -f lib/Side.pmod
block "$BUILD" 'X=$(mktemp -d)' > docs.sh; echo 'echo "$X"' >> docs.sh
mkdir -p "$TMP/x"
DOCS=$(TMPDIR=$TMP/x sh -e docs.sh 2>&1); RC=$?
X=$(printf '%s\n' "$DOCS" | tail -1)
if [ "$RC" -eq 0 ]; then ok "the documented docs commands run"; else bad "the documented docs commands run" "$DOCS"; fi
has "the page holds the documentation" "Price without VAT." cat api.html
has "a block with a blank line after it documents the module" "Prices and VAT." cat api.html
has "the XML holds types" "<returntype><float/>" cat "$X.xml"
if grep -q "<source-position file='[^']*' first-line='[0-9]" "$X.xml"; then ok "and source positions"; else bad "and source positions"; fi

ad() { # ad <label> <exit> <message> <source>: extract one file
  rm -rf one oneb; mkdir one oneb; printf "$4" > one/F.pike
  ADOUT=$(pike -x extract_autodoc --srcdir=one --builddir=oneb 2>&1); ADRC=$?
  case "$ADRC:$ADOUT" in "$2:"*"$3"*) ok "$1" ;; *) bad "$1" "exit $ADRC: $ADOUT" ;; esac
}
ad "no blank line before //!, after a documented declaration" 1 "doc + decl + doc is forbidden!" \
  '//! A\nint a;\n//! B\nint b;\n'
ad "no blank line before //!, after an undocumented one" 1 "decl + doc + decl is forbidden!" \
  'int a;\n//! B\nint b;\n'
ad "a blank line after //! is accepted silently" 0 "" '//! Gone\n\nint b;\n'
if grep -q Gone oneb/F.pike.xml && ! grep -q "homogen-name='b'" oneb/F.pike.xml; then
  ok "and the text does not document the declaration"; else bad "and the text does not document the declaration"; fi
ad "an unknown tag stops the extraction" 1 "illegal keyword" '//! A\n//! @nosuch\nint b;\n'
ad "a @param that does not exist is accepted" 0 "" '//! A\n//! @param nope\n//!   Y\nint f(int q) { return q; }\n'
ad "a file without documentation" 0 "" 'int f() { return 1; }\n'
if [ -e oneb/F.pike.xml ] && ! grep -rq '<doc>' oneb; then ok "still gets an .xml, without <doc>"
else bad "still gets an .xml, without <doc>"; fi
rm -rf one oneb; mkdir one oneb; block "$TAGS" '@seealso' > one/T.pike
exits "every documented tag is accepted" 0 pike -x extract_autodoc --srcdir=one --builddir=oneb
has "@deprecated takes the replacement" "<deprecated><name><ref>other_function" cat oneb/T.pike.xml

exits "the build directory must exist" 10 pike -x extract_autodoc --srcdir=one --builddir=nodir
mkdir one/in
exits "a build directory inside the source tree exits 0" 0 pike -x extract_autodoc --srcdir=one --builddir=one/in
is "with nothing extracted" "" find one/in -type f
rmdir one/in
printf 'int a;\n//! B\nint b;\n' > one/A.pike; rm -rf oneb; mkdir oneb
exits "--keep-going exits 0 in spite of a bad file" 0 pike -x extract_autodoc --keep-going --srcdir=one --builddir=oneb
has "and extracts the others" "<doc>" cat oneb/T.pike.xml
rm one/A.pike
rm -rf oneb; mkdir oneb; mkdir -p one/S.pmod; echo '//! S' > one/S.pmod/S.pike
( cd one && pike -x extract_autodoc --builddir=../oneb T.pike ) >/dev/null 2>&1
if [ -e oneb/T.pike.xml ]; then ok "single files are extracted"; else bad "single files are extracted"; fi
has "a single file in a subdirectory needs it in the build directory" "Couldn't open" \
  sh -c 'cd one && pike -x extract_autodoc --builddir=../oneb S.pmod/S.pike'
rm -rf oneb; mkdir oneb
pike -x extract_autodoc --srcdir=one --builddir=oneb no-such-file >/dev/null 2>&1
if [ -e oneb/S.pmod/S.pike.xml ]; then ok "--srcdir makes subdirectories and ignores file arguments"
else bad "--srcdir makes subdirectories and ignores file arguments"; fi
echo '//! Newer' > one/N.pike; touch -t 200001010000 one/N.pike
pike -x extract_autodoc --srcdir=one --builddir=oneb >/dev/null 2>&1
printf '//! Changed\n' > one/N.pike; touch -t 200001010000 one/N.pike
pike -x extract_autodoc --srcdir=one --builddir=oneb >/dev/null 2>&1
if grep -q Newer oneb/N.pike.xml && ! grep -q Changed oneb/N.pike.xml; then
  ok "a file with an old timestamp is not extracted again"
else bad "a file with an old timestamp is not extracted again"; fi

count() { grep -c "homogen-name='lookup'" "$1"; }
pike -x join_autodoc -q oneb/all.xml oneb; ONCE=$(count oneb/all.xml)
pike -x join_autodoc -q oneb/all.xml oneb; TWICE=$(count oneb/all.xml); rm oneb/all.xml*
if [ "$ONCE" -eq 1 ] && [ "$TWICE" -eq 2 ]; then ok "a joined file inside the build directory is joined again"
else bad "a joined file inside the build directory is joined again" "$ONCE, then $TWICE"; fi
echo '<html><body>$contents$</body></html>' > tpl.html; mkdir -p split
exits "autodoc_to_split_html needs the fourth argument" 1 pike -x autodoc_to_split_html "$X.xml" tpl.html split
exits "with it, it runs" 0 pike -x autodoc_to_split_html "$X.xml" tpl.html split predef::
if [ -e split/index.html ]; then ok "and writes pages"; else bad "and writes pages"; fi

# C modules
cat > hello.cmod <<'EOP'
#include "global.h"
#include "interpret.h"
#include "module.h"
DECLARATIONS
PIKEFUN int add(int a, int b) { RETURN a + b; }
PIKE_MODULE_INIT { INIT }
PIKE_MODULE_EXIT { EXIT }
EOP
block "$BUILD" 'pike -x precompile hello.cmod' > cmod.sh
exits "precompile turns .cmod into .c" 0 sh -c "$(line "$BUILD" 'pike -x precompile hello.cmod')"
has "the .c file is C" "PIKE_MODULE_INIT" cat hello.c
if command -v gcc >/dev/null 2>&1; then
  is "the documented commands build and run a C module" 5 sh cmod.sh
  has "cflags alone does not find global.h" "global.h" sh -c 'gcc -shared -fPIC $(pike -x cflags) hello.c -o no.so'
else
  skip "building a C module (no gcc)"
fi
mkdir cdoc; cp hello.cmod cdoc/; rm -rf oneb; mkdir oneb
pike -x extract_autodoc --srcdir=cdoc --builddir=oneb >/dev/null 2>&1
if [ -e cdoc/hello.c ]; then ok "--srcdir writes x.c beside x.cmod"; else bad "--srcdir writes x.c beside x.cmod"; fi

# Installing
has "pike -x module without a Makefile.in" "No Makefile." sh -c 'cd lib && pike -x module'
exits "exits 0 all the same" 0 sh -c 'cd lib && pike -x module'
is "system_module_path is on the module path" 1 expr_of \
  "has_value(master()->pike_module_path, \"$(pike -x module --query=system_module_path)\")"
mkdir -p site other; cp -r lib/Shop.pmod site/
CHECK=$(line "$BUILD" 'resolv("Shop")' | sed 's/^`\([^`]*\)`.*/\1/')
is "a copied .pmod on the module path is installed" 0 sh -c "cd other && PIKE_MODULE_PATH=../site $CHECK"
mkdir -p home/lib/pike/modules; cp -r lib/Shop.pmod home/lib/pike/modules/
is "~/lib/pike/modules is not searched" 1 env HOME="$APP/home" sh -c "$CHECK"
if command -v gcc >/dev/null 2>&1 && command -v make >/dev/null 2>&1 && command -v autoconf >/dev/null 2>&1; then
  mkdir ext; cp hello.cmod ext/
  printf 'AC_INIT(hello.cmod)\nAC_MODULE_INIT()\nAC_OUTPUT(Makefile,echo FOO >stamp-h )\n' > ext/configure.in
  printf '@make_variables@\nVPATH=@srcdir@\nOBJS=hello.o\nMODULE_LDFLAGS=@LDFLAGS@ @LIBS@\n\n@dynamic_module_makefile@\n@dependencies@\n' > ext/Makefile.in
  ( cd ext && pike -x module && HOME="$APP/home" pike -x module local_install ) > ext.log 2>&1
  if [ -e ext/module.so ]; then ok "pike -x module configures and makes a C module"
  else bad "pike -x module configures and makes a C module" "$(tail -3 ext.log; grep "cannot find" ext/config.log)"; fi
  if [ -e home/lib/pike/modules/ext.so ]; then ok "local_install copies it to ~/lib/pike/modules"
  else bad "local_install copies it to ~/lib/pike/modules" "$(tail -3 ext.log; grep "cannot find" ext/config.log)"; fi
else
  skip "pike -x module on a C module (needs gcc, make and autoconf)"
fi
has "monger is stock" "--install" pike -x monger --help
}
# ------------------------------------------------------------------- install
# The tools bug survived three releases because every check ran from a git
# clone, where tools/ trivially exists. Test from an *installed* tree instead —
# that is the only state a user ever sees.
repo() {
echo "AGENTS.md"
project repo
is "resolv() line" 0 doc "$RULES" '# 0 = exists'
has "_typeof() line" "function(" doc "$RULES" '# signature'
has "Function.defined() line" "module.pmod:" doc "$RULES" '# file:line of a function'
has "Program.defined() line" "module.pmod:" doc "$RULES" '# file:line of a class'
echo 'int f() { return no_such(); }' > lib/Foo.pmod
has "compile_file() line" "Foo.pmod:1:Undefined identifier no_such." doc "$RULES" '# does it compile?'
cp lib/Shop.pmod/module.pmod lib/Foo.pmod
is "and it is silent on a clean file" "" doc "$RULES" '# does it compile?'
echo 'test_eq(Foo.VAT, 25)' > testsuite.in
has "the two test commands" "Total tests: 1 (" sh -c "$(block "$RULES" 'mktestsuite')"
echo

echo "install"
# install.sh asks the Copilot CLI what it sees, up to three times per install. Each call takes
# hundreds of MB and seconds, and nothing here depends on the answer.
mkdir -p "$TMP/bin"; printf '#!/bin/sh\nexit 1\n' > "$TMP/bin/copilot"; chmod +x "$TMP/bin/copilot"
PATH=$TMP/bin:$PATH
INSTDIR="$TMP/inst"
INSTALLER=$HERE/install.sh
mkdir -p "$INSTDIR"
"$INSTALLER" "$INSTDIR/dest" >/dev/null 2>&1

# --help must not be treated as a target (it once was, and printed "Unknown target")
if "$INSTALLER" --help >/dev/null 2>&1; then ok "--help exits 0"; else bad "--help exits 0"; fi
"$INSTALLER" --nope >/dev/null 2>&1 && bad "unknown option exits non-zero" \
                                    || ok "unknown option exits non-zero"

# --dry-run must change nothing
"$INSTALLER" --dry-run "$INSTDIR/dry" >/dev/null 2>&1
[ -d "$INSTDIR/dry" ] && bad "--dry-run writes nothing" "it created the directory" \
                      || ok "--dry-run writes nothing"

# a provenance stamp, so a later reader can tell where an install came from
[ -f "$INSTDIR/dest/.pike-agent-skills" ] \
  && ok "install records provenance" || bad "install records provenance"

# The table of targets in README.md: <target> <what must exist>
for t in "copilot .github/skills .github/instructions" "copilot-user home/.copilot/skills" \
         "claude home/.claude/skills" "claude-project .claude/skills CLAUDE.md" "codex .agents/skills AGENTS.md" \
         "agents-user home/.agents/skills" "agents AGENTS.md"; do
  set -- $t; name=$1; shift; missing=""
  mkdir -p "$TMP/t-$name/home"
  ( cd "$TMP/t-$name" && HOME=$PWD/home "$INSTALLER" "$name" ) >/dev/null 2>&1
  for want in "$@"; do
    [ -e "$TMP/t-$name/$want" ] || missing="$missing $want"
    grep -q "^| \`$name\` .*${want#home/}" "$HERE/README.md" || missing="$missing README:$want"
  done
  if [ -z "$missing" ]; then ok "install.sh $name installs what the README says"
  else bad "install.sh $name installs what the README says" "missing:$missing"; fi
done

# --uninstall removes what it installed
"$INSTALLER" --uninstall "$INSTDIR/dest" >/dev/null 2>&1
[ -d "$INSTDIR/dest/pike-testing" ] && bad "--uninstall removes skills" \
                                    || ok "--uninstall removes skills"
echo

# INSTALL.md is agent-facing; keep it honest about the URL trap.
if grep -q "only \`SKILL.md\`" "$HERE/INSTALL.md"; then
  ok "INSTALL.md warns that URL installs drop the references"
else
  bad "INSTALL.md warns about the URL trap"
fi
echo

# ------------------------------------------------------------------ repo health
echo "repo consistency"

# Plugin packaging. Claude Code and Codex both read .claude-plugin/, so the two
# manifests are the single source of truth for both — validated with the
# vendor's own validator rather than by inspection.
if command -v claude >/dev/null 2>&1; then
  PV=$(claude plugin validate "$HERE" --strict 2>&1)
  case "$PV" in *"Validation passed"*)
    ok "plugin.json validates (strict)" ;; *)
    bad "plugin.json validates (strict)" "$(printf '%s' "$PV" | tail -2)" ;; esac
  MV=$(claude plugin validate "$HERE/.claude-plugin/marketplace.json" --strict 2>&1)
  case "$MV" in *"Validation passed"*)
    ok "marketplace.json validates (strict)" ;; *)
    bad "marketplace.json validates (strict)" "$(printf '%s' "$MV" | tail -2)" ;; esac
else
  skip "plugin manifests (claude CLI not installed)"
fi

# Every skill directory must be listed in plugin.json, or it silently ships
# without that skill.
for s in $(cd "$HERE/skills" && ls -d */ | tr -d /); do
  if grep -q "\"./skills/$s\"" "$HERE/.claude-plugin/plugin.json"; then
    ok "plugin.json lists $s"
  else
    bad "plugin.json lists $s"
  fi
done

# The installer must copy an instructions file that actually exists; the roxen
# repo shipped one naming the wrong file, so Copilot users silently got none.
INSTR_SRC=$(sed -n 's|.*run cp "$SRC/\.github/instructions/\([a-z]*\.instructions\.md\)".*|\1|p' "$HERE/install.sh" | head -1)
if [ -n "$INSTR_SRC" ] && [ -f "$HERE/.github/instructions/$INSTR_SRC" ]; then
  ok "installer copies an instructions file that exists ($INSTR_SRC)"
else
  bad "installer copies an instructions file that exists" "referenced: ${INSTR_SRC:-none}"
fi

if [ -f "$HERE/AGENTS.md" ] && [ -f "$HERE/.github/instructions/pike.instructions.md" ]; then
  if sed '1,4d' "$HERE/.github/instructions/pike.instructions.md" | \
       diff -q - "$HERE/AGENTS.md" >/dev/null 2>&1; then
    ok "AGENTS.md and the Copilot instructions body are in sync"
  else
    bad "AGENTS.md and .github/instructions/pike.instructions.md have drifted"
  fi
fi

if grep -rqE '(^|[^-a-z])tools/pike-' "$HERE/skills"/*/SKILL.md 2>/dev/null; then
  bad "no stale tools/ paths in skills" "a SKILL.md still points at tools/"
else
  ok "no stale tools/ paths in skills"
fi

for s in pike-module-layout pike-testing pike-runtime-discovery pike-build-and-docs; do
  if [ -f "$HERE/skills/$s/SKILL.md" ]; then
    if head -5 "$HERE/skills/$s/SKILL.md" | grep -q "name: $s"; then
      ok "skills/$s frontmatter name matches its directory"
    else
      bad "skills/$s frontmatter name does not match its directory"
    fi
  else
    bad "skills/$s/SKILL.md missing"
  fi
done
}

SECTIONS="layout discovery testing build repo"
for section in $SECTIONS; do
  ( $section; : > "$ALL/$section.done" ) > "$ALL/$section.out" 2>&1 &
done
wait
for section in $SECTIONS; do   # a section that dies early must not look like a short, green one
  [ -e "$ALL/$section.done" ] || bad "the section $section ran to its end" >> "$ALL/$section.out"
done
for section in $SECTIONS; do cat "$ALL/$section.out"; command echo; done | tee "$ALL/out"

echo "-----------------------------------------"
FAIL=$(grep -c '^  FAIL ' "$ALL/out")
printf 'passed: %d   failed: %d   skipped: %d\n' \
  "$(grep -c '^  ok ' "$ALL/out")" "$FAIL" "$(grep -c '^  -- ' "$ALL/out")"
[ "$FAIL" -eq 0 ]
