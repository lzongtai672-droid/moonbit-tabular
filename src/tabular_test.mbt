///|
test "csv basic parsing and trailing newline" {
  let rows1 = @tabular.parse_csv("id,name,role\n1,Alice,Engineer\n2,Bob,Designer\n")
  assert_eq(rows1, [
    ["id", "name", "role"],
    ["1", "Alice", "Engineer"],
    ["2", "Bob", "Designer"],
  ])
  let rows_crlf = @tabular.parse_csv("x,y\r\n10,20\r\n")
  assert_eq(rows_crlf, [["x", "y"], ["10", "20"]])
  let empty = @tabular.parse_csv("")
  assert_eq(empty.length(), 0)
}

///|
test "csv quoted fields and escaped double quotes" {
  let input = "\"hello, world\",\"He said \"\"MoonBit!\"\"\",\"\"\"\",\"\""
  let rows = @tabular.parse_csv(input)
  assert_eq(rows, [["hello, world", "He said \"MoonBit!\"", "\"", ""]])
  inspect(rows[0][1], content="He said \"MoonBit!\"")
}

///|
test "csv multiline quoted fields" {
  let input = "id,note\n1,\"Line 1\nLine 2\r\nLine 3\"\n2,\"Single\""
  let rows = @tabular.parse_csv(input)
  assert_eq(rows.length(), 3)
  inspect(rows[1][0], content="1")
  inspect(rows[1][1], content="Line 1\nLine 2\r\nLine 3")
  inspect(rows[2][1], content="Single")
}

///|
test "csv empty cells leading trailing commas and blank lines" {
  let rows = @tabular.parse_csv(",a,,\n,,b,")
  assert_eq(rows, [["", "a", "", ""], ["", "", "b", ""]])

  let skip_opts = @tabular.CsvOptions::custom(skip_empty_lines=true)
  let cleaned = @tabular.parse_csv("a,b\n\n1,2\r\n\r\n\"\"\n", options=skip_opts)
  assert_eq(cleaned, [["a", "b"], ["1", "2"], [""]])
}

///|
test "csv whitespace trimming preserves quoted spaces" {
  let opts = @tabular.CsvOptions::custom(trim_whitespace=true)
  let rows = @tabular.parse_csv(
    "  alpha , \"  padded  \" , beta  \n  1 ,  , 3 ",
    options=opts,
  )
  assert_eq(rows, [["alpha", "  padded  ", "beta"], ["1", "", "3"]])
}

///|
test "tsv parsing and serialization" {
  let raw_tsv = "lang\tyear\ttag\nMoonBit\t2026\t\"fast\twasm\""
  let parsed = @tabular.parse_tsv(raw_tsv)
  assert_eq(parsed, [["lang", "year", "tag"], ["MoonBit", "2026", "fast\twasm"]])
  let serialized = @tabular.stringify_tsv(parsed)
  inspect(serialized, content="lang\tyear\ttag\nMoonBit\t2026\t\"fast\twasm\"")
}

///|
test "csv custom delimiter semicolon" {
  let opts = @tabular.CsvOptions::custom(delimiter=';')
  let rows = @tabular.parse_csv(
    "item;price_eur\nKeyboard;12,50\n\"Mouse;Pro\";49,99",
    options=opts,
  )
  assert_eq(rows, [
    ["item", "price_eur"],
    ["Keyboard", "12,50"],
    ["Mouse;Pro", "49,99"],
  ])
}

///|
test "csv strict error diagnostics" {
  let mut hit1 = false
  try {
    let _ = @tabular.parse_csv("a,b\n1,\"unclosed\n2,3")
  } catch {
    @tabular.CsvError::UnterminatedQuote(line, col) => {
      assert_eq(line, 2)
      assert_eq(col, 3)
      hit1 = true
    }
    _ => ()
  }
  assert_true(hit1)

  let mut hit2 = false
  try {
    let _ = @tabular.parse_csv("a,b\"c,d")
  } catch {
    @tabular.CsvError::UnexpectedQuoteInUnquotedField(line, col) => {
      assert_eq(line, 1)
      assert_eq(col, 4)
      hit2 = true
    }
    _ => ()
  }
  assert_true(hit2)

  let mut hit3 = false
  try {
    let _ = @tabular.parse_csv("\"abc\"x,def")
  } catch {
    @tabular.CsvError::UnexpectedCharAfterQuote(line, col, ch) => {
      assert_eq(line, 1)
      assert_eq(col, 6)
      assert_eq(ch, 'x')
      hit3 = true
    }
    _ => ()
  }
  assert_true(hit3)
}

