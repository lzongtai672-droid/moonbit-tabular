///|
/// Structured errors raised during RFC-4180 CSV/TSV parsing and Table operations.
#derive(Debug, Eq)
pub(all) suberror CsvError {
  UnterminatedQuote(Int, Int)
  UnexpectedQuoteInUnquotedField(Int, Int)
  UnexpectedCharAfterQuote(Int, Int, Char)
  InconsistentColumnCount(Int, Int, Int)
  ColumnNotFound(String)
  ColumnIndexOutOfBounds(Int, Int)
}

///|
/// Configurable options for CSV/TSV parsing and serialization.
#derive(Debug, Eq)
pub(all) struct CsvOptions {
  delimiter : Char
  quote : Char
  strict : Bool
  trim_whitespace : Bool
  skip_empty_lines : Bool
  line_ending : String
}

///|
/// Creates standard RFC-4180 comma-separated options.
pub fn CsvOptions::default() -> CsvOptions {
  {
    delimiter: ',',
    quote: '"',
    strict: true,
    trim_whitespace: false,
    skip_empty_lines: false,
    line_ending: "\n",
  }
}

///|
/// Creates standard tab-separated (TSV) options.
pub fn CsvOptions::tsv() -> CsvOptions {
  {
    delimiter: '\t',
    quote: '"',
    strict: true,
    trim_whitespace: false,
    skip_empty_lines: false,
    line_ending: "\n",
  }
}

///|
/// Creates customized CSV/TSV options with optional overrides.
pub fn CsvOptions::custom(
  delimiter~ : Char = ',',
  quote~ : Char = '"',
  strict~ : Bool = true,
  trim_whitespace~ : Bool = false,
  skip_empty_lines~ : Bool = false,
  line_ending~ : String = "\n"
) -> CsvOptions {
  {
    delimiter,
    quote,
    strict,
    trim_whitespace,
    skip_empty_lines,
    line_ending,
  }
}

///|
/// Internal finite-state automaton states for RFC-4180 lexical analysis.
priv enum ParseState {
  FieldStart
  Unquoted
  InQuotes
  AfterQuote
}

///|
fn is_horizontal_space(ch : Char, delimiter : Char, quote : Char) -> Bool {
  (ch == ' ' || ch == '\t') && ch != delimiter && ch != quote
}

///|
fn trim_horizontal_spaces(
  raw : String,
  delimiter : Char,
  quote : Char
) -> String {
  let chars : Array[Char] = []
  for c in raw {
    chars.push(c)
  }
  let n = chars.length()
  if n == 0 {
    return ""
  }
  let mut start = 0
  while start < n && is_horizontal_space(chars[start], delimiter, quote) {
    start = start + 1
  }
  let mut end = n - 1
  while end >= start && is_horizontal_space(chars[end], delimiter, quote) {
    end = end - 1
  }
  if start > end {
    return ""
  }
  let sb = StringBuilder()
  let mut k = start
  while k <= end {
    sb.write_char(chars[k])
    k = k + 1
  }
  sb.to_string()
}

///|
fn finalize_field(
  buf : StringBuilder,
  was_quoted : Bool,
  options : CsvOptions
) -> String {
  let raw = buf.to_string()
  if options.trim_whitespace && !was_quoted {
    trim_horizontal_spaces(raw, options.delimiter, options.quote)
  } else {
    raw
  }
}

///|
fn should_commit_row(
  row : Array[String],
  row_had_quotes : Bool,
  options : CsvOptions
) -> Bool {
  if options.skip_empty_lines &&
    !row_had_quotes &&
    row.length() == 1 &&
    row[0] == "" {
    false
  } else {
    true
  }
}

