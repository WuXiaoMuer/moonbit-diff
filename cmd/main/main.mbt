// moonbit-diff command line interface.

///|
const VERSION : String = "0.1.0"

///|
fn read_text(path : String) -> String {
  try @fs.read_file_to_string(path) catch {
    @fs.IOError(msg) => {
      eprintln("moonbit-diff: cannot read \{path}: \{msg}")
      @env.exit(2)
    }
  } noraise {
    text => text
  }
}

///|
fn first_value(values : Map[String, Array[String]], key : String) -> String? {
  match values.get(key) {
    Some(vs) => vs.get(0)
    None => None
  }
}

///|
fn main {
  let cmd = @argparse.Command(
    "moonbit-diff",
    version=VERSION,
    about="A line and word diff tool written in MoonBit.",
    flags=[
      @argparse.FlagArg("color", about="Always colorize the output"),
      @argparse.FlagArg("json", about="Emit a structured JSON diff"),
      @argparse.FlagArg("stat", about="Print a summary instead of the diff"),
      @argparse.FlagArg("patience", about="Use the patience diff algorithm"),
      @argparse.FlagArg(
        "check",
        short='q',
        about="Exit with status 1 when the files differ, without printing",
      ),
      @argparse.FlagArg(
        "ignore-whitespace",
        short='w',
        about="Ignore whitespace differences",
      ),
      @argparse.FlagArg(
        "word-diff",
        about="Show word-level changes with [-removed-] / {+added+} markers",
      ),
    ],
    options=[
      @argparse.OptionArg(
        "context",
        short='U',
        about="Lines of context around each change (default: 3)",
        default_values=["3"],
      ),
      @argparse.OptionArg(
        "output",
        short='o',
        about="Write the output to a file instead of stdout",
      ),
      @argparse.OptionArg(
        "algorithm",
        about="Diff algorithm: myers (default) or patience",
        default_values=["myers"],
      ),
    ],
    positionals=[
      @argparse.PositionArg("old", about="Old file"),
      @argparse.PositionArg("new", about="New file"),
    ],
  )
  let matches = try cmd.parse() catch {
    err => {
      eprintln(err.to_string())
      @env.exit(2)
    }
  } noraise {
    m => m
  }
  let flags = matches.flags
  let values = matches.values
  let color = flags.get("color").unwrap_or(false)
  let as_json = flags.get("json").unwrap_or(false)
  let stat = flags.get("stat").unwrap_or(false)
  let patience = flags.get("patience").unwrap_or(false)
  let check = flags.get("check").unwrap_or(false)
  let ignore_ws = flags.get("ignore-whitespace").unwrap_or(false)
  let word_diff = flags.get("word-diff").unwrap_or(false)
  let context = match first_value(values, "context") {
    Some(s) =>
      try @string.parse_int(s) catch {
        _ => {
          eprintln("moonbit-diff: invalid context value \{s}")
          @env.exit(2)
        }
      } noraise {
        n => n
      }
    None => 3
  }
  if context < 0 {
    eprintln("moonbit-diff: context must be non-negative")
    @env.exit(2)
  }
  let old_path = first_value(values, "old").unwrap_or("")
  let new_path = first_value(values, "new").unwrap_or("")
  let old_text = read_text(old_path)
  let new_text = read_text(new_path)
  let algorithm_name = first_value(values, "algorithm").unwrap_or("myers")
  let algorithm = if patience || algorithm_name == "patience" {
    @diff.DiffAlgorithm::Patience
  } else if algorithm_name == "myers" {
    @diff.DiffAlgorithm::Myers
  } else {
    eprintln(
      "moonbit-diff: unknown algorithm \{algorithm_name} (expected myers or patience)",
    )
    @env.exit(2)
  }
  let output_path = first_value(values, "output")
  let mut out : String = ""
  if check {
    // Exit status only: callers use this in scripts and hooks.
  } else if as_json {
    out = @lib.diff_json(
      old_text,
      new_text,
      context~,
      algorithm~,
      ignore_whitespace=ignore_ws,
    )
  } else if stat {
    let (insertions, deletions) = @lib.diff_stats(
      old_text,
      new_text,
      ignore_whitespace=ignore_ws,
    )
    let hunks = @lib.diff_hunk_count(
      old_text,
      new_text,
      context~,
      algorithm~,
      ignore_whitespace=ignore_ws,
    )
    out = "\{insertions} insertions(+), \{deletions} deletions(-), \{hunks} hunks"
  } else if word_diff {
    let diff = @lib.diff_lines_word(
      old_text,
      new_text,
      context~,
      algorithm~,
      ignore_whitespace=ignore_ws,
    )
    if !diff.is_empty() {
      out = diff.trim_end(chars="\n").to_owned()
    }
  } else {
    let diff = if color {
      @lib.diff_lines_color(
        old_text,
        new_text,
        context~,
        algorithm~,
        ignore_whitespace=ignore_ws,
      )
    } else {
      @lib.diff_lines(
        old_text,
        new_text,
        context~,
        algorithm~,
        ignore_whitespace=ignore_ws,
      )
    }
    if !diff.is_empty() {
      out = diff.trim_end(chars="\n").to_owned()
    }
  }
  if !check {
    match output_path {
      Some(path) => {
        let text = if out.is_empty() { "" } else { out + "\n" }
        @fs.write_string_to_file(path, text) catch {
          @fs.IOError(msg) => {
            eprintln("moonbit-diff: cannot write \{path}: \{msg}")
            @env.exit(2)
          }
        }
      }
      None => if !out.is_empty() { println(out) }
    }
  }
  if old_text == new_text {
    @env.exit(0)
  } else {
    @env.exit(1)
  }
}
