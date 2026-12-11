///|
/// Evaluation of parsed JSONPath queries over core `@json.Json` values.
/// Evaluation never raises: segments that do not apply to a value
/// contribute no results, matching JSONPath nodelist semantics.

///|
/// All direct children of a value: object members or array elements.
/// Scalars have no children.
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
/// The value itself plus every descendant, in document (pre-order) order.
fn self_and_descendants(value : @json.Json, out : Array[@json.Json]) -> Unit {
  out.push(value)
  for child in children(value) {
    self_and_descendants(child, out)
  }
}

///|
/// Look up a relative filter path (`@.a.b`) inside a candidate value.
/// Returns `None` when any step is missing or not an object.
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
/// Three-way comparison of a JSON value against a filter literal.
/// Returns `None` when the two are not comparable (different kinds,
/// or ordering applied to booleans/null); equality of different kinds
/// is handled by the caller.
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
/// Does a candidate element satisfy a filter expression?
fn matches_filter(value : @json.Json, expr : FilterExpr) -> Bool {
  match expr {
    Exists(path) => lookup_path(value, path) is Some(_)
    Compare(path, op, literal) =>
      match lookup_path(value, path) {
        None => false
        Some(found) =>
          match compare_literal(found, literal) {
            None =>
              // Different kinds: only `!=` holds.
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
/// Normalise a slice bound against an array length.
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
/// Apply one segment to a nodelist, producing the next nodelist.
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
        // Skip the node itself; `..*` selects descendants only.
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
              // Negative step walks backwards; bounds clamp to the array.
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
            // step == 0 selects nothing (avoids an infinite loop).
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
/// Evaluate a parsed query against a document, returning the nodelist
/// of matched values in document order (possibly empty).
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
/// Parse and evaluate a query in one call.
pub fn query(
  document : @json.Json,
  path : String,
) -> Array[@json.Json] raise QueryError {
  parse_query(path).eval(document)
}

///|
/// First match of a query, or `None` when the nodelist is empty.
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
/// Convenience: parse a JSON document and a query, returning each match
/// stringified. Raises on invalid JSON or an invalid query.
pub fn query_string(
  document_text : String,
  path : String,
) -> Array[String] raise {
  let document = @json.parse(document_text)
  query(document, path).map(fn(v) { v.stringify() })
}
