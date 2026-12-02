# autolisp-plugin-dev

一个面向 **AutoLISP / Visual LISP 插件开发**的 AI Agent Skill（WorkBuddy / Claude Skills 格式）。
核心解决的问题是：**同一段 LISP 如何在 AutoCAD 2014–2026 各个版本上都跑得起来。**

不是函数手册的搬运，而是一份"跨版本差异 + 实测验证"的操作规程：
哪些函数哪个版本才有、哪些行为悄悄变了、哪些坑会让插件在别人的机器上崩掉，
每条结论都标注了来源，能实测的都实测过。

---

## 为什么需要它

AutoLISP 语言核心十几年几乎没变，但下面这些差异足以让一个"在我机器上好好的"插件直接崩：

| 事实 | 容易搞错的地方 |
| --- | --- |
| `command-s` 在 **2012** 引入 | 很多人记成 2013 |
| `getcfg`/`setcfg` 在 2016 标记过时 | 官方替代是 `vl-registry-read/write`，不是 `getenv` |
| `osnap` 的 `qui` 模式在 2016 **被移除** | 常被误解成"2016 新增静默参数"，方向完全反了 |
| 2020 起 `INSERT` 弹出块选项板 | 要 `initcommandversion 2` 或 `classicinsert` |
| 2021 有 31 个字符串/文件函数改为 Unicode | 中文按字节数 vs 按字符数，索引会算错 |
| AutoCAD LT 从 **2024** 才开始支持 AutoLISP | 且限制很多 |
| `LISPSYS` 的 0/1/2 含义 | 不只是选编辑器，还决定**编译用什么字符集** |

这些结论在技能里都有逐版本对照表和可复制的兼容写法。

---

## 安装

### 方式一：克隆到 skills 目录（推荐）

```bash
git clone https://github.com/<your-name>/autolisp-plugin-dev.git \
  ~/.workbuddy/skills/autolisp-plugin-dev
```

Claude Code 用户把目标目录换成 `~/.claude/skills/autolisp-plugin-dev` 即可。
仓库根目录就是 skill 根目录（`SKILL.md` 在根上），克隆完直接可用。

### 方式二：只用文档

不需要 Agent 也能读。直接看 `references/` 下的 Markdown，
`scripts/` 里的 LSP 文件在 AutoCAD 里 `(load ...)` 就能用。

---

## 目录结构

```
SKILL.md                      主入口：版本决策表、开发工作流、常见坑清单
references/
  version-matrix.md           2009–2026 逐版本变更（新增/更改/过时/平台行为）
  compat-patterns.md          跨版本兼容写法模板（含实测出的坑）
  function-reference.md       函数分类速查 + DXF 组码 + 返回值陷阱
  dcl-activex.md              DCL 对话框实战约束 + ActiveX/COM
  practical-patterns.md       5 类常用代码模式
  build-debug-deploy.md       加载/编译/打包/部署/症状→修复对照
  static-checks.md            19 条交付前静态检查规则
  headless-batch.md           accoreconsole 无 GUI 批处理
  verify-in-autocad.md        如何在自己的机器上实测这些结论（含运行记录）
scripts/
  verify-facts.lsp            28 项事实断言，跑一遍就知道本机行为
  version-probe.lsp           环境探测：版本/产品/平台/LISPSYS/能力
  compat-layer.lsp            兼容层模板，直接 include 进插件
  diagnose.lsp                环境体检 + 问题→改法映射
  build.ps1                   批量编译 .lsp → .fas
```

---

## 快速上手

### 1. 先摸清你的环境

在 AutoCAD 命令行：

```lisp
(load "version-probe.lsp")
(alp:probe)
```

会打印版本、产品（是否 LT）、平台、`LISPSYS`、以及关键函数是否可用。

### 2. 验证这些结论在你机器上成不成立

```lisp
(load "verify-facts.lsp")
(vf:run)
```

28 项断言逐条输出 `PASS` / `FAIL` / `INFO`，最后给出 `VF|` 开头的机器可读结果，
方便在不同版本间并排比对。脚本会临时建图层画测试图元，跑完自动删除。

