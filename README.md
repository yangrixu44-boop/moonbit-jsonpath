# moonbit-jsonpath

A small JSONPath query library for [MoonBit](https://www.moonbitlang.com/):
parse a JSONPath query once, evaluate it against core `@json.Json` values
as many times as you like. Pure functions, no external dependencies.

## Supported syntax

| Syntax | Meaning |
|---|---|
| `$` | root document |
| `.name` | child member |
| `['name']` / `["name"]` | bracket child member (names with spaces/escapes) |
| `[n]` | array index; negative counts from the end (`[-1]` = last) |
| `.*` / `[*]` | wildcard: all members / elements |
| `..name` | recursive descent, then child member |
| `..*` | recursive descent, all descendants |
| `[start:end:step]` | array slice; any part optional, negatives allowed |
| `[?(@.isbn)]` | filter: elements where the relative path exists |
| `[?(@.price < 10)]` | filter: comparison `== != < <= > >=` against a string, number, `true`, `false` or `null` literal |

Not supported (deliberately, to keep the library small and predictable):
script expressions `[(...)]`, union selectors `['a','b']`, filter functions
such as `length()`, and wildcards inside filter paths.

## Install

Add the module to your `moon.mod` imports and import the package in
`moon.pkg`:

```
// moon.pkg
import {
  "yangrixu44-boop/jsonpath",
}
```

(Until the package is published on mooncakes.io, vendor this repository or
use a path dependency; the library itself has no dependencies beyond the
MoonBit core library.)

## Examples

### 1. One-shot query over JSON text

```moonbit
let titles = @jsonpath.query_string(
  "{\"store\":{\"book\":[{\"title\":\"Moby Dick\",\"price\":8.99}]}}",
  "$.store.book[*].title",
)
// titles == ["\"Moby Dick\""]
```

### 2. Parse once, evaluate many times

```moonbit
let query = @jsonpath.parse_query("$.store.book[?(@.price < 10)].title")
let cheap_titles = query.eval(document) // Array[@json.Json]
```

### 3. Recursive descent and first match

```moonbit
let authors = @jsonpath.query(document, "$..author")
let first_price = @jsonpath.query_first(document, "$..price") // @json.Json?
```

A runnable version of these examples lives in `cmd/main`:

```bash
moon run cmd/main
```

## API

| Function | Signature | Notes |
|---|---|---|
| `parse_query` | `(String) -> Query raise QueryError` | Parse query text; error carries message + character offset |
| `Query::eval` | `(Query, @json.Json) -> Array[@json.Json]` | Evaluate; never raises, empty array = no match |
| `Query::length` | `(Query) -> Int` | Number of segments (`$` alone = 0) |
| `query` | `(@json.Json, String) -> Array[@json.Json] raise QueryError` | Parse + evaluate in one call |
| `query_first` | `(@json.Json, String) -> @json.Json? raise QueryError` | First match or `None` |
| `query_string` | `(String, String) -> Array[String] raise` | Parse JSON text + query; matches stringified |

Public types: `Query`, `Segment`, `FilterExpr`, `CmpOp`, `Literal`,
`QueryError` (with the single constructor `Invalid(message, offset)`).

## Semantics

- Evaluation follows JSONPath nodelist semantics: a segment that does not
  apply to a value (for example `.title` on a number) contributes no
  results instead of raising.
- Results keep document order. Object member order follows the core `Map`
  iteration order.
- Filter comparisons between different kinds (for example a number against
  a string) are false, except `!=`, which is true. Ordering comparisons
  (`<`, `<=`, `>`, `>=`) on booleans and `null` are false.
- Slice step `0` selects nothing.

## Technical choices

- **Separate parser and evaluator** (`jsonpath.mbt` / `eval.mbt`): parsing
  validates syntax once and produces a typed `Segment` list, so evaluation
  is a simple fold over the nodelist with no string handling.
- **Core `@json.Json` as the value type**: no custom JSON model to convert
  to or from, and number parsing in filter literals reuses the core JSON
  parser for exact semantics.
- **Character-array parser**: the query is decoded to `Array[Char]` up
  front, which keeps indexing and error offsets simple and Unicode-safe
  for member names.
- **No dependencies**: only `moonbitlang/core/json` is imported.

## Development

```bash
moon check   # type-check
moon test    # run the test suite (10 tests: parsing, evaluation, filters,
             # slices, recursive descent, error cases)
moon run cmd/main
```

## License

MIT. See [LICENSE](LICENSE).
