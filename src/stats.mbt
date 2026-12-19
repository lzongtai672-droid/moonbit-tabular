///|
/// Structured errors raised by numerical parsing and statistical calculations.
#derive(Debug, Eq)
pub(all) suberror StatsError {
  EmptyDataset
  InvalidNumber(String)
  InvalidPercentile(Double)
}

///|
/// Comprehensive descriptive statistics summary for a numeric series or column.
#derive(Debug, Eq)
pub(all) struct ColumnSummary {
  count : Int
  null_count : Int
  sum : Double
  mean : Double
  median : Double
  min : Double
  max : Double
  variance : Double
  sample_variance : Double
  std_dev : Double
  sample_std_dev : Double
  p25 : Double
  p75 : Double
  iqr : Double
}

///|
fn is_ascii_whitespace(ch : Char) -> Bool {
  ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n'
}

///|
fn trim_ascii(raw : String) -> String {
  let chars : Array[Char] = []
  for c in raw {
    chars.push(c)
  }
  let n = chars.length()
  let mut start = 0
  while start < n && is_ascii_whitespace(chars[start]) {
    start = start + 1
  }
  let mut end = n - 1
  while end >= start && is_ascii_whitespace(chars[end]) {
    end = end - 1
  }
  if start > end {
    return ""
  }
  let sb = StringBuilder()
  let mut i = start
  while i <= end {
    sb.write_char(chars[i])
    i = i + 1
  }
  sb.to_string()
}

///|
fn digit_value(ch : Char) -> Int? {
  match ch {
    '0' => Some(0)
    '1' => Some(1)
    '2' => Some(2)
    '3' => Some(3)
    '4' => Some(4)
    '5' => Some(5)
    '6' => Some(6)
    '7' => Some(7)
    '8' => Some(8)
    '9' => Some(9)
    _ => None
  }
}

///|
fn pow10_double(exp : Int) -> Double {
  let mut result = 1.0
  let mut base = 10.0
  let mut e = exp
  while e > 0 {
    if e % 2 == 1 {
      result = result * base
    }
    base = base * base
    e = e / 2
  }
  result
}

///|
/// Parses a decimal or scientific-notation string into an IEEE-754 `Double`.
///
/// Trims surrounding whitespace and rejects empty strings or trailing non-numeric text.
pub fn parse_number(raw : String) -> Double raise StatsError {
  let trimmed = trim_ascii(raw)
  let chars : Array[Char] = []
  for c in trimmed {
    chars.push(c)
  }
  let n = chars.length()
  if n == 0 {
    raise StatsError::InvalidNumber(raw)
  }

  let mut i = 0
  let mut sign = 1.0
  if chars[i] == '+' {
    i = i + 1
  } else if chars[i] == '-' {
    sign = -1.0
    i = i + 1
  }

  if i >= n {
    raise StatsError::InvalidNumber(raw)
  }

  let mut mantissa = 0.0
  let mut sig_digits = 0
  let mut total_digits = 0
  let mut exp_offset = 0

  while i < n {
    match digit_value(chars[i]) {
      Some(d) => {
        total_digits = total_digits + 1
        if !(mantissa == 0.0 && d == 0) {
          if sig_digits < 17 {
            mantissa = mantissa * 10.0 + d.to_double()
            sig_digits = sig_digits + 1
          } else {
            exp_offset = exp_offset + 1
          }
        }
        i = i + 1
      }
      None => break
    }
  }

  if i < n && chars[i] == '.' {
    i = i + 1
    while i < n {
      match digit_value(chars[i]) {
        Some(d) => {
          total_digits = total_digits + 1
          if mantissa == 0.0 && d == 0 {
            exp_offset = exp_offset - 1
          } else if sig_digits < 17 {
            mantissa = mantissa * 10.0 + d.to_double()
            sig_digits = sig_digits + 1
            exp_offset = exp_offset - 1
          }
          i = i + 1
        }
        None => break
      }
    }
  }

  if total_digits == 0 {
    raise StatsError::InvalidNumber(raw)
  }

  let mut explicit_exp = 0
  if i < n && (chars[i] == 'e' || chars[i] == 'E') {
    i = i + 1
    if i >= n {
      raise StatsError::InvalidNumber(raw)
    }
    let mut exp_sign = 1
    if chars[i] == '+' {
      i = i + 1
    } else if chars[i] == '-' {
      exp_sign = -1
      i = i + 1
    }
    let mut exp_digits = 0
    while i < n {
      match digit_value(chars[i]) {
        Some(d) => {
          exp_digits = exp_digits + 1
          if explicit_exp < 10000 {
            explicit_exp = explicit_exp * 10 + d
          }
          i = i + 1
        }
        None => break
      }
    }
    if exp_digits == 0 {
      raise StatsError::InvalidNumber(raw)
    }
    explicit_exp = explicit_exp * exp_sign
  }

  if i != n {
    raise StatsError::InvalidNumber(raw)
  }

  if mantissa == 0.0 {
    return 0.0
  }

  let net_exp = explicit_exp + exp_offset
  let scaled = if net_exp >= 0 {
    mantissa * pow10_double(net_exp)
  } else {
    mantissa / pow10_double(-net_exp)
  }
  sign * scaled
}

