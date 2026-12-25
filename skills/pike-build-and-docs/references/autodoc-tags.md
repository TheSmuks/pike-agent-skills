# Autodoc Reference

## Tags

```pike
//! One-line summary.
//!
//! More text, with a link to @[other_function] or @[Some.Module].
//!
//! @param name
//!   What it means.
//! @returns
//!   @mapping
//!     @member string "id"
//!       One key of the returned mapping.
//!   @endmapping
//! @throws
//!   When it throws.
//! @note
//!   A remark.
//! @example
//!   lookup("a");
//! @seealso
//!   @[other_function]
//! @deprecated other_function
mapping lookup(string name) { return (["id": name]); }
```

`@deprecated` takes the replacement, or nothing. An unknown tag stops the extraction with
`illegal keyword`. A `@param` for a parameter that does not exist is accepted silently.

## The tools

```
pike -x extract_autodoc --srcdir=<dir> --builddir=<dir>    a whole tree
pike -x extract_autodoc --builddir=<dir> A.pike B.pike     single files, in this directory
pike -x join_autodoc <out.xml> <builddir>
pike -x autodoc_to_html <in.xml> <out.html>                one page
pike -x autodoc_to_split_html <in.xml> <template.html> <outdir> predef::
```

- With `--srcdir`, file arguments are ignored.
- Single files in subdirectories need the same subdirectories in the build directory; only
  `--srcdir` creates them.
- With `--srcdir`, each `x.cmod` also gets an `x.c` written beside it in the source tree.
- A file is extracted again only when it is newer than its `.xml`. After a checkout that sets
  old timestamps, start with an empty build directory.
- `autodoc_to_split_html` needs all four arguments, though its help calls the last optional.
  Pike installs no HTML template: write one that contains `$contents$`.
- The XML holds parameter and return types and `<source-position file first-line>`, so it
  also serves as an index of an API.
