///|
/// Runnable example: query a small bookstore document three ways.
/// Run from the project root with `moon run cmd/main`.
fn main {
  let doc =
    #|{"store":{"book":[
    #|  {"title":"Sayings of the Century","author":"Nigel Rees","price":8.95},
    #|  {"title":"Moby Dick","author":"Herman Melville","price":8.99},
    #|  {"title":"The Lord of the Rings","author":"J. R. R. Tolkien","price":22.99}
    #|],"bicycle":{"color":"red","price":399}}}
  let queries = [
    "$.store.book[*].author", "$..price", "$.store.book[?(@.price < 10)].title",
  ]
  for path in queries {
    println(path)
    let results = @jsonpath.query_string(doc, path) catch { _ => [] }
    for result in results {
      println("  " + result)
    }
  }
}
