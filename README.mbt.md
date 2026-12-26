# moonbit-diff

A line and word diff toolkit and CLI written in MoonBit, built on
[`moonbitlang/core/diff`](https://docs.moonbitlang.com/en/latest/core/diff.html).

## Features

- Unified diff for lines, with configurable context
- Myers (default) and patience diff algorithms
- Word-level highlighting on changed line pairs
- Structured JSON output for editors and UIs
- Small CLI with git-style colors and diffstat

## Quick start

```mbt check
///|
test "quick start" {
  let old = "a\nb\nc\n"
  let new = "a\nx\nc\n"
  assert_eq(
    @moonbit-diff.diff_lines(old, new),
    (
      #|@@ -1,3 +1,3 @@
      #| a
      #|-b
      #|+x
      #| c
      #|
    ),
  )
}
```

## CLI

```text
moonbit-diff [options] <old-file> <new-file>
```

Build and run from the project root:

```bash
moon build --release
moon run cmd/main -- old.txt new.txt
```

Options:

| Option | Description |
| --- | --- |
| `-U, --context <n>` | Lines of context around each change (default `3`) |
| `-o, --output <file>` | Write the output to a file instead of stdout |
| `-q, --check` | Exit with status `1` when the files differ, without printing |
| `-w, --ignore-whitespace` | Ignore whitespace differences |
| `--color` | Always colorize the output |
| `--json` | Emit a structured JSON diff |
| `--stat` | Print a summary instead of the diff |
| `--word-diff` | Show word-level changes with `[-removed-]` / `{+added+}` markers |
| `--patience` | Use the patience diff algorithm |
| `--algorithm <name>` | Diff algorithm: `myers` (default) or `patience` |
| `-h, --help` | Show help |
| `-v, --version` | Show the version |

Exit status is `0` when the files are identical, `1` when they differ and `2`
on error, so the CLI composes with shell scripts.

```text
$ moonbit-diff old.txt new.txt
@@ -1,3 +1,3 @@
 a
-b
+x
 c

$ moonbit-diff --stat old.txt new.txt
1 insertions(+), 1 deletions(-), 1 hunks
```

With `--color`, deletions are red, insertions are green, hunk headers are cyan,
and the words that actually changed inside a replaced line pair are bold.

## Library

### Unified diff

```mbt check
///|
test "unified diff with context" {
  let old = "1\n2\n3\n4\n5\n6\n"
  let new = "1\n2\n3\n4\nX\n6\n"
  let out = @moonbit-diff.diff_lines(old, new, context=1)
  assert_eq(
    out,
    (
      #|@@ -4,3 +4,3 @@
      #| 4
      #|-5
      #|+X
      #| 6
      #|
    ),
  )
}
```

`diff_lines` returns an empty string when the texts are identical.

### Colored diff

```mbt check
///|
test "colored diff" {
  let out = @moonbit-diff.diff_lines_color("a\nb\nc\n", "a\nx\nc\n")
  assert_true(out.contains(@moonbit-diff.ansi_bold_red + "b"))
  assert_true(out.contains(@moonbit-diff.ansi_bold_green + "x"))
}
```

### Structured diff

`diff_json` returns hunks with their header and edit operations, plus
insertion and deletion totals. The JSON is indented by two spaces.

```mbt check
///|
test "json diff" {
  let out = @moonbit-diff.diff_json("a\nb\nc\n", "a\nx\nc\n")
  assert_true(out.contains("\"header\": \"@@ -1,3 +1,3 @@\""))
  assert_true(out.contains("\"insertions\": 1"))
  assert_true(out.contains("\"deletions\": 1"))
}
```

### Word-level edits

`tokenize` splits a line into words, whitespace runs, punctuation marks and
CJK characters. `word_edits` diffs two lines token by token.

```mbt check
///|
test "word edits" {
  assert_eq(@moonbit-diff.word_edits("hello world", "hello moon"), [
    @moonbit-diff.Same("hello"),
    @moonbit-diff.Same(" "),
    @moonbit-diff.Removed("world"),
    @moonbit-diff.Added("moon"),
  ])
}
```

### Statistics and line splitting

```mbt check
///|
test "stats and lines" {
  assert_eq(@moonbit-diff.diff_stats("a\nb\n", "a\nx\ny\n"), (2, 1))
  assert_eq(@moonbit-diff.split_lines("a\r\nb\r\n"), ["a", "b"])
}
```

## How it works

- **Lines**: CRLF is normalized to LF, and a trailing newline does not add an
  extra empty line, so the common "file ends with a newline" case diffs
  cleanly.
- **Diff**: the edit script comes from `@diff.Diff`, which offers Myers by
  default and patience via `algorithm=@diff.DiffAlgorithm::Patience`.
- **Words**: ASCII identifier characters (`A-Za-z0-9_`) are grouped into words,
  whitespace runs stay intact, CJK characters are emitted one per token, and
  every other character is its own token. This gives character-level
  granularity for Chinese text without a dictionary.
- **Colors**: plain ANSI escape sequences; no terminal detection is performed,
  so `--color` is explicit.

## Testing

```bash
moon check --deny-warn
moon test
moon test --target all
```

## License

Apache-2.0. See [LICENSE](LICENSE).
