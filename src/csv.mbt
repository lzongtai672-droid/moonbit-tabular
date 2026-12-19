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
