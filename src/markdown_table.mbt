///|
/// Column alignment modes for GitHub Flavored Markdown (GFM) tables.
#derive(Debug, Eq)
pub(all) enum Alignment {
  Left
  Center
  Right
}

///|
/// Rendering configuration for GFM Markdown tables.
#derive(Debug, Eq)
pub(all) struct MarkdownOptions {
  alignments : Array[Alignment]
  pretty_pad : Bool
  escape_pipes : Bool
  min_col_width : Int32
}

///|
/// Default GFM table rendering options (padded monospace columns, escaped pipes).
pub fn MarkdownOptions::default() -> MarkdownOptions {
  { alignments: [], pretty_pad: true, escape_pipes: true, min_col_width: 3, }
}

///|
/// Creates custom GFM Markdown rendering options.
pub fn MarkdownOptions::custom(
  alignments~ : Array[Alignment] = [],
  pretty_pad~ : Bool = true,
  escape_pipes~ : Bool = true,
  min_col_width~ : Int32 = 3,
) -> MarkdownOptions {
  { alignments, pretty_pad, escape_pipes, min_col_width, }
}

///|
fn sanitize_markdown_cell(cell : String, escape_pipes : Bool) -> String {
  let chars : Array[Char] = []
  for c in cell {
    chars.push(c)
  }
  let n = chars.length()
  let sb = StringBuilder()
  let mut i = 0
  while i < n {
    let ch = chars[i]
    if ch == '\r' {
      if i + 1 < n && chars[i + 1] == '\n' {
        i = i + 1
      }
      sb.write_string("<br>")
    } else if ch == '\n' {
      sb.write_string("<br>")
    } else if ch == '|' && escape_pipes {
      sb.write_string("\\|")
    } else {
      sb.write_char(ch)
    }
    i = i + 1
  }
  sb.to_string()
}

///|
fn unicode_char_len(s : String) -> Int32 {
  let mut count = 0
  for _ in s {
    count = count + 1
  }
  count
}

///|
fn write_repeated_char(sb : StringBuilder, ch : Char, count : Int32) -> Unit {
  let mut i = 0
  while i < count {
    sb.write_char(ch)
    i = i + 1
  }
}

///|
fn alignment_at(alignments : Array[Alignment], col : Int32) -> Alignment {
  if col < alignments.length() {
    alignments[col]
  } else {
    Alignment::Left
  }
}

///|
fn min_width_for_alignment(align : Alignment, base_min : Int32) -> Int32 {
  let effective_base = if base_min < 3 { 3 } else { base_min }
  match align {
    Alignment::Left => if effective_base < 4 { 4 } else { effective_base }
    Alignment::Right => if effective_base < 4 { 4 } else { effective_base }
    Alignment::Center => if effective_base < 5 { 5 } else { effective_base }
  }
}

///|
fn format_padded_cell(
  text : String,
  width : Int32,
  align : Alignment,
) -> String {
  let len = unicode_char_len(text)
  if len >= width {
    return text
  }
  let pad = width - len
  let sb = StringBuilder()
  match align {
    Alignment::Left => {
      sb.write_string(text)
      write_repeated_char(sb, ' ', pad)
    }
    Alignment::Right => {
      write_repeated_char(sb, ' ', pad)
      sb.write_string(text)
    }
    Alignment::Center => {
      let left_pad = pad / 2
      let right_pad = pad - left_pad
      write_repeated_char(sb, ' ', left_pad)
      sb.write_string(text)
      write_repeated_char(sb, ' ', right_pad)
    }
  }
  sb.to_string()
}

///|
fn format_separator_cell(
  width : Int32,
  align : Alignment,
  pretty_pad : Bool,
) -> String {
  if !pretty_pad {
    return match align {
      Alignment::Left => ":---"
      Alignment::Center => ":---:"
      Alignment::Right => "---:"
    }
  }
  let sb = StringBuilder()
  match align {
    Alignment::Left => {
      sb.write_char(':')
      write_repeated_char(sb, '-', width - 1)
    }
    Alignment::Right => {
      write_repeated_char(sb, '-', width - 1)
      sb.write_char(':')
    }
    Alignment::Center => {
      sb.write_char(':')
      write_repeated_char(sb, '-', width - 2)
      sb.write_char(':')
    }
  }
  sb.to_string()
}

