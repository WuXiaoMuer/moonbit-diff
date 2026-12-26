# moonbit-diff

用 MoonBit 编写的行级 / 词级 diff 工具库与命令行工具，基于
[`moonbitlang/core/diff`](https://docs.moonbitlang.com/en/latest/core/diff.html)。

## 特性

- 行级 unified diff，上下文行数可配置
- Myers（默认）与 Patience 两种算法
- 替换行对的词级高亮（终端 ANSI 配色或纯文本标记）
- 结构化 JSON 输出，便于编辑器与 UI 使用
- 小型 CLI：git 风格配色、diffstat、仅退出码模式

## 命令行

```text
moonbit-diff [选项] <旧文件> <新文件>
```

在项目根目录构建并运行：

```bash
moon build --release
moon run cmd/main -- old.txt new.txt
```

| 选项 | 说明 |
| --- | --- |
| `-U, --context <n>` | 每个改动前后的上下文行数（默认 `3`） |
| `-o, --output <file>` | 把结果写入文件而不是标准输出 |
| `-q, --check` | 只返回退出码，不打印差异 |
| `-w, --ignore-whitespace` | 忽略空白差异 |
| `--color` | 始终使用 ANSI 配色 |
| `--json` | 输出结构化 JSON |
| `--stat` | 只输出变更统计 |
| `--word-diff` | 用 `[-删除-]` / `{+新增+}` 标记展示词级变化 |
| `--patience` | 使用 patience 算法 |
| `--algorithm <name>` | 选择算法：`myers`（默认）或 `patience` |
| `-h, --help` | 显示帮助 |
| `-v, --version` | 显示版本 |

退出码：文件相同为 `0`，有差异为 `1`，出错为 `2`，可直接用于脚本和钩子。

```text
$ moonbit-diff old.txt new.txt
@@ -1,3 +1,3 @@
 a
-b
+x
 c

$ moonbit-diff --stat old.txt new.txt
1 insertions(+), 1 deletions(-), 1 hunks

$ moonbit-diff --word-diff old.txt new.txt
@@ -1,3 +1,3 @@
 a
[-b-]{+x+}
 c
```

使用 `--color` 时，删除行为红色，插入行为绿色，hunk 头为青色，
替换行对中真正变化的词会加粗显示。

## 库

```moonbit
///|
test "quick start" {
  let old = "a\nb\nc\n"
  let new = "a\nx\nc\n"
  assert_eq(
    @moonbit-diff.diff_lines(old, new),
    (
      #|@@ -1,3 +1,3 @@
      #| a
      #|-b
      #|+x
      #| c
      #|
    ),
  )
}
```

主要 API：

| 函数 | 说明 |
| --- | --- |
| `diff_lines(old, new, context?, algorithm?, ignore_whitespace?)` | 行级 unified diff |
| `diff_lines_color(...)` | 带 ANSI 配色与词级高亮的 unified diff |
| `diff_lines_word(...)` | 纯文本词级 diff（`[-删除-]` / `{+新增+}`） |
| `diff_json(old, new, context?, algorithm?, ignore_whitespace?)` | 结构化 JSON 输出 |
| `diff_stats(old, new, ignore_whitespace?)` | 返回 `(insertions, deletions)` |
| `diff_hunk_count(old, new, context?, algorithm?, ignore_whitespace?)` | hunk 数量 |
| `word_edits(old_line, new_line)` | 单行词级编辑列表 |
| `word_diff_text(old_line, new_line)` | 单行词级 diff 文本 |
| `highlight_lines(old_line, new_line)` | 单行词级 ANSI 高亮 |
| `tokenize(line)` | 分词（单词、空白、标点、CJK 单字） |
| `normalize_whitespace(line)` | 折叠空白并去首尾 |
| `split_lines(text)` | 按行切分（规范化 CRLF、去掉末尾换行） |

## 工作原理

- **行切分**：CRLF 规范化为 LF；文本末尾的换行不会额外产生一个空行。
- **差异算法**：编辑脚本来自 `@diff.Diff`，默认 Myers，可用
  `algorithm=@diff.DiffAlgorithm::Patience` 或 `--patience` 切换。
- **词级比较**：ASCII 标识符字符（`A-Za-z0-9_`）组成单词，连续空白保持为
  一个 token，CJK 字符逐字成为一个 token，其余字符各自成为一个 token；
  中文无需词典即可获得字符级粒度。
- **空白忽略**：`-w` 会先把每行空白折叠为单个空格并去首尾，再进行比较。
- **配色**：纯 ANSI 转义序列，不做终端探测，由 `--color` 显式开启。

## 测试

```bash
moon check --deny-warn
moon test
moon test --target all
```

## 许可证

Apache-2.0，见 [LICENSE](LICENSE)。
