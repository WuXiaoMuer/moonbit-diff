// Whitebox tests for internal helpers.

///|
test "is_word_char recognizes identifier characters" {
  assert_true(is_word_char('a'))
  assert_true(is_word_char('Z'))
  assert_true(is_word_char('0'))
  assert_true(is_word_char('_'))
  assert_false(is_word_char(' '))
  assert_false(is_word_char('-'))
  assert_false(is_word_char(','))
}

///|
test "flush_changed pairs lines and leaves leftovers colored" {
  let buf = StringBuilder()
  flush_changed(["old one", "old two"], ["new one"], buf)
  let out = buf.to_string()
  assert_true(out.contains("old"))
  assert_true(out.contains("new"))
  assert_true(out.contains("two"))
  assert_true(out.contains(ansi_red + "-"))
  assert_true(out.contains(ansi_green + "+"))
}

///|
test "edit_json describes all three edit kinds" {
  let d = @diff.Diff(old=["a", "b"][:], new=["a", "x"][:])
  let ops : Array[String] = []
  for edit in d.edits() {
    ops.push(edit_json(edit).stringify())
  }
  assert_true(ops.any(s => s.contains("\"op\":\"equal\"")))
  assert_true(ops.any(s => s.contains("\"op\":\"delete\"")))
  assert_true(ops.any(s => s.contains("\"op\":\"insert\"")))
}
