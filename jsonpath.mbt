///|
/// moonbit-jsonpath: a small JSONPath query library for MoonBit.
///
/// Supported subset (RFC 9535 inspired, deliberately practical):
/// - `$`                 root
/// - `.name`             child member
/// - `['name']` / `["name"]` bracket child member
/// - `[n]`               array index (negative counts from the end)
/// - `.*` / `[*]`        wildcard: all members / elements
/// - `..name`            recursive descent, then child member
/// - `..*`               recursive descent, all descendants
/// - `[start:end:step]`  array slice (any part optional, negatives allowed)
/// - `[?(@.price < 10)]` filter over array elements / object members:
///   existence `@.a.b`, and comparisons `== != < <= > >=` against a
///   string, number, `true`, `false` or `null` literal.
///
/// Design choices:
/// - Pure functions, no external dependencies; values are core `@json.Json`.
/// - Parsing and evaluation are separate: parse once, evaluate many times.
/// - Evaluation never raises: a segment that does not apply to a value
///   simply contributes no results (standard JSONPath nodelist semantics).
/// - Results keep document order. Object member order follows the core
///   `Map` iteration order.

///|
/// One step of a parsed JSONPath query.
#derive(Eq, Debug)
pub(all) enum Segment {
  /// `.name` or `['name']`
  Child(String)
  /// `[n]`, negative counts from the end of an array.
  Index(Int32)
  /// `.*` or `[*]`
  Wildcard
  /// `..name`
  RecursiveChild(String)
  /// `..*`
  RecursiveWildcard
  /// `[start:end:step]`, each part optional.
  Slice(Int32?, Int32?, Int32?)
  /// `[?(...)]`
  Filter(FilterExpr)
}

///|
/// A literal on the right-hand side of a filter comparison.
#derive(Eq, Debug)
pub(all) enum Literal {
  Str(String)
  Num(Double)
  Bool(Bool)
  Null
}

///|
/// Comparison operators usable in filters.
#derive(Eq, Debug)
pub(all) enum CmpOp {
  Eq
  Ne
  Lt
  Le
  Gt
  Ge
}

///|
/// A filter expression: `@.a.b` existence, or `@.a.b <op> literal`.
/// The path is relative to the candidate element; an empty path is `@`
/// itself (for example `[?(@ > 3)]` over an array of numbers).
#derive(Eq, Debug)
pub(all) enum FilterExpr {
  Exists(Array[String])
  Compare(Array[String], CmpOp, Literal)
}

///|
/// A parsed JSONPath query: an ordered list of segments applied to `$`.
#derive(Debug)
pub struct Query {
  segments : Array[Segment]
}

///|
/// Raised by `parse_query` when the query text is not valid in the
/// supported subset. Carries a human-readable message and the character
/// offset at which parsing failed.
#derive(Debug)
pub suberror QueryError {
  Invalid(String, Int32)
}

///|
/// Number of segments in a parsed query (`$` alone has zero).
pub fn Query::length(self : Query) -> Int32 {
  self.segments.length()
}

// ---------------------------------------------------------------------------
// Parser
// ---------------------------------------------------------------------------

///|
priv struct Parser {
  chars : Array[Char]
  mut pos : Int32
}

///|
fn Parser::peek(self : Parser) -> Char? {
  if self.pos < self.chars.length() {
    Some(self.chars[self.pos])
  } else {
    None
  }
}

///|
fn Parser::peek_at(self : Parser, offset : Int32) -> Char? {
  let i = self.pos + offset
  if i < self.chars.length() {
    Some(self.chars[i])
  } else {
    None
  }
}

///|
fn Parser::bump(self : Parser) -> Char? {
  let c = self.peek()
  if c is Some(_) {
    self.pos += 1
  }
  c
}

///|
fn Parser::fail(self : Parser, message : String) -> Unit raise QueryError {
  raise Invalid(message, self.pos)
}

///|
fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

///|
fn is_name_start(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' || c > '\u{7f}'
}

///|
fn is_name_char(c : Char) -> Bool {
  is_name_start(c) || is_digit(c) || c == '-'
}

