# 在真实 AutoCAD 里实测这些结论

文档核实能证明"官方是这么写的"，但证明不了"你这台机器上真是这样"。以下三层实测
按成本从低到高排，**第一层 30 秒就能跑完**。

只在一个空白图纸（scratch drawing）里做。脚本会临时画几个图元，跑完自动删除。

---

## 第一层：命令行单行实测（不用脚本，最快）

在 AutoCAD 命令行逐条粘贴，看返回值：

| 输入 | 期望（2014） | 期望（2021+） | 验证的是 |
| --- | --- | --- | --- |
| `(strlen "\n")` | `1` | `1` | 换行是**单**反斜杠 |
| `(strlen "\\n")` | `2` | `2` | 双反斜杠是字面 `\n`，不换行 |
| `(ascii "\n")` | `10` | `10` | `\n` 就是换行符本身 |
| `(atof (getvar "ACADVER"))` | `19.1` | `24.3` 等 | 版本是小数字符串，不是 `R24` |
| `(getvar "PROGRAM")` | `"acad"` | `"acad"` | 判断 LT 用这个变量 |
| `(atoms-family 1 '("COMMAND-S"))` | `("COMMAND-S")` | 同左 | 函数存在性检测的正确方式 |
| `(strlen "中文")` | **`4`** | **`2`** | **一句话判别 MBCS / Unicode** |

最后一条最好用：2014 按字节数返回 4，2021 起按字符数返回 2。这比查版本号更直接。

> 前提是系统代码页为 GBK（简中 Windows）。其他代码页下数字会不同，但规律不变：
> **2021 之前 ≈ 2× 字符数，2021 起 = 1× 字符数**。看倍数，不看绝对值。

`(strlen "中文")` 需要命令行本身能输入中文；如果输入法不便，可改用
`(strlen (chr 214))` 之类不直观，建议直接跑第二层脚本。

---

## 第二层：脚本批量实测（推荐）

```text
1. 打开 AutoCAD（任意空白图纸）
2. 命令行输入： (load "verify-facts.lsp")
   或把 verify-facts.lsp 拖进绘图区
3. 命令行输入： (vf:run)
```

脚本会做 28 项检查（V01–V28），每项打印 `[PASS]` / `[FAIL]` / `[INFO]`，
最后输出一段 `VF|` 开头的机器可读结果。

### 输出怎么读

```text
  [PASS] V05  source "\n" == ONE newline char (code 10), strlen 1
  [FAIL] V18  2016+: osnap "nea,qui" returns nil (qui mode REMOVED)
           expected nil   actual (50.0 0.0 0.0)
```

`[FAIL]` 有两种含义，要分清：

| 情况 | 含义 | 处理 |
| --- | --- | --- |
| 该版本本来就不同 | 例如在 2014 上跑 2016+ 才成立的断言 | 不该 FAIL——脚本已按版本分支，若 FAIL 就是真问题 |
| 出现了 FAIL | 要么 skill 记错了，要么本机环境特殊 | 把 `VF|` 行发回来，对照官方复核 |

把这一整段复制保存，换一个 AutoCAD 版本再跑一次，两份 `VF|` 行并排一比，
跨版本差异就变成你自己机器上的实测数据，而不是别人文档里的说法。

### 如果 V17 / V18 失败

`osnap` 有个反直觉的脾气：**它认的是显示列表，不是数据库**。`entmake` 刚建好的图元
还没被绘制，`osnap` 就捕捉不到。脚本已在探测后调用 `(entupd)`，失败再 `(redraw)`，
并把探测点放在线本身上（避免捕捉框大小成为失败原因）。

如果仍然报 `osnap cannot snap entmake'd geometry here`，说明这个内核干脆不让
`osnap` 捕捉脚本生成的图元。**改用命令行手动验证，三条命令就出结论**：

```text
命令: LINE
第一点: 0,0
下一点: 100,0
下一点: 回车结束          ← 必须由你手动画，才会进入显示列表
命令: (osnap '(50 5) "nea")        → 2020 应返回 (50.0 0.0 0.0)
命令: (osnap '(50 5) "nea,qui")    → 2020 应为 nil（qui 已在 2016 移除）
```

如果第一条就返回 nil，先 `ZOOM` → `E` 让线出现在屏幕上再试。