///|
/// Renders headers and 2D rows into a GitHub Flavored Markdown (GFM) table.
///
/// Escapes embedded `|` pipes as `\|`, converts embedded line breaks to `<br>`,
/// supports per-column Left/Center/Right alignment markers (`:---`, `:---:`, `---:`),
/// and aligns column pipes across all rows when `options.pretty_pad` is enabled.
pub fn render_markdown_table(
  headers : Array[String],
  rows : Array[Array[String]],
  options~ : MarkdownOptions = MarkdownOptions::default(),
) -> String {
  let mut col_count = headers.length()
  let mut r = 0
  while r < rows.length() {
    if rows[r].length() > col_count {
      col_count = rows[r].length()
    }
    r = r + 1
  }
  if col_count == 0 {
    return ""
  }

  let clean_headers : Array[String] = []
  let mut c = 0
  while c < col_count {
    let raw_h = if c < headers.length() { headers[c] } else { "" }
    clean_headers.push(sanitize_markdown_cell(raw_h, options.escape_pipes))
    c = c + 1
  }

  let clean_rows : Array[Array[String]] = []
  r = 0
  while r < rows.length() {
    let row = rows[r]
    let clean_row : Array[String] = []
    c = 0
    while c < col_count {
      let raw_cell = if c < row.length() { row[c] } else { "" }
      clean_row.push(sanitize_markdown_cell(raw_cell, options.escape_pipes))
      c = c + 1
    }
    clean_rows.push(clean_row)
    r = r + 1
  }

  let widths : Array[Int32] = []
  c = 0
  while c < col_count {
    let align = alignment_at(options.alignments, c)
    let mut w = min_width_for_alignment(align, options.min_col_width)
    let h_len = unicode_char_len(clean_headers[c])
    if h_len > w {
      w = h_len
    }
    r = 0
    while r < clean_rows.length() {
      let cell_len = unicode_char_len(clean_rows[r][c])
      if cell_len > w {
        w = cell_len
      }
      r = r + 1
    }
    widths.push(w)
    c = c + 1
  }

  let sb = StringBuilder()

  // 1. Header row
  sb.write_char('|')
  c = 0
  while c < col_count {
    sb.write_char(' ')
    let align = alignment_at(options.alignments, c)
    let cell_out = if options.pretty_pad {
      format_padded_cell(clean_headers[c], widths[c], align)
    } else {
      clean_headers[c]
    }
    sb.write_string(cell_out)
    sb.write_string(" |")
    c = c + 1
  }

  // 2. GFM alignment delimiter row
  sb.write_string("\n|")
  c = 0
  while c < col_count {
    sb.write_char(' ')
    let align = alignment_at(options.alignments, c)
    sb.write_string(format_separator_cell(widths[c], align, options.pretty_pad))
    sb.write_string(" |")
    c = c + 1
  }

  // 3. Data rows
  r = 0
  while r < clean_rows.length() {
    sb.write_string("\n|")
    c = 0
    while c < col_count {
      sb.write_char(' ')
      let align = alignment_at(options.alignments, c)
      let cell_out = if options.pretty_pad {
        format_padded_cell(clean_rows[r][c], widths[c], align)
      } else {
        clean_rows[r][c]
      }
      sb.write_string(cell_out)
      sb.write_string(" |")
      c = c + 1
    }
    r = r + 1
  }

  sb.to_string()
}

///|
/// Renders a `Table` directly into a GFM Markdown table string.
pub fn Table::to_markdown(
  self : Table,
  alignments~ : Array[Alignment] = [],
  pretty_pad~ : Bool = true,
) -> String {
  let opts = MarkdownOptions::custom(alignments~, pretty_pad~)
  render_markdown_table(self.headers, self.rows, options=opts)
}

///|
/// Parses a CSV/TSV string (first row as headers) and renders it as a GFM Markdown table.
pub fn csv_to_markdown(
  csv_input : String,
  alignments~ : Array[Alignment] = [],
  csv_options~ : CsvOptions = CsvOptions::default(),
  pretty_pad~ : Bool = true,
) -> String raise CsvError {
  let table = Table::from_csv(csv_input, has_header=true, options=csv_options)
  table.to_markdown(alignments~, pretty_pad~)
}
