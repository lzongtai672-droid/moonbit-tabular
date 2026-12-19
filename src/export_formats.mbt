///|
fn escape_json_string(raw : String) -> String {
  let sb = StringBuilder()
  sb.write_char('"')
  for ch in raw {
    match ch {
      '"' => sb.write_string("\\\"")
      '\\' => sb.write_string("\\\\")
      '\n' => sb.write_string("\\n")
      '\r' => sb.write_string("\\r")
      '\t' => sb.write_string("\\t")
      _ => sb.write_char(ch)
    }
  }
  sb.write_char('"')
  sb.to_string()
}

///|
/// Exports all rows of a `Table` as newline-delimited JSON objects (NDJSON / JSON Lines),
/// mapping each column header to its string cell value in that row.
pub fn Table::to_ndjson(self : Table) -> String {
  if self.rows.length() == 0 || self.headers.length() == 0 {
    return ""
  }
  let sb = StringBuilder()
  let mut r = 0
  while r < self.rows.length() {
    if r > 0 {
      sb.write_char('\n')
    }
    sb.write_char('{')
    let row = self.rows[r]
    let mut c = 0
    while c < self.headers.length() {
      if c > 0 {
        sb.write_char(',')
      }
      sb.write_string(escape_json_string(self.headers[c]))
      sb.write_char(':')
      let val = if c < row.length() { row[c] } else { "" }
      sb.write_string(escape_json_string(val))
      c = c + 1
    }
    sb.write_char('}')
    r = r + 1
  }
  sb.to_string()
}

///|
fn write_ascii_border(sb : StringBuilder, widths : Array[Int32]) -> Unit {
  sb.write_char('+')
  let mut c = 0
  while c < widths.length() {
    let mut k = 0
    while k < widths[c] + 2 {
      sb.write_char('-')
      k = k + 1
    }
    sb.write_char('+')
    c = c + 1
  }
}

///|
/// Renders a `Table` as an ASCII box-drawing table (`+---+---+`) suitable for CLI logs and terminals.
pub fn Table::to_ascii_box(self : Table) -> String {
  let col_count = self.headers.length()
  if col_count == 0 {
    return ""
  }
  let clean_headers : Array[String] = []
  let widths : Array[Int32] = []
  let mut c = 0
  while c < col_count {
    let h = sanitize_markdown_cell(self.headers[c], false)
    clean_headers.push(h)
    let h_len = unicode_char_len(h)
    widths.push(if h_len < 1 { 1 } else { h_len })
    c = c + 1
  }

  let clean_rows : Array[Array[String]] = []
  let mut r = 0
  while r < self.rows.length() {
    let row = self.rows[r]
    let cr : Array[String] = []
    c = 0
    while c < col_count {
      let cell = if c < row.length() {
        sanitize_markdown_cell(row[c], false)
      } else {
        ""
      }
      let len = unicode_char_len(cell)
      if len > widths[c] {
        widths[c] = len
      }
      cr.push(cell)
      c = c + 1
    }
    clean_rows.push(cr)
    r = r + 1
  }

  let sb = StringBuilder()
  write_ascii_border(sb, widths)
  sb.write_string("\n|")
  c = 0
  while c < col_count {
    sb.write_char(' ')
    sb.write_string(
      format_padded_cell(clean_headers[c], widths[c], Alignment::Left),
    )
    sb.write_string(" |")
    c = c + 1
  }
  sb.write_char('\n')
  write_ascii_border(sb, widths)

  r = 0
  while r < clean_rows.length() {
    sb.write_string("\n|")
    c = 0
    while c < col_count {
      sb.write_char(' ')
      sb.write_string(
        format_padded_cell(clean_rows[r][c], widths[c], Alignment::Left),
      )
      sb.write_string(" |")
      c = c + 1
    }
    r = r + 1
  }
  sb.write_char('\n')
  write_ascii_border(sb, widths)
  sb.to_string()
}