两条结果的判定：

| 结果 | 结论 |
| --- | --- |
| `nea` 有点、`nea,qui` 为 nil | 与官方一致：2016 起 `qui` 已移除 |
| `nea` 有点、`nea,qui` 也有点 | 该内核**保留了旧行为**，写插件时别传 `qui`，但可以指望它被忽略 |
| 两条都 nil | `osnap` 在此环境不可用，改用 `vlax-curve-getClosestPointTo` 算捕捉点 |

> **为什么不缩放**：缩放要么靠 `command`（部分内核报 `bad function: COMMAND`，
> 连 catch-all 都拦不住），要么靠 ActiveX `vla-zoomWindow`（实测没生效）。
> 把探测线画在视图中心、并手动 `entupd`，是不改视图也能被捕捉的解法。

---

## 第三层：跨版本对照表（有多个版本时做）

同一个 `verify-facts.lsp` 原样在 2014 / 2018 / 2020 / 2024 各跑一次，
按下表核对差异项。这些是**应该不一样**的，不一样才说明结论成立：

| 检查项 | 2014 | 2018 | 2020 | 2024 |
| --- | --- | --- | --- | --- |
| V01 ACADVER | `19.1s` | `22.0s` | `23.1s` | `24.3s` |
| V18 osnap `nea,qui` | 返回点（**可用**） | `nil`（已移除） | `nil` | `nil` |
| V19 command-s | 存在（2012+） | 存在 | 存在 | 存在 |
| V21 findtrustedfile | 存在（2014+） | 存在 | 存在 | 存在 |
| V25 LISPSYS | 不存在（正常） | 不存在 | 不存在 | `0/1/2` |
| 命令行 `(strlen "中文")` | `4` | `4` | `4` | `2` |

2016 是 `osnap` 的分水岭；2021 是 `strlen` 的分水岭。这两条是版本兼容里最容易被
想反的地方——实测一次就不会再忘。

---

## 真机实测记录（已跑出结论的）

### 一次真实运行：`ACADVER="23.1s (LMS Tech)"`

在某兼容内核 CAD 上跑出的结果，改掉了两处：

**1. `ACADVER` 会带厂商后缀。** 实际值是 `"23.1s (LMS Tech)"`，不是 `"23.1s"`。
所以任何 `(= (getvar "ACADVER") "23.1s")` 的写法在兼容 CAD 上必然失效；
`(atof (getvar "ACADVER"))` 仍能正确得到 `23.1`。这条已写进 version-matrix.md 与
compat-patterns.md。

**2. `entmake` 返回的不是图元名。** 该次运行在 V10 处中断，报
`参数类型错误: lentityp ((0 . "LINE") (8 . "VF_TEST") ...)`——因为 `entmake`
成功时返回的是**图元定义数据表**，官方 Return Values 写的是 `Type: List`。
把图元名当返回值用，`entget`/`entdel` 就会抛这个错。正确写法：

```lisp
(setq before (entlast))
(if (entmake elist) (setq en (entlast)) (setq en nil))
(if (equal en before) (setq en nil))
```

`entmakex` 确实返回图元名，但它创建的是**无属主对象**，不会被写入 DWG，也可能被
`ssget` 漏掉——所以临时测试图元用 `entmake` + `entlast` 更稳。V27/V28 就是专门
钉住这两条语义的断言。

**3. 间接调用 `command` 会被拒。** 同一台机器上，
`(vl-catch-all-apply 'command '("_.ZOOM" ...))` 报 `排序函数错误: COMMAND`
（英文即 `bad function: COMMAND`），而且**连 `vl-catch-all-apply` 都拦不住**，
直接打断整个流程。所以 `apply 'command` / `vl-catch-all-apply 'command` 都不能用；
要么 `(eval (cons 'command args))`，要么直接写 `(command ...)`。`compat-layer.lsp`
的 `alp:cmd` 已按此改正。需要缩放视图时改用 ActiveX 的 `vla-zoomWindow`
（普通函数，可被 catch-all 捕获），脚本已这样实现。