///|
fn copy_and_sort(values : Array[Double]) -> Array[Double] {
  let arr : Array[Double] = []
  let mut i = 0
  while i < values.length() {
    arr.push(values[i])
    i = i + 1
  }
  quicksort_range(arr, 0, arr.length() - 1)
  arr
}

///|
fn quicksort_range(arr : Array[Double], low : Int, high : Int) -> Unit {
  if low >= high {
    return
  }
  let mid = low + (high - low) / 2
  let pivot = arr[mid]
  let mut i = low
  let mut j = high
  while i <= j {
    while arr[i] < pivot {
      i = i + 1
    }
    while arr[j] > pivot {
      j = j - 1
    }
    if i <= j {
      let tmp = arr[i]
      arr[i] = arr[j]
      arr[j] = tmp
      i = i + 1
      j = j - 1
    }
  }
  if low < j {
    quicksort_range(arr, low, j)
  }
  if i < high {
    quicksort_range(arr, i, high)
  }
}

///|
/// Computes the arithmetic sum of an array of numbers (`0.0` for empty arrays).
pub fn sum(values : Array[Double]) -> Double {
  let mut total = 0.0
  let mut i = 0
  while i < values.length() {
    total = total + values[i]
    i = i + 1
  }
  total
}

///|
/// Computes the arithmetic mean of a non-empty numeric array.
pub fn mean(values : Array[Double]) -> Double raise StatsError {
  let n = values.length()
  if n == 0 {
    raise StatsError::EmptyDataset
  }
  sum(values) / n.to_double()
}

///|
/// Returns the minimum value in a non-empty numeric array.
pub fn min_value(values : Array[Double]) -> Double raise StatsError {
  let n = values.length()
  if n == 0 {
    raise StatsError::EmptyDataset
  }
  let mut best = values[0]
  let mut i = 1
  while i < n {
    if values[i] < best {
      best = values[i]
    }
    i = i + 1
  }
  best
}

///|
/// Returns the maximum value in a non-empty numeric array.
pub fn max_value(values : Array[Double]) -> Double raise StatsError {
  let n = values.length()
  if n == 0 {
    raise StatsError::EmptyDataset
  }
  let mut best = values[0]
  let mut i = 1
  while i < n {
    if values[i] > best {
      best = values[i]
    }
    i = i + 1
  }
  best
}

///|
/// Computes the median (50th percentile) without mutating the input array.
pub fn median(values : Array[Double]) -> Double raise StatsError {
  let n = values.length()
  if n == 0 {
    raise StatsError::EmptyDataset
  }
  let sorted = copy_and_sort(values)
  let mid = n / 2
  if n % 2 == 1 {
    sorted[mid]
  } else {
    (sorted[mid - 1] + sorted[mid]) / 2.0
  }
}

///|
fn sorted_percentile(sorted : Array[Double], p : Double) -> Double {
  let n = sorted.length()
  if n == 1 {
    return sorted[0]
  }
  let pos = p / 100.0 * (n - 1).to_double()
  let lower = pos.to_int()
  let upper = if lower + 1 < n { lower + 1 } else { lower }
  let weight = pos - lower.to_double()
  sorted[lower] + (sorted[upper] - sorted[lower]) * weight
}

///|
/// Computes the `p`-th percentile (`0.0 <= p <= 100.0`) using linear interpolation (R-7 / NumPy standard).
pub fn percentile(values : Array[Double], p : Double) -> Double raise StatsError {
  if values.length() == 0 {
    raise StatsError::EmptyDataset
  }
  if p < 0.0 || p > 100.0 {
    raise StatsError::InvalidPercentile(p)
  }
  let sorted = copy_and_sort(values)
  sorted_percentile(sorted, p)
}
