///|
/// moonbit-jsonpath：一个用 MoonBit 写的小型 JSONPath 查询库。
///
/// 支持的子集（参考 RFC 9535，有意保持实用）：
/// - `$`                 根文档
/// - `.name`             子成员
/// - `['name']` / `["name"]` bracket 子成员
/// - `[n]`               数组下标（负数从末尾数起）
/// - `.*` / `[*]`        通配：全部成员 / 全部元素
/// - `..name`            recursive descent, then 子成员
/// - `..*`               递归下降，全部后代
/// - `[start:end:step]`  数组切片（三部分都可省略，可用负数）
/// - `[?(@.price < 10)]` 对数组元素 / 对象成员的过滤：
///   存在性 `@.a.b`，以及与字符串、数字、`true`、`false` 或 `null`
///   字面量的比较 `== != < <= > >=`。
///
/// 设计选择：
/// - 纯函数，无外部依赖；值用核心库 `@json.Json`。
/// - 解析与求值分离：解析一次，多次求值。
/// - 求值永不抛错：不适用于某个值的段
///   只是不产生结果（标准 JSONPath 节点列表语义）。
/// - 结果保持文档顺序。对象成员顺序遵循核心库
///   `Map` 的迭代顺序。

///|
/// 已解析 JSONPath 查询的一步（一段）。
#derive(Eq, Debug)
pub(all) enum Segment {
  /// `.name` or `['name']`
  Child(String)
  /// `[n]`，负数从数组末尾数起。
  Index(Int32)
  /// `.*` or `[*]`
  Wildcard
  /// `..name`
  RecursiveChild(String)
  /// `..*`
  RecursiveWildcard
  /// `[start:end:step]`，三部分都可省略。
  Slice(Int32?, Int32?, Int32?)
  /// `[?(...)]`
  Filter(FilterExpr)
}

///|
/// 过滤比较右侧的字面量。
#derive(Eq, Debug)
pub(all) enum Literal {
  Str(String)
  Num(Double)
  Bool(Bool)
  Null
}

///|
/// 过滤中可用的比较运算符。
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
/// 过滤表达式：`@.a.b` 存在性，或 `@.a.b <op> 字面量`。
/// 路径相对于候选元素；空路径就是 `@`
/// 本身（例如对数字数组用 `[?(@ > 3)]`）。
#derive(Eq, Debug)
pub(all) enum FilterExpr {
  Exists(Array[String])
  Compare(Array[String], CmpOp, Literal)
}

///|
/// 已解析的 JSONPath 查询：作用于 `$` 的有序段列表。
#derive(Debug)
pub struct Query {
  segments : Array[Segment]
}

///|
/// 查询文本在支持子集内不合法时由 `parse_query` 抛出。
/// 带可读消息和解析失败处的字符偏移。
/// （见上一行）
#derive(Debug)
pub suberror QueryError {
  Invalid(String, Int32)
}

///|
/// 已解析查询的段数（只有 `$` 时为零）。
pub fn Query::length(self : Query) -> Int32 {
  self.segments.length()
}

// ---------------------------------------------------------------------------
// 解析器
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
/// 解析 `.` 或 `..` 后面的裸成员名。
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
/// 解析方括号内的引号字符串；支持常见的反斜杠
/// 转义（`\'`、`\"`、`\\`、`\/`、`\n`、`\t`、`\r`、`\b`、`\f`）。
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
/// 解析可带负号的整数。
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
/// 解析过滤比较用的数字字面量（整数或小数）。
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
  // 复用核心库 JSON 解析器，保证数字语义精确。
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
/// 解析过滤内部的 `@`，后面可跟 `.a.b`。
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
/// 解析 `[?( ... )]` 的内部，此时 `?(` 已消费。
fn Parser::parse_filter(self : Parser) -> FilterExpr raise QueryError {
  let path = self.parse_relative_path()
  self.skip_space()
  // 存在性形式：[?(@.a.b)]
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
      // 裸词字面量：true / false / null。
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
/// 解析一个方括号段 `[...]`；`[` 已消费。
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
      // 下标或切片：[n]、[start:end]、[start:end:step]、[:end] 等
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
/// 解析支持子集内的 JSONPath 查询。
///
/// 示例：`$`、`$.store.book[0].title`、`$..author`、
/// `$.store.book[?(@.price < 10)]`, `$.items[1:3]`.
///
/// 输入不合法时抛出 `QueryError`，带失败处的字符偏移。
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