**4. `boundp` 的答案因实现而异。** 官方表里 `boundp` 写的是"验证**值**是否绑定到
符号"，但实测该内核上 `(boundp 'command-s)` 返回 **T**（内置函数也返回 T）。
所以"boundp 检测函数恒为 nil"这个说法**不成立**——正确结论是：
**`boundp` 对函数符号的结果不可依赖，用 `atoms-family`**。此前 skill 里的绝对化
表述已全部改为"因实现而异"。

> 兼容内核上更要靠**能力检测**（`atoms-family`）而不是版本号分支：它模仿 AutoCAD
> 的版本字符串，但功能覆盖面可能不同。

### 已完成的实测结论：25 PASS / 0 FAIL / 3 INFO

在一台兼容内核（`ACADVER=23.1s (LMS Tech)`，声称 AutoCAD 2020）上最终跑出
**25 PASS、0 FAIL、3 INFO**。经实测确认成立：

| 已验证项 | 结论 |
| --- | --- |
| `ACADVER` 格式 | `"23.1s (LMS Tech)"`，带厂商后缀；`atof` 得 `23.1` |
| 字符串转义 | `"\n"`=1 个码 10；`"\\n"`=2 字符字面量；`"\\P"`=反斜杠+P |
| `entmake` | 返回 DXF 表（`LIST`），**不是** ename；`entlast` 才是取名字的正路 |
| 组码 62 | 不写 62 → `assoc 62` 为 nil（ByLayer）；写 62=1 → 红 |
| `ssget "X"` | `(0 . LINE)+(8 . 图层)` 过滤可命中 |
| `vlax-curve-*` | `getDistAtPoint`=起点段长、`getPointAtDist`=按距取点、`getArea`=面积，四个全对 |
| **`osnap` 的 `qui`** | **2020 上 `(osnap pt "nea,qui")` 返回 nil** → 证实 `qui` 在 2016 已移除 |
| 函数存在性 | `command-s`、`initcommandversion`、`findtrustedfile` 均存在 |
| `LISPSYS` | 2020 上不存在（与官方一致：2021 才引入） |
| `SECURELOAD` | 存在，值为 0/1/2 |

3 个 INFO 是**设计内的信息项**，不算缺陷：V03（打印 `PROGRAM` 值）、V24（`boundp`
实测返回 T，因实现而异）、V26（打印 `CMDACTIVE` 当前值）。

> 附带确认的兼容性差异：该内核 `(boundp 'command-s)` 返回 **T**，与"boundp 只查值单元
> 所以恒为 nil"的想当然说法相反 —— 所以特征检测只能用 `atoms-family`。

---

## 本机测不了的条目（需要特定环境）

这些只能靠官方文档，或者去对应环境跑：

| 条目 | 需要什么 |
| --- | --- |
| `LISPSYS` 的 0/1/2 行为、VLIDE 退役 | AutoCAD 2021+ |
| INSERT 出块选项板、`initcommandversion 2` 效果 | AutoCAD 2020+ |
| `classicinsert` 是否可用 | AutoCAD 2020+ |
| LT 2024 的 VLA*/3D 限制、无 IDE | AutoCAD LT 2024+ |
| Mac 平台限制、Mac LT 无 AutoLISP | macOS 版 AutoCAD |
| `accoreconsole.exe` 批处理、无 ActiveX | 任意 2013+ 的完整版，命令行窗口 |
| 编译格式兼容（LISPSYS=1 编译的 FAS 无法在 ≤2020 加载） | 2021+ 编译 + 2014 加载，两台环境 |
| 数字签名 VLX | AutoCAD 2016+ |

`accoreconsole` 那组可以顺手在本机验：它不需要开图形界面，见
`headless-batch.md` 里的四步闭环。

---

## 一个必须注意的编码坑

`verify-facts.lsp` 是**纯 ASCII** 写的，这是故意的：AutoCAD 2014 按 ANSI/GBK
读取 `.lsp`，UTF-8 存的中文在 2014 里会变成乱码，字符串里的提示文字会一起烂掉。

如果你自己加了中文注释或中文提示：

- 给 2014 用 → 存成 **ANSI/GBK**（记事本"另存为"选 ANSI）
- 给 2021+ 用 → UTF-8 可以，但要确认 `LISPSYS=1`，否则编译仍可能走 MBCS

这条本身也是实测项：在 2014 里 `(strlen "中文")` 返回 4 就说明它是按字节处理的。
