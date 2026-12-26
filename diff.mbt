// moonbit-diff: a small line and word diff toolkit built on moonbitlang/core/diff.

///|
/// ANSI reset sequence.
pub let ansi_reset : String = "\u{1b}[0m"

///|
/// ANSI red foreground.
pub let ansi_red : String = "\u{1b}[31m"

///|
/// ANSI green foreground.
pub let ansi_green : String = "\u{1b}[32m"

///|
/// ANSI cyan foreground.
pub let ansi_cyan : String = "\u{1b}[36m"

///|
/// ANSI bold red foreground, used for changed words on deleted lines.
pub let ansi_bold_red : String = "\u{1b}[1;31m"

///|
/// ANSI bold green foreground, used for changed words on inserted lines.
pub let ansi_bold_green : String = "\u{1b}[1;32m"

///|
/// Split text into lines. CRLF is normalized to LF, and a trailing newline
/// does not produce an extra empty line.
pub fn split_lines(text : String) -> Array[String] {
  if text.is_empty() {
    return []
  }
  let normalized = text.replace_all(old="\r\n", new="\n")
  let lines = normalized.split("\n").map(s => s.to_owned()).to_array()
  if normalized.has_suffix("\n") && !lines.is_empty() {
    ignore(lines.pop())
  }
  lines
}

///|
/// Unified diff of two texts. Returns an empty string when the texts are
/// identical.
pub fn diff_lines(
  old_text : String,
  new_text : String,
  context~ : Int32 = 3,
  algorithm~ : @diff.DiffAlgorithm = @diff.DiffAlgorithm::Myers,
  ignore_whitespace~ : Bool = false,
) -> String {
  let old_lines = prepare_lines(old_text, ignore_whitespace)
  let new_lines = prepare_lines(new_text, ignore_whitespace)
  let hunks = @diff.Diff(old=old_lines[:], new=new_lines[:], algorithm~).group(
    context~,
  )
  let buf = StringBuilder()
  for h in hunks {
    buf.write_string(h.render(show=line => line))
  }
  buf.to_string()
}