///|
/// Parses an RFC-4180 compliant CSV/TSV string into a 2D array of string cells.
///
/// Supports quoted fields, doubled quote escapes (`""`), multi-line quoted cells,
/// CRLF / LF / CR line endings, custom delimiters, whitespace trimming, and
/// exact `(line, column)` diagnostics on malformed inputs.
pub fn parse_csv(
  input : String,
  options~ : CsvOptions = CsvOptions::default()
) -> Array[Array[String]] raise CsvError {
  let chars : Array[Char] = []
  for c in input {
    chars.push(c)
  }
  let n = chars.length()
  let rows : Array[Array[String]] = []
  if n == 0 {
    return rows
  }
  let mut current_row : Array[String] = []
  let mut field_buf = StringBuilder()
  let mut state = ParseState::FieldStart
  let mut field_was_quoted = false
  let mut row_had_quotes = false
  let mut quote_start_line = 1
  let mut quote_start_col = 1
  let mut line = 1
  let mut col = 1
  let mut i = 0

  while i < n {
    let ch = chars[i]
    match state {
      ParseState::FieldStart =>
        if options.trim_whitespace &&
          is_horizontal_space(ch, options.delimiter, options.quote) {
          col = col + 1
        } else if ch == options.quote {
          state = ParseState::InQuotes
          field_was_quoted = true
          row_had_quotes = true
          quote_start_line = line
          quote_start_col = col
          col = col + 1
        } else if ch == options.delimiter {
          current_row.push("")
          field_buf = StringBuilder()
          field_was_quoted = false
          col = col + 1
        } else if ch == '\r' || ch == '\n' {
          if ch == '\r' && i + 1 < n && chars[i + 1] == '\n' {
            i = i + 1
          }
          current_row.push("")
          if should_commit_row(current_row, row_had_quotes, options) {
            rows.push(current_row)
          }
          current_row = []
          field_buf = StringBuilder()
          field_was_quoted = false
          row_had_quotes = false
          line = line + 1
          col = 1
        } else {
          field_buf.write_char(ch)
          state = ParseState::Unquoted
          col = col + 1
        }
      ParseState::Unquoted =>
        if ch == options.delimiter {
          let val = finalize_field(field_buf, field_was_quoted, options)
          current_row.push(val)
          field_buf = StringBuilder()
          field_was_quoted = false
          state = ParseState::FieldStart
          col = col + 1
        } else if ch == '\r' || ch == '\n' {
          if ch == '\r' && i + 1 < n && chars[i + 1] == '\n' {
            i = i + 1
          }
          let val = finalize_field(field_buf, field_was_quoted, options)
          current_row.push(val)
          if should_commit_row(current_row, row_had_quotes, options) {
            rows.push(current_row)
          }
          current_row = []
          field_buf = StringBuilder()
          field_was_quoted = false
          row_had_quotes = false
          state = ParseState::FieldStart
          line = line + 1
          col = 1
        } else if ch == options.quote {
          if options.strict {
            raise CsvError::UnexpectedQuoteInUnquotedField(line, col)
          } else {
            field_buf.write_char(ch)
            col = col + 1
          }
        } else {
          field_buf.write_char(ch)
          col = col + 1
        }
      ParseState::InQuotes =>
        if ch == options.quote {
          if i + 1 < n && chars[i + 1] == options.quote {
            field_buf.write_char(options.quote)
            i = i + 1
            col = col + 2
          } else {
            state = ParseState::AfterQuote
            col = col + 1
          }
        } else if ch == '\n' {
          field_buf.write_char('\n')
          line = line + 1
          col = 1
        } else if ch == '\r' {
          field_buf.write_char('\r')
          if i + 1 < n && chars[i + 1] == '\n' {
            col = col + 1
          } else {
            line = line + 1
            col = 1
          }
        } else {
          field_buf.write_char(ch)
          col = col + 1
        }
      ParseState::AfterQuote =>
        if ch == options.delimiter {
          current_row.push(field_buf.to_string())
          field_buf = StringBuilder()
          field_was_quoted = false
          state = ParseState::FieldStart
          col = col + 1
        } else if ch == '\r' || ch == '\n' {
          if ch == '\r' && i + 1 < n && chars[i + 1] == '\n' {
            i = i + 1
          }
          current_row.push(field_buf.to_string())
          if should_commit_row(current_row, row_had_quotes, options) {
            rows.push(current_row)
          }
          current_row = []
          field_buf = StringBuilder()
          field_was_quoted = false
          row_had_quotes = false
          state = ParseState::FieldStart
          line = line + 1
          col = 1
        } else if options.trim_whitespace &&
          is_horizontal_space(ch, options.delimiter, options.quote) {
          col = col + 1
        } else if options.strict {
          raise CsvError::UnexpectedCharAfterQuote(line, col, ch)
        } else {
          field_buf.write_char(ch)
          field_was_quoted = false
          state = ParseState::Unquoted
          col = col + 1
        }
    }
    i = i + 1
  }

  match state {
    ParseState::InQuotes =>
      raise CsvError::UnterminatedQuote(quote_start_line, quote_start_col)
    ParseState::FieldStart =>
      if current_row.length() > 0 {
        current_row.push("")
        if should_commit_row(current_row, row_had_quotes, options) {
          rows.push(current_row)
        }
      }
    ParseState::Unquoted => {
      let val = finalize_field(field_buf, field_was_quoted, options)
      current_row.push(val)
      if should_commit_row(current_row, row_had_quotes, options) {
        rows.push(current_row)
      }
    }
    ParseState::AfterQuote => {
      current_row.push(field_buf.to_string())
      if should_commit_row(current_row, row_had_quotes, options) {
        rows.push(current_row)
      }
    }
  }

  rows
}

