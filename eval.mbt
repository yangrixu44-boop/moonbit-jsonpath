///|
/// 对核心库 `@json.Json` 值求值已解析的 JSONPath 查询。
/// 求值永不抛错：不适用于某个值的段
/// 不产生结果，符合 JSONPath 节点列表语义。

///|
/// 一个值的全部直接子节点：对象成员或数组元素。
/// 标量没有子节点。
fn children(value : @json.Json) -> Array[@json.Json] {
  match value {
    @json.Json::Array(items) => items.copy()
    @json.Json::Object(fields) => {
      let out : Array[@json.Json] = []
      for _k, v in fields {
        out.push(v)
      }
      out
    }
    _ => []
  }
}

///|
/// 值本身加上全部后代，按文档（前序）顺序。
fn self_and_descendants(value : @json.Json, out : Array[@json.Json]) -> Unit {
  out.push(value)
  for child in children(value) {
    self_and_descendants(child, out)
  }
}

///|
/// 在候选值内部查找相对过滤路径（`@.a.b`）。
/// 任一步缺失或不是对象时返回 `None`。
fn lookup_path(value : @json.Json, path : Array[String]) -> @json.Json? {
  let mut current = value
  for name in path {
    match current {
      @json.Json::Object(fields) =>
        match fields.get(name) {
          Some(next) => current = next
          None => return None
        }
      _ => return None
    }
  }
  Some(current)
}

///|
/// JSON 值与过滤字面量的三路比较。
/// 两者不可比时返回 `None`（种类不同，
/// 或对布尔/null 做大小比较）；不同种类的相等判断
/// 由调用方处理。
fn compare_literal(value : @json.Json, literal : Literal) -> Int32? {
  match (value, literal) {
    (@json.Json::Number(n, ..), Num(m)) =>
      if n < m {
        Some(-1)
      } else if n > m {
        Some(1)
      } else {
        Some(0)
      }
    (@json.Json::String(s), Str(t)) =>
      if s < t {
        Some(-1)
      } else if s > t {
        Some(1)
      } else {
        Some(0)
      }
    (@json.Json::True, Bool(true)) => Some(0)
    (@json.Json::False, Bool(false)) => Some(0)
    (@json.Json::True, Bool(false)) => Some(1)
    (@json.Json::False, Bool(true)) => Some(-1)
    (@json.Json::Null, Null) => Some(0)
    _ => None
  }
}

///|
/// 候选元素是否满足过滤表达式？
fn matches_filter(value : @json.Json, expr : FilterExpr) -> Bool {
  match expr {
    Exists(path) => lookup_path(value, path) is Some(_)
    Compare(path, op, literal) =>
      match lookup_path(value, path) {
        None => false
        Some(found) =>
          match compare_literal(found, literal) {
            None =>
              // 种类不同：只有 `!=` 成立。
              op is Ne
            Some(cmp) =>
              match op {
                Eq => cmp == 0
                Ne => cmp != 0
                Lt => cmp < 0
                Le => cmp <= 0
                Gt => cmp > 0
                Ge => cmp >= 0
              }
          }
      }
  }
}

///|
/// 按数组长度规范化切片边界。
fn slice_bound(bound : Int32?, length : Int32, default : Int32) -> Int32 {
  match bound {
    None => default
    Some(n) if n < 0 => {
      let v = length + n
      if v < 0 {
        0
      } else {
        v
      }
    }
    Some(n) => if n > length { length } else { n }
  }
}

///|
/// 把一段作用到节点列表上，生成下一个节点列表。
fn apply_segment(
  nodes : Array[@json.Json],
  segment : Segment,
) -> Array[@json.Json] {
  let out : Array[@json.Json] = []
  for node in nodes {
    match segment {
      Child(name) =>
        match node {
          @json.Json::Object(fields) =>
            match fields.get(name) {
              Some(v) => out.push(v)
              None => ()
            }
          _ => ()
        }
      Index(n) =>
        match node {
          @json.Json::Array(items) => {
            let i = if n < 0 { items.length() + n } else { n }
            if i >= 0 && i < items.length() {
              out.push(items[i])
            }
          }
          _ => ()
        }
      Wildcard =>
        for child in children(node) {
          out.push(child)
        }
      RecursiveChild(name) => {
        let all : Array[@json.Json] = []
        self_and_descendants(node, all)
        for candidate in all {
          match candidate {
            @json.Json::Object(fields) =>
              match fields.get(name) {
                Some(v) => out.push(v)
                None => ()
              }
            _ => ()
          }
        }
      }
      RecursiveWildcard => {
        let all : Array[@json.Json] = []
        self_and_descendants(node, all)
        // 跳过节点本身；`..*` 只选后代。
        for i = 1; i < all.length(); i = i + 1 {
          out.push(all[i])
        }
      }
      Slice(start, end, step) =>
        match node {
          @json.Json::Array(items) => {
            let length = items.length()
            let stride = step.unwrap_or(1)
            if stride > 0 {
              let from = slice_bound(start, length, 0)
              let to = slice_bound(end, length, length)
              let mut i = from
              while i < to {
                out.push(items[i])
                i += stride
              }
            } else if stride < 0 {
              // 负步长向后走；边界钳制在数组范围内。
              let from = match start {
                None => length - 1
                Some(n) if n < 0 => length + n
                Some(n) => if n >= length { length - 1 } else { n }
              }
              let to = match end {
                None => -1
                Some(n) if n < 0 => length + n
                Some(n) => n
              }
              let mut i = from
              while i > to && i >= 0 {
                if i < length {
                  out.push(items[i])
                }
                i += stride
              }
            }
            // 步长为 0 时不选任何元素（避免死循环）。
          }
          _ => ()
        }
      Filter(expr) =>
        for child in children(node) {
          if matches_filter(child, expr) {
            out.push(child)
          }
        }
    }
  }
  out
}

///|
/// 对文档求值已解析的查询，返回匹配值的节点列表，
/// 按文档顺序排列（可能为空）。
pub fn Query::eval(self : Query, document : @json.Json) -> Array[@json.Json] {
  let mut nodes : Array[@json.Json] = [document]
  for segment in self.segments {
    nodes = apply_segment(nodes, segment)
    if nodes.is_empty() {
      break
    }
  }
  nodes
}

///|
/// 一次调用完成解析和求值。
pub fn query(
  document : @json.Json,
  path : String,
) -> Array[@json.Json] raise QueryError {
  parse_query(path).eval(document)
}

///|
/// 查询的第一个匹配，节点列表为空时为 `None`。
pub fn query_first(
  document : @json.Json,
  path : String,
) -> @json.Json? raise QueryError {
  let results = query(document, path)
  if results.is_empty() {
    None
  } else {
    Some(results[0])
  }
}

///|
/// 便捷函数：解析 JSON 文档和查询，把每个匹配
/// 转成字符串返回。JSON 或查询不合法时抛错。
pub fn query_string(
  document_text : String,
  path : String,
) -> Array[String] raise {
  let document = @json.parse(document_text)
  query(document, path).map(fn(v) { v.stringify() })
}