> 只想要最快验证？三条命令就够：
> ```lisp
> (strlen "\n")                  ; → 1（换行是单反斜杠）
> (strlen "\\n")                 ; → 2（双反斜杠是字面量）
> (strlen "中文")                ; → 2021 前 4，2021 起 2（字节 vs 字符）
> ```

### 3. 写插件时

让 Agent 读 `SKILL.md`；或人工按这条主线走：
**定最低目标版本 → 查版本决策表 → 用 `compat-patterns.md` 的模板 → 过 `static-checks.md` 的 19 条 → 打包**。

---

## 已验证到什么程度

在一台兼容内核 CAD（`ACADVER = 23.1s (LMS Tech)`，声称 AutoCAD 2020）上实测
**25 PASS / 0 FAIL / 3 INFO**。经实测确认的有：

- `ACADVER` 的格式，以及**它可能带厂商后缀**（所以必须 `atof`，不能字符串比较）
- 字符串转义：`"\n"` 是 1 个换行符，`"\\n"` 是 2 个字符
- `entmake` **返回 DXF 表而不是图元名**（用 `entlast` 取名）
- 组码 62 的 ByLayer 省略规则、`ssget "X"` 过滤
- `vlax-curve-*` 的 `getDistAtPoint` / `getPointAtDist` / `getArea` 语义
- **`osnap` 的 `qui` 在 2016 后确实返回 `nil`**（此前只有文档依据）
- `command-s`、`initcommandversion`、`findtrustedfile` 存在性；`LISPSYS` 在 2020 不存在

3 个 INFO 是设计内的信息项，不是失败。

### 实测中发现的真实坑（都已写进文档）

| 坑 | 后果 |
| --- | --- |
| 把 `entmake` 返回值当图元名 | `bad argument type: lentityp` 崩溃 |
| `ACADVER` 字符串相等比较 | 兼容 CAD 带后缀，比较永远失败 |
| `(apply 'command ...)` / `(vl-catch-all-apply 'command ...)` | 部分内核报 `bad function: COMMAND`，连 catch-all 都拦不住 |
| 用 `boundp` 检测函数是否存在 | 结果因实现而异，不可依赖，应使用 `atoms-family` |
| 对刚 `entmake` 的图元调 `osnap` | 读的是显示列表，未绘制就捕捉不到，需先 `entupd` |

---

## 覆盖范围

- **版本**：AutoCAD 2014 – 2026（Windows 为主，标注了 macOS 与 LT 的差异）
- **语言**：AutoLISP / Visual LISP
- **形态**：`.lsp` / `.fas` / `.vlx` / `.dcl`
- **不含**：ObjectARX（C++）、.NET、VBA 的独立开发

---

## 数据来源

- [Autodesk 官方文档](https://help.autodesk.com/view/ACD/2024/CHS/)：
  AutoLISP Developer's Guide、Functions Reference、*What's New or Changed with AutoLISP*、About AutoLISP Compatibility
- [autolisp.cn 明经通道](https://www.autolisp.cn/)《AutoLISP 函数参考》：函数功能分类体系（基于较早版本，已按官方逐条校正）
- [makefeier/cad-dev-framework](https://github.com/makefeier/cad-dev-framework)：领域方法论、代码模式与 DCL 实战约束
- 本机实测：见 `references/verify-in-autocad.md`

**版本事实一律以 Autodesk 官方文档为准**；第三方资料只用于方法论和代码模式，
涉及版本结论的部分都重新核对过。

---

## 贡献

欢迎提交 Issue / PR，尤其是：

- 在其他版本（2014 / 2018 / 2021 / 2024 / LT / macOS）上跑 `(vf:run)` 的结果
- 发现文档与官方不符的地方（请附官方链接或 GUID）
- 新的兼容写法模板

跑完 `(vf:run)` 后把 `VF|` 开头的那些行贴进 Issue 即可，格式是固定的，便于比对。

---

## 许可

[MIT](LICENSE) © 2026 jiange1236

文档中的版本结论引用自 Autodesk 官方帮助文档，其内容版权归 Autodesk 所有；
函数分类体系参考自 autolisp.cn（明经通道），代码模式部分参考自 cad-dev-framework。
本项目仅做整理、校正与实测，不对上述来源的原始内容主张权利。
