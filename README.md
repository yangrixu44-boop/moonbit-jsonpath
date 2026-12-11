# moonbit-jsonpath

一个用 [MoonBit](https://www.moonbitlang.com/) 写的小型 JSONPath 查询库：
把一条 JSONPath 查询解析一次，之后可以反复对核心库的 `@json.Json` 值求值。
纯函数实现，无外部依赖。

## 支持的语法

| 语法 | 含义 |
|---|---|
| `$` | 根文档 |
| `.name` | 子成员 |
| `['name']` / `["name"]` | 方括号子成员（成员名可带空格、可转义） |
| `[n]` | 数组下标；负数从末尾数起（`[-1]` 表示最后一个） |
| `.*` / `[*]` | 通配：全部成员 / 全部元素 |
| `..name` | 递归下降，再取子成员 |
| `..*` | 递归下降，全部后代节点 |
| `[start:end:step]` | 数组切片；三部分都可省略，可用负数 |
| `[?(@.isbn)]` | 过滤：保留相对路径存在的元素 |
| `[?(@.price < 10)]` | 过滤：用 `== != < <= > >=` 与字符串、数字、`true`、`false` 或 `null` 字面量比较 |

有意不支持（为了让库小而可预期）：脚本表达式 `[(...)]`、并集选择器
`['a','b']`、`length()` 这类过滤函数、过滤路径里的通配符。

## 安装

在 `moon.mod` 中加入本模块，并在 `moon.pkg` 中导入包：

```
// moon.pkg
import {
  "yangrixu44-boop/jsonpath",
}
```

（在本包发布到 mooncakes.io 之前，请把本仓库 vendoring 进项目，或使用路径
依赖；库本身除 MoonBit 核心库外没有任何依赖。）

## 示例

### 1. 对 JSON 文本一次查询

```moonbit
let titles = @jsonpath.query_string(
  "{\"store\":{\"book\":[{\"title\":\"Moby Dick\",\"price\":8.99}]}}",
  "$.store.book[*].title",
)
// titles == ["\"Moby Dick\""]
```

### 2. 解析一次，多次求值

```moonbit
let query = @jsonpath.parse_query("$.store.book[?(@.price < 10)].title")
let cheap_titles = query.eval(document) // Array[@json.Json]
```

### 3. 递归下降与第一个匹配

```moonbit
let authors = @jsonpath.query(document, "$..author")
let first_price = @jsonpath.query_first(document, "$..price") // @json.Json?
```

这些示例的可运行版本在 `cmd/main`：

```bash
moon run cmd/main
```

## API

| 函数 | 签名 | 说明 |
|---|---|---|
| `parse_query` | `(String) -> Query raise QueryError` | 解析查询文本；错误带消息和字符偏移 |
| `Query::eval` | `(Query, @json.Json) -> Array[@json.Json]` | 求值；永不抛错，空数组表示无匹配 |
| `Query::length` | `(Query) -> Int` | 段数（只有 `$` 时为 0） |
| `query` | `(@json.Json, String) -> Array[@json.Json] raise QueryError` | 一次调用完成解析 + 求值 |
| `query_first` | `(@json.Json, String) -> @json.Json? raise QueryError` | 第一个匹配，没有则为 `None` |
| `query_string` | `(String, String) -> Array[String] raise` | 解析 JSON 文本 + 查询；匹配结果转成字符串 |

公开类型：`Query`、`Segment`、`FilterExpr`、`CmpOp`、`Literal`、
`QueryError`（只有一个构造器 `Invalid(message, offset)`）。

## 语义说明

- 求值遵循 JSONPath 的节点列表（nodelist）语义：某一段不适用于某个值时
  （例如对数字取 `.title`），只是不产生结果，不抛错。
- 结果保持文档顺序。对象成员的顺序遵循核心库 `Map` 的迭代顺序。
- 不同种类之间的过滤比较（例如数字和字符串比）结果为假，只有 `!=` 为真。
  对布尔值和 `null` 做大小比较（`<`、`<=`、`>`、`>=`）结果为假。
- 切片步长为 `0` 时不选任何元素。

## 技术选择

- **解析器与求值器分离**（`jsonpath.mbt` / `eval.mbt`）：解析阶段一次性校验
  语法，生成类型化的 `Segment` 列表，求值就是对节点列表做简单折叠，
  不再处理字符串。
- **直接用核心库 `@json.Json` 作为值类型**：不需要自建 JSON 模型来回转换；
  过滤字面量里的数字解析复用核心库 JSON 解析器，语义精确一致。
- **字符数组解析器**：查询先解码成 `Array[Char]`，下标和错误偏移处理简单，
  成员名对 Unicode 安全。
- **零依赖**：只导入 `moonbitlang/core/json`。

## 开发

```bash
moon check   # 类型检查
moon test    # 跑测试（10 个：解析、求值、过滤、切片、递归下降、错误用例）
moon run cmd/main
```

## 许可证

MIT，见 [LICENSE](LICENSE)。