///|
fn Parser::skip_space(self : Parser) -> Unit {
  while self.peek() is Some(c) && (c == ' ' || c == '\t') {
    self.pos += 1
  }
}

///|
/// Parse a bare member name after `.` or `..`.
fn Parser::parse_name(self : Parser) -> String raise QueryError {
  let start = self.pos
  match self.peek() {
    Some(c) if is_name_start(c) => self.pos += 1
    _ => self.fail("expected a member name")
  }
  while self.peek() is Some(c) && is_name_char(c) {
    self.pos += 1
  }
  String::from_array(self.chars[start:self.pos])
}

///|
/// Parse a quoted string inside brackets; supports the usual backslash
/// escapes (`\'`, `\"`, `\\`, `\/`, `\n`, `\t`, `\r`, `\b`, `\f`).
fn Parser::parse_quoted(self : Parser) -> String raise QueryError {
  let quote = match self.bump() {
    Some(q) if q == '\'' || q == '"' => q
    _ => {
      self.fail("expected a quoted string")
      '\''
    }
  }
  let out : Array[Char] = []
  while true {
    match self.bump() {
      None => self.fail("unterminated string")
      Some(c) if c == quote => break
      Some('\\') =>
        match self.bump() {
          None => self.fail("unterminated escape")
          Some('n') => out.push('\n')
          Some('t') => out.push('\t')
          Some('r') => out.push('\r')
          Some('b') => out.push('\u{08}')
          Some('f') => out.push('\u{0c}')
          Some(other) => out.push(other)
        }
      Some(c) => out.push(c)
    }
  }
  String::from_array(out[:])
}

///|
/// Parse an optionally negative integer.
fn Parser::parse_int(self : Parser) -> Int32 raise QueryError {
  self.skip_space()
  let mut sign = 1
  if self.peek() == Some('-') {
    sign = -1
    self.pos += 1
  }
  let mut value = 0
  let mut any = false
  while self.peek() is Some(c) && is_digit(c) {
    value = value * 10 + (c.to_int() - '0'.to_int())
    any = true
    self.pos += 1
  }
  if !any {
    self.fail("expected an integer")
  }
  sign * value
}

///|
/// Parse a number literal (integer or decimal) for filter comparisons.
fn Parser::parse_number(self : Parser) -> Double raise QueryError {
  self.skip_space()
  let start = self.pos
  if self.peek() == Some('-') {
    self.pos += 1
  }
  let mut any = false
  while self.peek() is Some(c) && is_digit(c) {
    any = true
    self.pos += 1
  }
  if self.peek() == Some('.') {
    self.pos += 1
    while self.peek() is Some(c) && is_digit(c) {
      any = true
      self.pos += 1
    }
  }
  if !any {
    self.fail("expected a number")
  }
  let text = String::from_array(self.chars[start:self.pos])
  // Reuse the core JSON parser for exact number semantics.
  let parsed = @json.parse(text) catch { _ => @json.Json::null() }
  match parsed {
    @json.Json::Number(n, ..) => n
    _ => {
      self.fail("invalid number")
      0.0
    }
  }
}

///|
/// Parse `@` optionally followed by `.a.b` inside a filter.
fn Parser::parse_relative_path(self : Parser) -> Array[String] raise QueryError {
  self.skip_space()
  if self.bump() != Some('@') {
    self.fail("filter must start with @")
  }
  let path : Array[String] = []
  while self.peek() == Some('.') && self.peek_at(1) != Some('.') {
    self.pos += 1 // consume '.'
    if self.peek() == Some('*') {
      self.fail("wildcard is not supported inside filters")
    }
    path.push(self.parse_name())
  }
  path
}

