///|
/// Tests for moonbit-jsonpath. The bookstore document is the classic
/// JSONPath example shape, written out here as a test fixture.

///|
let bookstore : String =
  #|{
  #|  "store": {
  #|    "book": [
  #|      {"category": "reference", "author": "Nigel Rees",
  #|       "title": "Sayings of the Century", "price": 8.95},
  #|      {"category": "fiction", "author": "Evelyn Waugh",
  #|       "title": "Sword of Honour", "price": 12.99},
  #|      {"category": "fiction", "author": "Herman Melville",
  #|       "title": "Moby Dick", "isbn": "0-553-21311-3", "price": 8.99},
  #|      {"category": "fiction", "author": "J. R. R. Tolkien",
  #|       "title": "The Lord of the Rings", "isbn": "0-395-19395-8",
  #|       "price": 22.99}
  #|    ],
  #|    "bicycle": {"color": "red", "price": 399}
  #|  },
  #|  "expensive": 10
  #|}

///|
fn run(path : String) -> String raise {
  @jsonpath.query_string(bookstore, path).join(",")
}

///|
test "root and child access" {
  inspect(run("$.expensive"), content="10")
  inspect(run("$.store.bicycle.color"), content="\"red\"")
  inspect(run("$['store']['bicycle']['price']"), content="399")
  inspect(run("$.store.missing"), content="")
  inspect(@jsonpath.parse_query("$").length(), content="0")
  inspect(@jsonpath.parse_query("$.a.b[0]").length(), content="3")
}

///|
test "index, negative index, wildcard" {
  inspect(run("$.store.book[0].title"), content="\"Sayings of the Century\"")
  inspect(run("$.store.book[-1].title"), content="\"The Lord of the Rings\"")
  inspect(run("$.store.book[99]"), content="")
  inspect(
    run("$.store.book[*].author"),
    content="\"Nigel Rees\",\"Evelyn Waugh\",\"Herman Melville\",\"J. R. R. Tolkien\"",
  )
  inspect(run("$.store.*.price"), content="399")
}

///|
test "recursive descent" {
  inspect(
    run("$..author"),
    content="\"Nigel Rees\",\"Evelyn Waugh\",\"Herman Melville\",\"J. R. R. Tolkien\"",
  )
  inspect(run("$..price"), content="8.95,12.99,8.99,22.99,399")
  inspect(run("$.store..color"), content="\"red\"")
}

///|
test "slices" {
  inspect(
    run("$.store.book[0:2].title"),
    content="\"Sayings of the Century\",\"Sword of Honour\"",
  )
  inspect(
    run("$.store.book[:2].title"),
    content="\"Sayings of the Century\",\"Sword of Honour\"",
  )
  inspect(
    run("$.store.book[2:].title"),
    content="\"Moby Dick\",\"The Lord of the Rings\"",
  )
  inspect(
    run("$.store.book[-2:].title"),
    content="\"Moby Dick\",\"The Lord of the Rings\"",
  )
  inspect(
    run("$.store.book[::2].title"),
    content="\"Sayings of the Century\",\"Moby Dick\"",
  )
  inspect(
    run("$.store.book[3:0:-1].title"),
    content="\"The Lord of the Rings\",\"Moby Dick\",\"Sword of Honour\"",
  )
  inspect(run("$.store.book[::0]"), content="")
}

///|
test "filters: existence and comparison" {
  inspect(
    run("$.store.book[?(@.isbn)].title"),
    content="\"Moby Dick\",\"The Lord of the Rings\"",
  )
  inspect(
    run("$.store.book[?(@.price < 10)].title"),
    content="\"Sayings of the Century\",\"Moby Dick\"",
  )
  inspect(
    run("$.store.book[?(@.price >= 12.99)].title"),
    content="\"Sword of Honour\",\"The Lord of the Rings\"",
  )
  inspect(
    run("$.store.book[?(@.category == 'fiction')].title"),
    content="\"Sword of Honour\",\"Moby Dick\",\"The Lord of the Rings\"",
  )
  inspect(
    run("$.store.book[?(@.category != 'fiction')].title"),
    content="\"Sayings of the Century\"",
  )
  inspect(run("$.store.book[?(@.price == 'cheap')]"), content="")
}

///|
test "filter over scalars and nested paths" {
  inspect(
    @jsonpath.query_string("[1, 5, 3, 9]", "$[?(@ > 4)]").join(","),
    content="5,9",
  )
  inspect(
    @jsonpath.query_string(
      "{\"items\":[{\"a\":{\"b\":1}},{\"a\":{\"b\":2}}]}", "$.items[?(@.a.b == 2)]",
    ).join(","),
    content="{\"a\":{\"b\":2}}",
  )
  inspect(
    @jsonpath.query_string(
      "[{\"ok\":true},{\"ok\":false}]", "$[?(@.ok == true)]",
    ).join(","),
    content="{\"ok\":true}",
  )
  inspect(
    @jsonpath.query_string("[{\"v\":null},{\"v\":1}]", "$[?(@.v == null)]").join(
      ",",
    ),
    content="{\"v\":null}",
  )
}

///|
test "quoted names with escapes and spaces" {
  let doc = "{\"a b\": {\"it's\": 42}}"
  inspect(
    @jsonpath.query_string(doc, "$['a b'][\"it's\"]").join(","),
    content="42",
  )
  inspect(
    @jsonpath.query_string(doc, "$[\"a b\"]['it\\'s']").join(","),
    content="42",
  )
}

///|
test "query_first and parse-once evaluate-many" {
  let doc = @json.parse(bookstore)
  let q = @jsonpath.parse_query("$.store.book[?(@.price < 10)].title")
  inspect(q.eval(doc).length(), content="2")
  match @jsonpath.query_first(doc, "$.expensive") {
    Some(v) => inspect(v.stringify(), content="10")
    None => inspect("none", content="some")
  }
  match @jsonpath.query_first(doc, "$.nope") {
    Some(_) => inspect("some", content="none")
    None => inspect("none", content="none")
  }
}

///|
test "invalid queries raise QueryError" {
  let bad = [
    "", "store.book", "$.", "$..", "$[", "$[abc]", "$.store[?(@.price <> 10)]", "$.store[?(@.price < )]",
    "$.store.book[1:2:3:4]", "$['unterminated]",
  ]
  for path in bad {
    let outcome = try @jsonpath.parse_query(path) catch {
      _ => "error"
    } noraise {
      _ => "ok"
    }
    inspect(outcome, content="error")
  }
}

///|
test "segments that do not apply yield empty nodelist" {
  inspect(run("$.expensive.title"), content="")
  inspect(run("$.store.book.title"), content="")
  inspect(run("$.store.bicycle[0]"), content="")
  inspect(@jsonpath.query_string("42", "$..*").join(","), content="")
  inspect(@jsonpath.query_string("{\"a\":1}", "$..*").join(","), content="1")
}
