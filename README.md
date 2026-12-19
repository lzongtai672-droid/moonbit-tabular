# moonbit-tabular

**Pure MoonBit RFC-4180 CSV/TSV Parser & Serializer, GFM Markdown Table Renderer, and Numerical Statistics Engine**  
**纯 MoonBit 实现的 RFC-4180 标准 CSV/TSV 解析序列化、GFM Markdown 表格渲染与数值统计分析基础库**

[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](./LICENSE)
[![Language](https://img.shields.io/badge/Language-MoonBit_2026-6e40c9.svg)](https://www.moonbitlang.com)
[![Targets](https://img.shields.io/badge/Targets-wasm--gc_%7C_js_%7C_native-success.svg)](https://mooncakes.io)

---

## English Documentation

### Overview

`moonbit-tabular` is a zero-dependency foundational library written in pure MoonBit for structured text tables and numerical column summarization. Because it relies solely on MoonBit's built-in core primitives (`String`, `Char`, `StringBuilder`, `Array`, `Double`), it compiles cleanly to **Wasm-GC**, **Wasm**, **JavaScript**, and **Native** targets with identical deterministic behavior.

### Core Capabilities

1. **RFC-4180 State-Machine CSV & TSV Engine (`src/csv.mbt`)**
   - Deterministic 4-state lexical automaton (`FieldStart`, `Unquoted`, `InQuotes`, `AfterQuote`).
   - Full support for quoted fields, doubled quote escapes (`""`), embedded multi-line cells (`\n` and `\r\n`), custom delimiters (`;`, `|`, `\t`), whitespace trimming (preserving spaces inside quotes), and blank-line filtering.
   - Checked `suberror CsvError` diagnostics reporting exact 1-based `(line, column)` coordinates on malformed inputs.
   - Rectangular `Table` abstraction with header validation, row filtering (`filter_rows`), column projection (`select_columns`), and roundtrip serialization (`to_csv`).

2. **GitHub Flavored Markdown (GFM) Table Renderer (`src/markdown_table.mbt`)**
   - Per-column `Alignment::Left` (`:---`), `Alignment::Center` (`:---:`), and `Alignment::Right` (`---:`) formatting.
   - Automatic monospace column-width computation and visual pipe alignment (`pretty_pad = true`) or compact wire output (`pretty_pad = false`).
   - Safe cell sanitization escaping embedded `|` pipes as `\|` and converting multi-line breaks to `<br>`.
   - One-call `csv_to_markdown` conversion pipeline.

3. **Numerical Parsing & Statistical Summary Engine (`src/stats.mbt`)**
   - Pure MoonBit IEEE-754 decimal and scientific-notation parser (`parse_number`) supporting signs, leading/trailing decimals (`.5`, `5.`), and exponents (`1.5e-3`, `-2.5E+4`).
   - Non-mutating `median`, `mean`, `sum`, `min_value`, `max_value`, and R-7 linear-interpolation `percentile` (`p25`, `p75`, `iqr`).
   - Numerically stable **Welford online algorithm** for population and unbiased sample `variance` and `std_dev`.
   - Automatic missing-value handling (`""`, `"NA"`, `"N/A"`, `"null"`, `"NaN"`, `"-"`) in `summarize_column` and one-call `Table::describe_markdown` statistical report generation.

### Quick Start

```moonbit
///|
fn example_pipeline() -> String raise {
  let raw_csv =
    "service,latency_ms,qps\n" +
    "gateway,10,100\n" +
    "auth,20,NA\n" +
    "search,30,300\n" +
    "cache,,200"

  let table = @tabular.Table::from_csv(raw_csv)

  // Generate a GFM Markdown statistical summary report in one call:
  table.describe_markdown(["latency_ms", "qps"], decimals=2)
}
```

Output:

```markdown
| Column     | Count | Missing |   Mean | StdDev |    Min | Median |    Max |
| :--------- | ----: | ------: | -----: | -----: | -----: | -----: | -----: |
| latency_ms |     3 |       1 |  20.00 |   8.16 |  10.00 |  20.00 |  30.00 |
| qps        |     3 |       1 | 200.00 |  81.65 | 100.00 | 200.00 | 300.00 |
```

### Build & Test

```bash
# Format & auto-upgrade manifests if using MoonBit 2026+ CLI (`moon.mod` DSL)
moon fmt

# Type-check and run all 18 MoonBit unit tests
moon check
moon test

# Optional: Run the 24-case Node 24 state-machine cross-verification suite
node verify_logic.mjs
```

---

## 中文文档

### 项目简介

`moonbit-tabular` 是一个零外部依赖的纯 **MoonBit** 原创开源基础库，专为结构化表格文本处理与数值列统计汇总设计。全库仅使用 MoonBit 标准内置原语实现，可在 **Wasm-GC**、**Wasm**、**JavaScript** 与 **Native** 全编译后端保持 100% 一致的确定性行为，适用于 CLI 数据工具、边缘 Serverless 数据清洗、Markdown 报表生成及轻量级 DataFrame 场景。

### 核心特性

1. **RFC-4180 标准 CSV / TSV 有限状态机解析与序列化（`src/csv.mbt`）**
   - 基于 4 状态确定性词法自动机（`FieldStart` / `Unquoted` / `InQuotes` / `AfterQuote`），精准处理双引号包裹、连续双引号转义（`""` -> `"`）、跨行单元格内嵌 `\n` / `\r\n`、自定义分隔符（`;`、`|`、`\t`）、未加引号字段空白裁剪及空行跳过。
   - 原生 `suberror CsvError` 受检错误类型：针对未闭合引号、非法内嵌引号、闭合引号后多余字符等违规输入精准定位 1-based `(行号, 列号)`。
   - 内置 `Table` 二维关系表结构：支持表头校验、按列名/列索引投影提取（`column` / `select_columns`）、按行谓词过滤（`filter_rows`）与无损双向序列化（`to_csv`）。

2. **GFM (GitHub Flavored Markdown) 表格渲染器（`src/markdown_table.mbt`）**
   - 支持按列独立配置左对齐（`:---`）、居中对齐（`:---:`）与右对齐（`---:`）。
   - 自动计算 Unicode 字符宽度并填充等宽空格（`pretty_pad = true`），使源码态与渲染态竖线 `|` 严格对齐；同时支持紧凑模式（`pretty_pad = false`）。
   - 自动将单元格内的管道符 `|` 安全转义为 `\|`，并将多行换行符转换为 `<br>`，防止破坏 Markdown 表格结构。
   - 提供 `csv_to_markdown` 一键将原始 CSV/TSV 文本渲染为 GFM 表格。

3. **高精度数值解析与描述性统计引擎（`src/stats.mbt`）**
   - 纯 MoonBit 实现的 IEEE-754 十进制与科学计数法解析器（`parse_number`），支持正负号、简写小数（`.5`、`5.`）与指数记法（`1.5e-3`、`-2.5E+4`）。
   - 提供无副作用（不修改输入数组）的总和 `sum`、均值 `mean`、中位数 `median`、极值 `min_value` / `max_value` 以及符合 NumPy / Excel `PERCENTILE.INC` (R-7) 线性插值标准的任意分位数 `percentile`（含 `p25`、`p75` 与四分位距 `iqr`）。
   - 采用数值稳定的 **Welford 在线递推算法** 计算总体方差/标准差与无偏样本方差/标准差，避免大偏移量数据的灾难性抵消。
   - `summarize_column` 自动识别并统计缺失值标记（`""`、`"NA"`、`"N/A"`、`"null"`、`"NaN"`、`"-"`），配合 `Table::describe_markdown` 一键输出可直接嵌入技术报告的 GFM 统计汇总表。

### API 速览

| 模块文件 | 核心类型 / 函数 | 说明 |
| :--- | :--- | :--- |
| `src/csv.mbt` | `parse_csv` / `stringify_csv` | RFC-4180 CSV 解析与序列化（支持 `CsvOptions` 自定义） |
| `src/csv.mbt` | `parse_tsv` / `stringify_tsv` | TSV 制表符分隔文本解析与序列化 |
| `src/csv.mbt` | `Table::from_csv` / `select_columns` / `filter_rows` | 结构化二维表构建、列投影、行过滤与完整性校验 |
| `src/markdown_table.mbt` | `render_markdown_table` / `Table::to_markdown` | 支持 `Left` / `Center` / `Right` 对齐的 GFM 表格渲染 |
| `src/markdown_table.mbt` | `csv_to_markdown` | CSV/TSV 一步转换为 GFM Markdown 表格 |
| `src/stats.mbt` | `parse_number` / `format_fixed` | 科学计数法浮点数解析与定点四舍五入格式化 |
| `src/stats.mbt` | `mean` / `median` / `variance` / `std_dev` / `percentile` | 核心描述性统计函数（Welford 方差 + R-7 线性插值分位数） |
| `src/stats.mbt` | `summarize_column` / `Table::describe_markdown` | 含缺失值统计的列汇总与一键 GFM 统计报表生成 |

### 目录结构

```text
06-moonbit-guaranteed-hackathon/
├── moon.mod.json           # MoonBit 模块配置清单（支持 `moon fmt` 自动升级）
├── LICENSE                 # Apache-2.0 开源许可证
├── README.md               # 中英双语完整技术文档
├── SUBMIT_GUIDE.md         # MoonBit CLI 验证、发布与开源黑客松参赛提交指南
├── verify_logic.mjs        # Node 24 镜像状态机 24 组边界与语法规范交叉验证脚本
└── src/
    ├── moon.pkg.json       # MoonBit 库包配置清单
    ├── csv.mbt             # RFC-4180 CSV/TSV 解析器、序列化器与 Table 核心实现
    ├── markdown_table.mbt  # GFM Markdown 表格对齐与转义渲染引擎
    ├── stats.mbt           # 数值解析、Welford 方差、分位数与统计报表引擎
    └── tabular_test.mbt    # 18 组覆盖边界与端到端流水线的 MoonBit 单元测试
```

### 开源协议 (License)

本项目基于 [Apache License 2.0](./LICENSE) 许可开源。