///|
/// Parse the inside of `[?( ... )]`, after `?(` has been consumed.
fn Parser::parse_filter(self : Parser) -> FilterExpr raise QueryError {
  let path = self.parse_relative_path()
  self.skip_space()
  // Existence form: [?(@.a.b)]
  if self.peek() == Some(')') {
    self.pos += 1
    return Exists(path)
  }
  let op : CmpOp = match (self.peek(), self.peek_at(1)) {
    (Some('='), Some('=')) => {
      self.pos += 2
      Eq
    }
    (Some('!'), Some('=')) => {
      self.pos += 2
      Ne
    }
    (Some('<'), Some('=')) => {
      self.pos += 2
      Le
    }
    (Some('>'), Some('=')) => {
      self.pos += 2
      Ge
    }
    (Some('<'), _) => {
      self.pos += 1
      Lt
    }
    (Some('>'), _) => {
      self.pos += 1
      Gt
    }
    _ => {
      self.fail("expected a comparison operator")
      Eq
    }
  }
  self.skip_space()
  let literal : Literal = match self.peek() {
    Some(c) if c == '\'' || c == '"' => Str(self.parse_quoted())
    Some(c) if is_digit(c) || c == '-' => Num(self.parse_number())
    Some(_) => {
      // Bare word literals: true / false / null.
      let word = self.parse_name()
      match word {
        "true" => Bool(true)
        "false" => Bool(false)
        "null" => Null
        _ => {
          self.fail("expected a literal (string, number, true, false, null)")
          Null
        }
      }
    }
    None => {
      self.fail("expected a literal")
      Null
    }
  }
  self.skip_space()
  if self.bump() != Some(')') {
    self.fail("expected ) to close filter")
  }
  Compare(path, op, literal)
}

///|
/// Parse one bracket segment: `[...]`; `[` already consumed.
fn Parser::parse_bracket(self : Parser) -> Segment raise QueryError {
  self.skip_space()
  let segment : Segment = match self.peek() {
    Some('*') => {
      self.pos += 1
      Wildcard
    }
    Some('?') => {
      self.pos += 1
      if self.bump() != Some('(') {
        self.fail("expected ( after ? in filter")
      }
      Filter(self.parse_filter())
    }
    Some(c) if c == '\'' || c == '"' => Child(self.parse_quoted())
    _ => {
      // Index or slice: [n], [start:end], [start:end:step], [:end], ...
      let mut first : Int32? = None
      self.skip_space()
      if self.peek() != Some(':') {
        first = Some(self.parse_int())
      }
      self.skip_space()
      if self.peek() == Some(':') {
        self.pos += 1
        let mut second : Int32? = None
        let mut third : Int32? = None
        self.skip_space()
        if self.peek() != Some(':') && self.peek() != Some(']') {
          second = Some(self.parse_int())
        }
        self.skip_space()
        if self.peek() == Some(':') {
          self.pos += 1
          self.skip_space()
          if self.peek() != Some(']') {
            third = Some(self.parse_int())
          }
        }
        Slice(first, second, third)
      } else {
        match first {
          Some(n) => Index(n)
          None => {
            self.fail("expected an index, slice, name, * or filter")
            Wildcard
          }
        }
      }
    }
  }
  self.skip_space()
  if self.bump() != Some(']') {
    self.fail("expected ]")
  }
  segment
}

///|
/// Parse a JSONPath query in the supported subset.
///
/// Examples: `$`, `$.store.book[0].title`, `$..author`,
/// `$.store.book[?(@.price < 10)]`, `$.items[1:3]`.
///
/// Raises `QueryError` with the failing character offset on invalid input.
pub fn parse_query(text : String) -> Query raise QueryError {
  let chars : Array[Char] = []
  for c in text {
    chars.push(c)
  }
  let p : Parser = { chars, pos: 0, }
  p.skip_space()
  if p.bump() != Some('$') {
    p.fail("query must start with $")
  }
  let segments : Array[Segment] = []
  while true {
    match p.peek() {
      None => break
      Some('.') =>
        if p.peek_at(1) == Some('.') {
          p.pos += 2 // consume '..'
          if p.peek() == Some('*') {
            p.pos += 1
            segments.push(RecursiveWildcard)
          } else {
            segments.push(RecursiveChild(p.parse_name()))
          }
        } else {
          p.pos += 1 // consume '.'
          if p.peek() == Some('*') {
            p.pos += 1
            segments.push(Wildcard)
          } else {
            segments.push(Child(p.parse_name()))
          }
        }
      Some('[') => {
        p.pos += 1
        segments.push(p.parse_bracket())
      }
      Some(_) => p.fail("unexpected character")
    }
  }
  { segments, }
}