///|
/// Parses a tab-separated values (TSV) string into a 2D array of string cells.
pub fn parse_tsv(input : String) -> Array[Array[String]] raise CsvError {
  parse_csv(input, options=CsvOptions::tsv())
}

///|
fn needs_quoting(cell : String, options : CsvOptions) -> Bool {
  let chars : Array[Char] = []
  for c in cell {
    if c == options.delimiter || c == options.quote || c == '\n' || c == '\r' {
      return true
    }
    chars.push(c)
  }
  let n = chars.length()
  if n > 0 &&
    options.trim_whitespace &&
    (
      is_horizontal_space(chars[0], options.delimiter, options.quote) ||
      is_horizontal_space(chars[n - 1], options.delimiter, options.quote)
    ) {
    return true
  }
  false
}

///|
/// Serializes a 2D array of rows into an RFC-4180 compliant CSV/TSV string.
///
/// Automatically wraps cells containing delimiters, quotes, or line breaks in
/// quotes and escapes embedded quotes by doubling them (`""`).
pub fn stringify_csv(
  rows : Array[Array[String]],
  options~ : CsvOptions = CsvOptions::default()
) -> String {
  let sb = StringBuilder()
  let row_count = rows.length()
  let mut r = 0
  while r < row_count {
    if r > 0 {
      sb.write_string(options.line_ending)
    }
    let row = rows[r]
    let col_count = row.length()
    let mut c = 0
    while c < col_count {
      if c > 0 {
        sb.write_char(options.delimiter)
      }
      let cell = row[c]
      if needs_quoting(cell, options) {
        sb.write_char(options.quote)
        for ch in cell {
          if ch == options.quote {
            sb.write_char(options.quote)
            sb.write_char(options.quote)
          } else {
            sb.write_char(ch)
          }
        }
        sb.write_char(options.quote)
      } else {
        sb.write_string(cell)
      }
      c = c + 1
    }
    r = r + 1
  }
  sb.to_string()
}

///|
/// Serializes a 2D array of rows into a tab-separated values (TSV) string.
pub fn stringify_tsv(rows : Array[Array[String]]) -> String {
  stringify_csv(rows, options=CsvOptions::tsv())
}