///|
test "csv roundtrip serialization" {
  let original = [
    ["col,1", "col\"2", "col\n3", ""],
    ["", "\"\"", "normal", "a,b\nc\"d"],
  ]
  let encoded = @tabular.stringify_csv(
    original,
    options=@tabular.CsvOptions::custom(line_ending="\r\n"),
  )
  let decoded = @tabular.parse_csv(encoded)
  assert_eq(decoded, original)
}

///|
test "table construction header projection and filtering" {
  let csv = "city,region,pop\nShenzhen,South,1768\nShanghai,East,2487\nGuangzhou,South,1882"
  let tbl = @tabular.Table::from_csv(csv)
  inspect(tbl.row_count(), content="3")
  inspect(tbl.col_count(), content="3")
  assert_eq(tbl.column("city"), ["Shenzhen", "Shanghai", "Guangzhou"])

  let south = tbl
    .filter_rows(fn(row) { row[1] == "South" })
    .select_columns(["city", "pop"])
  assert_eq(south.headers, ["city", "pop"])
  assert_eq(south.rows, [["Shenzhen", "1768"], ["Guangzhou", "1882"]])

  let mut hit_ragged = false
  try {
    let _ = @tabular.Table::from_csv("a,b,c\n1,2")
  } catch {
    @tabular.CsvError::InconsistentColumnCount(row_idx, exp, act) => {
      assert_eq(row_idx, 1)
      assert_eq(exp, 3)
      assert_eq(act, 2)
      hit_ragged = true
    }
    _ => ()
  }
  assert_true(hit_ragged)

  let mut hit_missing = false
  try {
    let _ = tbl.column("unknown")
  } catch {
    @tabular.CsvError::ColumnNotFound(name) => {
      inspect(name, content="unknown")
      hit_missing = true
    }
    _ => ()
  }
  assert_true(hit_missing)
}

///|
test "markdown table left center right alignment" {
  let headers = ["ID", "Module", "PassRate"]
  let rows = [["1", "csv", "100.0%"], ["12", "stats", "99.8%"]]
  let opts = @tabular.MarkdownOptions::custom(
    alignments=[
      @tabular.Alignment::Left,
      @tabular.Alignment::Center,
      @tabular.Alignment::Right,
    ],
    pretty_pad=true,
  )
  let md = @tabular.render_markdown_table(headers, rows, options=opts)
  let expected = "| ID   | Module | PassRate |\n" +
    "| :--- | :----: | -------: |\n" +
    "| 1    |  csv   |   100.0% |\n" +
    "| 12   | stats  |    99.8% |"
  inspect(md, content=expected)
}

///|
test "markdown table pipe escaping and multiline br" {
  let md = @tabular.render_markdown_table(["Expr", "Notes"], [
    ["a | b", "first\nsecond\r\nthird"],
  ])
  let compact = @tabular.render_markdown_table(
    ["Expr", "Notes"],
    [["a | b", "first\nsecond\r\nthird"]],
    options=@tabular.MarkdownOptions::custom(pretty_pad=false),
  )
  inspect(
    compact,
    content="| Expr | Notes |\n| :--- | :--- |\n| a \\| b | first<br>second<br>third |",
  )
  inspect(
    md,
    content="| Expr   | Notes                    |\n| :----- | :----------------------- |\n| a \\| b | first<br>second<br>third |",
  )
}

///|
test "csv_to_markdown pipeline" {
  let csv = "Name,Score\nAlice,95\nBob,88"
  let md = @tabular.csv_to_markdown(
    csv,
    alignments=[@tabular.Alignment::Left, @tabular.Alignment::Right],
    pretty_pad=false,
  )
  inspect(
    md,
    content="| Name | Score |\n| :--- | ---: |\n| Alice | 95 |\n| Bob | 88 |",
  )
}
