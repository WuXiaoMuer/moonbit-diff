// Blackbox tests for the public API of moonbit-diff.

///|
test "split_lines normalizes CRLF and drops the trailing empty line" {
  assert_eq(@moonbit-diff.split_lines("a\r\nb\r\n"), ["a", "b"])
  assert_eq(@moonbit-diff.split_lines("a\nb"), ["a", "b"])
  assert_eq(@moonbit-diff.split_lines(""), [])
  assert_eq(@moonbit-diff.split_lines("\n"), [""])
}

///|
test "diff_lines renders a unified diff" {
  assert_eq(
    @moonbit-diff.diff_lines("a\nb\nc\n", "a\nx\nc\n"),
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

///|
test "diff_lines returns an empty string for identical texts" {
  assert_eq(@moonbit-diff.diff_lines("same\n", "same\n"), "")
  assert_eq(@moonbit-diff.diff_lines("", ""), "")
}

///|
test "diff_lines shows insertions and deletions at the edges" {
  assert_eq(
    @moonbit-diff.diff_lines("a\nb\n", "a\nb\nc\n"),
    (
      #|@@ -1,2 +1,3 @@
      #| a
      #| b
      #|+c
      #|
    ),
  )
  assert_eq(
    @moonbit-diff.diff_lines("a\nb\n", "b\n"),
    (
      #|@@ -1,2 +1 @@
      #|-a
      #| b
      #|
    ),
  )
}

///|
test "diff_lines respects the context parameter" {
  let old = "1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n"
  let new = "1\n2\n3\n4\nX\n6\n7\n8\n9\n10\n"
  assert_eq(
    @moonbit-diff.diff_lines(old, new, context=1),
    (
      #|@@ -4,3 +4,3 @@
      #| 4
      #|-5
      #|+X
      #| 6
      #|
    ),
  )
  assert_eq(
    @moonbit-diff.diff_lines(old, new, context=0),
    (
      #|@@ -5 +5 @@
      #|-5
      #|+X
      #|
    ),
  )
}

///|
test "diff_lines splits distant changes into separate hunks" {
  let old = "a\nb\nc\nd\ne\nf\ng\nh\n"
  let new = "a\nX\nc\nd\ne\nf\nY\nh\n"
  assert_eq(
    @moonbit-diff.diff_lines(old, new, context=1),
    (
      #|@@ -1,3 +1,3 @@
      #| a
      #|-b
      #|+X
      #| c
      #|@@ -6,3 +6,3 @@
      #| f
      #|-g
      #|+Y
      #| h
      #|
    ),
  )
}

///|
test "diff_stats counts insertions and deletions" {
  assert_eq(@moonbit-diff.diff_stats("a\nb\n", "a\nx\ny\n"), (2, 1))
  assert_eq(@moonbit-diff.diff_stats("a\n", "a\n"), (0, 0))
  assert_eq(@moonbit-diff.diff_stats("", "a\nb\n"), (2, 0))
  assert_eq(@moonbit-diff.diff_stats("a\nb\n", ""), (0, 2))
}

///|
test "tokenize splits words, whitespace and punctuation" {
  assert_eq(@moonbit-diff.tokenize("hello, world!"), [
    "hello", ",", " ", "world", "!",
  ])
  assert_eq(@moonbit-diff.tokenize("a  b"), ["a", "  ", "b"])
  assert_eq(@moonbit-diff.tokenize("你好世界"), ["你", "好", "世", "界"])
  assert_eq(@moonbit-diff.tokenize(""), [])
}

///|
test "word_edits marks the tokens that changed" {
  assert_eq(@moonbit-diff.word_edits("hello world", "hello moon"), [
    @moonbit-diff.Same("hello"),
    @moonbit-diff.Same(" "),
    @moonbit-diff.Removed("world"),
    @moonbit-diff.Added("moon"),
  ])
}

///|
test "word_edits on identical lines keeps every token" {
  assert_eq(@moonbit-diff.word_edits("same line", "same line"), [
    @moonbit-diff.Same("same"),
    @moonbit-diff.Same(" "),
    @moonbit-diff.Same("line"),
  ])
}

///|
test "highlight_lines colors removed and added words" {
  let (old_line, new_line) = @moonbit-diff.highlight_lines(
    "hello world", "hello moon",
  )
  assert_true(old_line.contains(@moonbit-diff.ansi_bold_red + "world"))
  assert_true(new_line.contains(@moonbit-diff.ansi_bold_green + "moon"))
  assert_true(old_line.contains("hello "))
  assert_true(new_line.contains("hello "))
}

///|
test "diff_lines_color includes ANSI escapes and word highlights" {
  let out = @moonbit-diff.diff_lines_color("a\nb\nc\n", "a\nx\nc\n")
  assert_true(
    out.contains(
      @moonbit-diff.ansi_cyan + "@@ -1,3 +1,3 @@" + @moonbit-diff.ansi_reset,
    ),
  )
  assert_true(out.contains(@moonbit-diff.ansi_bold_red + "b"))
  assert_true(out.contains(@moonbit-diff.ansi_bold_green + "x"))
}

///|
test "diff_lines_color returns an empty string for identical texts" {
  assert_eq(@moonbit-diff.diff_lines_color("a\n", "a\n"), "")
}

///|
test "diff_json emits valid JSON with hunks and stats" {
  let out = @moonbit-diff.diff_json("a\nb\nc\n", "a\nx\nc\n")
  assert_true(@json.valid(out.to_string_view()))
  assert_true(out.contains("\"header\": \"@@ -1,3 +1,3 @@\""))
  assert_true(out.contains("\"insertions\": 1"))
  assert_true(out.contains("\"deletions\": 1"))
  assert_true(out.contains("\"op\": \"delete\""))
  assert_true(out.contains("\"op\": \"insert\""))
}

///|
test "patience algorithm is selectable" {
  let old = "unique\ndup\ndup\n"
  let new = "dup\nunique\ndup\n"
  let myers = @moonbit-diff.diff_lines(old, new, context=0)
  let patience = @moonbit-diff.diff_lines(
    old,
    new,
    context=0,
    algorithm=@diff.DiffAlgorithm::Patience,
  )
  assert_true(myers != patience)
}

///|
test "normalize_whitespace collapses runs and trims both ends" {
  assert_eq(@moonbit-diff.normalize_whitespace("  a\t\tb  "), "a b")
  assert_eq(@moonbit-diff.normalize_whitespace("a\n b"), "a b")
  assert_eq(@moonbit-diff.normalize_whitespace("   "), "")
}

///|
test "ignore_whitespace skips spacing-only changes" {
  assert_eq(
    @moonbit-diff.diff_lines("a  b\nc\n", "a b\nc\n", ignore_whitespace=true),
    "",
  )
  assert_true(@moonbit-diff.diff_lines("a  b\nc\n", "a b\nc\n") != "")
  assert_eq(
    @moonbit-diff.diff_stats("a  b\nc\n", "a b\nc\n", ignore_whitespace=true),
    (0, 0),
  )
}

///|
test "word_diff_text marks removed and added words" {
  assert_eq(
    @moonbit-diff.word_diff_text("hello world", "hello moon"),
    "hello [-world-]{+moon+}",
  )
  assert_eq(@moonbit-diff.word_diff_text("same", "same"), "same")
}

///|
test "diff_lines_word merges replaced line pairs" {
  let out = @moonbit-diff.diff_lines_word("a\nb\nc\n", "a\nx\nc\n")
  assert_true(out.contains("[-b-]{+x+}"))
  assert_true(out.contains(" a"))
  assert_true(out.contains(" c"))
  assert_eq(@moonbit-diff.diff_lines_word("a\n", "a\n"), "")
}

///|
test "diff_hunk_count counts separated change groups" {
  let old = "a\nb\nc\nd\ne\nf\ng\nh\ni\n"
  let new = "a\nX\nc\nd\ne\nf\ng\nY\ni\n"
  assert_eq(@moonbit-diff.diff_hunk_count(old, new, context=1), 2)
  assert_eq(@moonbit-diff.diff_hunk_count(old, new, context=3), 1)
  assert_eq(@moonbit-diff.diff_hunk_count("a\n", "a\n"), 0)
}

///|
test "diff against an empty file" {
  assert_eq(
    @moonbit-diff.diff_lines("", "one\n"),
    (
      #|@@ -0,0 +1 @@
      #|+one
      #|
    ),
  )
  assert_eq(
    @moonbit-diff.diff_lines("one\n", ""),
    (
      #|@@ -1 +0,0 @@
      #|-one
      #|
    ),
  )
}

///|
test "CRLF input diffs the same as LF" {
  assert_eq(@moonbit-diff.diff_lines("a\r\nb\r\n", "a\nb\n"), "")
}

///|
test "unicode lines are preserved in the output" {
  assert_eq(
    @moonbit-diff.diff_lines("你好\n世界\n", "你好\nMoonBit\n"),
    (
      #|@@ -1,2 +1,2 @@
      #| 你好
      #|-世界
      #|+MoonBit
      #|
    ),
  )
}