///|
/// Collapse every run of whitespace to a single space and trim both ends.
pub fn normalize_whitespace(line : String) -> String {
  let buf = StringBuilder()
  let mut pending_space = false
  for c in line {
    if c.is_whitespace() {
      pending_space = !buf.is_empty()
    } else {
      if pending_space {
        buf.write_char(' ')
        pending_space = false
      }
      buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
fn prepare_lines(text : String, ignore_whitespace : Bool) -> Array[String] {
  let lines = split_lines(text)
  if ignore_whitespace {
    lines.map(normalize_whitespace)
  } else {
    lines
  }
}

///|
/// Count inserted and deleted lines as `(insertions, deletions)`.
pub fn diff_stats(
  old_text : String,
  new_text : String,
  ignore_whitespace~ : Bool = false,
) -> (Int32, Int32) {
  let old_lines = prepare_lines(old_text, ignore_whitespace)
  let new_lines = prepare_lines(new_text, ignore_whitespace)
  let d = @diff.Diff(old=old_lines[:], new=new_lines[:])
  let mut insertions = 0
  let mut deletions = 0
  for edit in d.edits() {
    match edit {
      @diff.Edit::Insert(new_len~, ..) => insertions += new_len
      @diff.Edit::Delete(old_len~, ..) => deletions += old_len
      @diff.Edit::Equal(..) => ()
    }
  }
  (insertions, deletions)
}

///|
/// Number of hunks produced for the given context.
pub fn diff_hunk_count(
  old_text : String,
  new_text : String,
  context~ : Int32 = 3,
  algorithm~ : @diff.DiffAlgorithm = @diff.DiffAlgorithm::Myers,
  ignore_whitespace~ : Bool = false,
) -> Int32 {
  let old_lines = prepare_lines(old_text, ignore_whitespace)
  let new_lines = prepare_lines(new_text, ignore_whitespace)
  @diff.Diff(old=old_lines[:], new=new_lines[:], algorithm~)
  .group(context~)
  .length()
}

///|
fn is_word_char(c : Char) -> Bool {
  c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '_'
}

///|
/// Tokenize a line into words, whitespace runs and punctuation marks. CJK
/// characters become one token each so Chinese text gets character-level
/// granularity.
pub fn tokenize(line : String) -> Array[String] {
  let tokens : Array[String] = []
  let buf = StringBuilder()
  let chars = line.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if c.is_whitespace() {
      buf.reset()
      while i < n && chars[i].is_whitespace() {
        buf.write_char(chars[i])
        i += 1
      }
      tokens.push(buf.to_string())
    } else if is_word_char(c) {
      buf.reset()
      while i < n && is_word_char(chars[i]) {
        buf.write_char(chars[i])
        i += 1
      }
      tokens.push(buf.to_string())
    } else {
      tokens.push(c.to_string())
      i += 1
    }
  }
  tokens
}

///|
/// A token-level change inside a line.
#derive(Eq, @debug.Debug)
pub(all) enum Change {
  Same(String)
  Removed(String)
  Added(String)
}

///|
/// Word-level edits between two lines. Unchanged tokens are `Same`, tokens
/// only in the old line are `Removed`, tokens only in the new line are
/// `Added`.
pub fn word_edits(old_line : String, new_line : String) -> Array[Change] {
  let old_tokens = tokenize(old_line)
  let new_tokens = tokenize(new_line)
  let d = @diff.Diff(old=old_tokens[:], new=new_tokens[:])
  let changes : Array[Change] = []
  for edit in d.edits() {
    match edit {
      @diff.Edit::Equal(old_index~, len~, ..) =>
        for i in old_index..<(old_index + len) {
          changes.push(Same(old_tokens[i]))
        }
      @diff.Edit::Delete(old_index~, old_len~, ..) =>
        for i in old_index..<(old_index + old_len) {
          changes.push(Removed(old_tokens[i]))
        }
      @diff.Edit::Insert(new_index~, new_len~, ..) =>
        for i in new_index..<(new_index + new_len) {
          changes.push(Added(new_tokens[i]))
        }
    }
  }
  changes
}

///|
/// Render a pair of changed lines with ANSI word-level highlighting. The old
/// line is rendered in red, the new line in green, and the tokens that differ
/// are bold. The returned strings do not include the leading `-`/`+` marker.
pub fn highlight_lines(
  old_line : String,
  new_line : String,
) -> (String, String) {
  let changes = word_edits(old_line, new_line)
  let old_buf = StringBuilder()
  let new_buf = StringBuilder()
  old_buf.write_string(ansi_red)
  new_buf.write_string(ansi_green)
  for change in changes {
    match change {
      Same(text) => {
        old_buf.write_string(text)
        new_buf.write_string(text)
      }
      Removed(text) => {
        old_buf.write_string(ansi_bold_red)
        old_buf.write_string(text)
        old_buf.write_string(ansi_reset)
        old_buf.write_string(ansi_red)
      }
      Added(text) => {
        new_buf.write_string(ansi_bold_green)
        new_buf.write_string(text)
        new_buf.write_string(ansi_reset)
        new_buf.write_string(ansi_green)
      }
    }
  }
  old_buf.write_string(ansi_reset)
  new_buf.write_string(ansi_reset)
  (old_buf.to_string(), new_buf.to_string())
}

///|
/// Plain-text word-level diff of two lines: unchanged tokens stay as-is,
/// removed tokens are wrapped in `[-...-]` and added tokens in `{+...+}`.
pub fn word_diff_text(old_line : String, new_line : String) -> String {
  let changes = word_edits(old_line, new_line)
  let buf = StringBuilder()
  for change in changes {
    match change {
      Same(text) => buf.write_string(text)
      Removed(text) => {
        buf.write_string("[-")
        buf.write_string(text)
        buf.write_string("-]")
      }
      Added(text) => {
        buf.write_string("{+")
        buf.write_string(text)
        buf.write_string("+}")
      }
    }
  }
  buf.to_string()
}

///|
fn flush_changed_plain(
  deletes : Array[String],
  inserts : Array[String],
  buf : StringBuilder,
) -> Unit {
  let paired = if deletes.length() < inserts.length() {
    deletes.length()
  } else {
    inserts.length()
  }
  for i in 0..<paired {
    buf.write_string(word_diff_text(deletes[i], inserts[i]))
    buf.write_char('\n')
  }
  for i in paired..<deletes.length() {
    buf.write_char('-')
    buf.write_string(deletes[i])
    buf.write_char('\n')
  }
  for i in paired..<inserts.length() {
    buf.write_char('+')
    buf.write_string(inserts[i])
    buf.write_char('\n')
  }
  deletes.clear()
  inserts.clear()
}

///|
/// Plain-text unified diff where each replaced line pair is merged into one
/// line with `[-removed-]` / `{+added+}` word markers.
pub fn diff_lines_word(
  old_text : String,
  new_text : String,
  context~ : Int32 = 3,
  algorithm~ : @diff.DiffAlgorithm = @diff.DiffAlgorithm::Myers,
  ignore_whitespace~ : Bool = false,
) -> String {
  let old_lines = prepare_lines(old_text, ignore_whitespace)
  let new_lines = prepare_lines(new_text, ignore_whitespace)
  let hunks = @diff.Diff(old=old_lines[:], new=new_lines[:], algorithm~).group(
    context~,
  )
  let buf = StringBuilder()
  for h in hunks {
    buf.write_string(h.header())
    buf.write_char('\n')
    let old_view = h.old_view()
    let new_view = h.new_view()
    let pending_deletes : Array[String] = []
    let pending_inserts : Array[String] = []
    for edit in h.edits() {
      match edit {
        @diff.Edit::Equal(old_index~, len~, ..) => {
          flush_changed_plain(pending_deletes, pending_inserts, buf)
          for i in old_index..<(old_index + len) {
            buf.write_char(' ')
            buf.write_string(old_view[i])
            buf.write_char('\n')
          }
        }
        @diff.Edit::Delete(old_index~, old_len~, ..) =>
          for i in old_index..<(old_index + old_len) {
            pending_deletes.push(old_view[i])
          }
        @diff.Edit::Insert(new_index~, new_len~, ..) =>
          for i in new_index..<(new_index + new_len) {
            pending_inserts.push(new_view[i])
          }
      }
    }
    flush_changed_plain(pending_deletes, pending_inserts, buf)
  }
  buf.to_string()
}

///|
fn flush_changed(
  deletes : Array[String],
  inserts : Array[String],
  buf : StringBuilder,
) -> Unit {
  let paired = if deletes.length() < inserts.length() {
    deletes.length()
  } else {
    inserts.length()
  }
  for i in 0..<paired {
    let (old_line, new_line) = highlight_lines(deletes[i], inserts[i])
    buf.write_string(ansi_red)
    buf.write_char('-')
    buf.write_string(ansi_reset)
    buf.write_string(old_line)
    buf.write_char('\n')
    buf.write_string(ansi_green)
    buf.write_char('+')
    buf.write_string(ansi_reset)
    buf.write_string(new_line)
    buf.write_char('\n')
  }
  for i in paired..<deletes.length() {
    buf.write_string(ansi_red)
    buf.write_char('-')
    buf.write_string(deletes[i])
    buf.write_string(ansi_reset)
    buf.write_char('\n')
  }
  for i in paired..<inserts.length() {
    buf.write_string(ansi_green)
    buf.write_char('+')
    buf.write_string(inserts[i])
    buf.write_string(ansi_reset)
    buf.write_char('\n')
  }
  deletes.clear()
  inserts.clear()
}

///|
/// ANSI-colored unified diff with word-level highlighting on changed line
/// pairs. Hunk headers are cyan, deletions red and insertions green; the words
/// that actually changed are bold. Like `diff_lines`, it returns an empty
/// string when the texts are identical.
pub fn diff_lines_color(
  old_text : String,
  new_text : String,
  context~ : Int32 = 3,
  algorithm~ : @diff.DiffAlgorithm = @diff.DiffAlgorithm::Myers,
  ignore_whitespace~ : Bool = false,
) -> String {
  let old_lines = prepare_lines(old_text, ignore_whitespace)
  let new_lines = prepare_lines(new_text, ignore_whitespace)
  let hunks = @diff.Diff(old=old_lines[:], new=new_lines[:], algorithm~).group(
    context~,
  )
  let buf = StringBuilder()
  for h in hunks {
    buf.write_string(ansi_cyan)
    buf.write_string(h.header())
    buf.write_string(ansi_reset)
    buf.write_char('\n')
    let old_view = h.old_view()
    let new_view = h.new_view()
    let pending_deletes : Array[String] = []
    let pending_inserts : Array[String] = []
    for edit in h.edits() {
      match edit {
        @diff.Edit::Equal(old_index~, len~, ..) => {
          flush_changed(pending_deletes, pending_inserts, buf)
          for i in old_index..<(old_index + len) {
            buf.write_char(' ')
            buf.write_string(old_view[i])
            buf.write_char('\n')
          }
        }
        @diff.Edit::Delete(old_index~, old_len~, ..) =>
          for i in old_index..<(old_index + old_len) {
            pending_deletes.push(old_view[i])
          }
        @diff.Edit::Insert(new_index~, new_len~, ..) =>
          for i in new_index..<(new_index + new_len) {
            pending_inserts.push(new_view[i])
          }
      }
    }
    flush_changed(pending_deletes, pending_inserts, buf)
  }
  buf.to_string()
}

///|
fn edit_json(edit : @diff.Edit) -> @json.Json {
  match edit {
    @diff.Edit::Equal(old_index~, new_index~, len~) =>
      @json.Json::object(
        Map([
          ("op", @json.Json::string("equal")),
          ("old_index", @json.Json::number(old_index.to_double())),
          ("new_index", @json.Json::number(new_index.to_double())),
          ("len", @json.Json::number(len.to_double())),
        ]),
      )
    @diff.Edit::Delete(old_index~, old_len~, new_index~) =>
      @json.Json::object(
        Map([
          ("op", @json.Json::string("delete")),
          ("old_index", @json.Json::number(old_index.to_double())),
          ("old_len", @json.Json::number(old_len.to_double())),
          ("new_index", @json.Json::number(new_index.to_double())),
        ]),
      )
    @diff.Edit::Insert(old_index~, new_index~, new_len~) =>
      @json.Json::object(
        Map([
          ("op", @json.Json::string("insert")),
          ("old_index", @json.Json::number(old_index.to_double())),
          ("new_index", @json.Json::number(new_index.to_double())),
          ("new_len", @json.Json::number(new_len.to_double())),
        ]),
      )
  }
}

///|
/// Structured JSON diff: hunks with their header and edit operations, plus
/// insertion and deletion totals. The JSON is indented by two spaces.
pub fn diff_json(
  old_text : String,
  new_text : String,
  context~ : Int32 = 3,
  algorithm~ : @diff.DiffAlgorithm = @diff.DiffAlgorithm::Myers,
  ignore_whitespace~ : Bool = false,
) -> String {
  let old_lines = prepare_lines(old_text, ignore_whitespace)
  let new_lines = prepare_lines(new_text, ignore_whitespace)
  let d = @diff.Diff(old=old_lines[:], new=new_lines[:], algorithm~)
  let hunks : Array[@json.Json] = []
  for h in d.group(context~) {
    let edits : Array[@json.Json] = []
    for edit in h.edits() {
      edits.push(edit_json(edit))
    }
    hunks.push(
      @json.Json::object(
        Map([
          ("header", @json.Json::string(h.header())),
          ("edits", @json.Json::array(edits)),
        ]),
      ),
    )
  }
  let (insertions, deletions) = diff_stats(
    old_text,
    new_text,
    ignore_whitespace~,
  )
  @json.Json::object(
    Map([
      ("hunks", @json.Json::array(hunks)),
      ("insertions", @json.Json::number(insertions.to_double())),
      ("deletions", @json.Json::number(deletions.to_double())),
    ]),
  ).stringify(indent=2)
}
