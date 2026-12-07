# DeepSeek Pulse

由 **桔梗克拉 with DeepSeek** 制作。

[![Release](https://img.shields.io/github/v/release/Kelsonz/deepseek-pulse?display_name=tag&sort=semver)](https://github.com/Kelsonz/deepseek-pulse/releases/latest)
[![Platform](https://img.shields.io/badge/platform-macOS%2014%2B-blue)](https://github.com/Kelsonz/deepseek-pulse/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

一个 macOS 桌面悬浮小工具：**桌面只保留一个缩略窗，详细内容从菜单栏的 DeepSeek Pulse 图标打开，点击桌面其他位置关闭**。缩略窗显示余额、今日消耗、tok 消耗折线图、当前峰价/谷价和距下一时段的剩余时间，并可拖动到任意位置。

面板使用 macOS 26+ 的 **Apple Liquid Glass（液态玻璃）**，玻璃会透出并折射桌面与后方窗口的颜色；支持 **日间 / 夜间 / 跟随系统** 三种外观，以及 **中文 / 繁體中文 / English** 三种界面语言。

| 完整概览 · 日间 | 完整概览 · 夜间 |
| --- | --- |
| ![完整概览](screenshots/overview-light.png) | ![夜间概览](screenshots/overview-dark.png) |

| 展开缩略窗 | 极简模式 |
| --- | --- |
| ![展开缩略窗](screenshots/compact-light.png) | ![极简模式](screenshots/minimal-light.png) |

> 截图为演示数据与彩色背景示意，不含真实账号余额或用量；实际效果会随桌面、壁纸和后方窗口实时变化。

> **相关项目**：DeepSeek Harness 插件版 —— [Kelsonz/dsh-pulse-harness-plugin](https://github.com/Kelsonz/dsh-pulse-harness-plugin)。插件版运行在 Harness Web UI 中；本应用是独立的原生 macOS 版本，两者可独立使用。

## 下载与安装

- 从 [Releases](https://github.com/Kelsonz/deepseek-pulse/releases/latest) 下载 `DeepSeek.Pulse-<version>-universal.dmg`（GitHub 会把文件名中的空格显示为点）。
- 支持 **macOS 14 或更高**，Universal 构建同时支持 Apple Silicon 与 Intel Mac。
- 需要本机安装并登录 **DeepSeek Harness**；应用复用本机 DSH 的 DeepSeek 账号授权，不需要填写 API Key。
- 首次打开若遇到 Gatekeeper 提示：在 Finder 中右键 App →「打开」；如果提示「已损坏」，执行
  `xattr -dr com.apple.quarantine "/Applications/DeepSeek Pulse.app"` 后重开。当前安装包使用 ad-hoc 签名，未做 Apple Developer ID 公证。

## 功能

- **合并概览**：打开详情即可看到全部信息，页面不滚动。四个分区各司其职：
  - ① 今日：左侧「今日消耗」金额在前、token 在后并可点击打开今日弹层（日期时间在标签行右侧），中间竖线分隔，右侧「峰谷」显示峰时 / 谷时拆分与占比条
  - ② 可用余额：左侧「累计消耗」金额与 Token 靠左，中间竖线分隔，右侧「可用余额」大余额靠右，下方充值 / 赠送也右对齐
  - ③ 近 12 周：热力图，边缘 / 光晕表示成本等级，`B/M/K` 表示当日 token 量级
  - ④ 统计：左侧最高单日（日期放在标签行右侧，成本、token 与今日左侧同字号及排布），右侧 7d / 30d 日均（金额、token）
- **高度预算**：分区高度由 `DetailLayout` 统一管理并断言 ≤ 面板内容高度，避免局部增删导致底部被裁切。
- **统一卡片样式**：四张卡共用一个圆角、内边距和描边；卡片不再有「可用余额」「今日」「统计」抬头，直接用分栏小标题，减少视觉层级和空行。
- **左右分栏**：今日 / 统计的左右标题同高、内容居中；可用余额两栏分别靠左、靠右，形成两端对齐。
- **三语言布局审计**：中文 / 繁體中文 / English 下弹层、展开缩略窗、极简图的标签列宽按语言自适应，英文 Off-peak / Balance / Today 不再换行或截断；补齐「今日」「峰谷」「余额 · 用量」等缺失翻译。
- **数值配色分层**：大字主数据金额为绿色、token 为白色；小字次级数据（日均、峰谷、充值/赠送）金额为紫蓝色、token 为灰色。
- **每日成本热力图**：22pt 大格子、8pt 单位字母；卡片不再有标题和图例文字，格子直接铺满。颜色由当日峰时 / 谷时 token 占比决定，成本等级通过格子边缘描边和光晕表现。日间使用干净的薄荷、奶油黄、蜜桃色系；`B/M/K` 各有独立黑度区间并在各自 1–999 内连续加深，只用中性墨色、不加描边。
- **点击查看当天详情**：点击任意热力格、点击「今日消耗」或「最高单日」区域，会在点击位置附近弹出一张材质卡片，金额在前、token 在后，显示日期、总金额与 token、峰时 / 谷时成本、模型明细；点击另一天会直接切换到那一天的弹层；点击别处或再次点击当前天即可关闭，展开面板关闭时也会一并清除。不再使用需要等待的 hover tooltip。
- **价格规则**：不设价格 Tab；峰谷时间、官方牌价和节假日说明都在设置 →「价格」。
- **每日基准成本**：默认 ¥10，可在设置 →「使用记录」中修改；热力图等级会跟随基准变化。
- **本地持久化**：每日 token / 成本 / 峰谷拆分 / 模型小时数据 / server-tool-search 小时调用写入 `~/Library/Application Support/DeepSeek Pulse/usage-history.json`；平台接口只保留最近 31 天，缺失字段会逐日回填。
- **桌面常驻缩略窗**：只显示核心数据和今日柔线图；双击在完整 / 极简视图之间切换；可拖动并记住位置。完整视图头部左侧为今日金额与 token（今日金额加粗、与余额同字号），右侧为余额与价格状态；今日周期的图表不再重复显示 token 汇总小字；今日没有模型调用时显示「暂无模型调用数据」。
- **极简视图**：今日金额、今日 token、余额三个数据统一 15pt；今日金额加粗突出，余额不再加粗；标签列固定 24pt、金额列固定 62pt 左对齐，零值不会缩到列右侧，两行文本与数据对齐，不再每 10 秒轮换。
- **缩略价格状态**：缩略窗余额右侧显示当前峰 / 谷状态与剩余时间；详情头部也保留一个不可点击的价格倒计时胶囊。
- **缩略窗交互**：悬停淡入、余额增加金币特效、峰谷切换闪色、示波器光点与曲线更新光圈；指针静止约 0.7 秒后，光点周围会出现持续扩散的波纹。峰谷行的时长与百分比拆成两列各自右对齐。

## 使用

- 左键点击菜单栏 DeepSeek Pulse 图标：打开/关闭顶部详情面板（再点一次关闭）。
- 点击桌面其他位置或按 Esc：关闭详情。
- 按住缩略窗拖动：移动位置，位置会记住；点击缩略窗不会打开详情。
- 缩略窗最后 1 小时：用分钟数表达，例如「🍃42m」。
- 详情只有概览，没有价格 Tab：今日 → 可用余额 → 近 12 周热力图 → 统计（最高 + 日均），四个分区完整显示、无需滚动。
- 缩略窗：顶部左侧「今日消耗」、右侧「余额」同基线对齐，余额右侧带时钟/树叶 + 剩余时间；下方是固定 00–24 横轴的 tok 消耗折线图。
- 设置 → 面板：仅保留「tok 缩略图」周期；价格规则、官方价格表和每日基准成本都在设置中。
- 设置里没有「完成」按钮，左上角返回；关闭详情点击桌面其他位置或按 Esc。
- 详情页头部圆形 `$` 按钮：直接打开 DeepSeek 平台用量页。
- 缩略窗在英文模式下时间维度使用完整英文标签，例如 `Last 30 days`。
- 价格规则卡片使用与上方图表相同的宽度、圆角和卡片底色。
- 价格规则独立成「价格规则 / Price rules」section，图标不再挤压说明文字。
- 设置 →「价格」：官方价格说明入口 + 当前时段价格表。
- 设置 → 语言：中文 / 繁體中文 / English 切换。
- 顶栏 ↻：立即刷新账户账单。
- 顶栏 ⚙️：设置（刷新频率、外观、图表周期、价格入口）。
- 菜单栏波浪图标：左键打开/关闭详情；右键（或 Control+左键）菜单可显示/隐藏缩略窗、刷新、外观、开发（热更新）、设置、退出；双击缩略窗切换完整 / 极简。

## 外观与 Liquid Glass

- macOS 26+：缩略窗和顶部详情面板使用系统 Liquid Glass 材质；鼠标交互时玻璃有原生响应。
- macOS 14–25：使用 `NSVisualEffectView` 的 vibrancy 材质，保留日间/夜间切换。
- 外观模式只影响这个悬浮面板，不修改系统设置。
- 「跟随系统」会随 macOS 外观实时切换。

## 数据从哪里来

这个工具不要求你填 API Key。它复用 **本机 DeepSeek Harness 已登录的 DeepSeek 账号**：

- 从 `~/.dsh/.credentials.yaml` 读取 `deepseek-account-platform/default` 的令牌；
- 用该令牌请求 DeepSeek 平台的账单接口：
  - `/api/v0/users/get_user_summary`
  - `/api/v0/usage/by_api_key/amount`
  - `/api/v0/usage/by_api_key/cost`
- 余额 = 充值余额 + 赠送余额；
- 用量为**该 DeepSeek 账号下全部 API Key**，不只 DSH；
- 缩略窗今日折线图、详情 legend 的 24 小时曲线使用逐小时数据；7 天 / 30 天统计使用平台按日聚合的数据；
- 周期按本机时区的自然日计算（当前为北京时间）。
- 使用记录会合并最近 30 天与本月 / 上月的逐日数据，并追加写入本地历史；旧日期不会被 API 窗口移除。缺失的峰谷拆分按单日小时桶回填。

### 隐私

- 令牌仅在本应用进程内存中使用，**不写入日志、不写入磁盘、不发送到 DeepSeek 以外的地址**。
- 应用只访问 `platform.deepseek.com`；价格和倒计时完全本地计算；点头部的 `$` 按钮会由浏览器打开 platform.deepseek.com，点设置里的「官方说明」会打开 `api-docs.deepseek.com` 的官方价格页。
- 卸载应用不会修改 DSH 的登录状态。

> 账户接口是 DeepSeek 平台 Web 端使用的接口，不是公开文档 API。平台改版后可能需要更新；如果接口失效，面板会显示错误并保留上次成功读取的数据。

## 相关项目

- **DeepSeek Harness 插件版**：[Kelsonz/dsh-pulse-harness-plugin](https://github.com/Kelsonz/dsh-pulse-harness-plugin) —— 在 DeepSeek Harness Web UI 中显示余额、今日用量、峰谷拆分与 14 天热力图。插件不依赖本应用，本应用也不依赖插件，两者可独立安装。

## 许可

[MIT](LICENSE) © 2026 Kelsonz

## 构建

需要 Xcode Command Line Tools，在仓库根目录执行：

```bash
./build.sh
```

产物（每次构建都会重新生成）：

- `dist/DeepSeek Pulse.app`
- `dist/DeepSeek Pulse.zip` / `dist/DeepSeek Pulse-<version>-universal.zip`
- `dist/DeepSeek Pulse-<version>-universal.dmg`（含 Applications 快捷方式和 `安装说明.txt`）

`build.sh` 使用 `swiftc` 编译全部 Swift 源文件，并做 ad-hoc 签名。没有第三方依赖。

### 资源占用

- 缩略窗空闲时时钟 5 秒一跳；打开详情面板切到 1 秒（秒级倒计时），关闭后恢复 5 秒。
- 计时器直接在主线程回调，不再每秒创建 Swift `Task`，避免 dispatch source 随运行时间累积。
- 实测空闲物理占用约 48 MB，打开详情约 100 MB；Activity Monitor 的「虚拟内存大小」包含 dyld/GPU 地址空间，不是实际 RAM。

### 本地热更新（开发用）

不需要每次重新安装 DMG：

1. 应用正在从 `dist/` 运行时，执行 `./build.sh`。新包会在构建完成后自动重启加载（菜单栏 →「自动热更新」默认开启）。
2. 如果 App 已复制到 `~/Applications` 等位置，运行 `./hot-update.sh`：它会构建并替换正在运行的那份 App，然后由自动热更新重启；若自动热更新关闭，则直接重启。
3. `./hot-update.sh --watch` 监听 `Sources/` 和 `Resources/`，文件变化后自动构建并热更新。
4. 菜单栏 →「重新载入最新构建」可手动重启；「自动热更新」可关闭自动重启。

热更新只替换本机可写的 App bundle；如果 App 在 `/Applications` 且没有写权限，会提示改用 `~/Applications` 或手动更新。DMG 仍用于分发。

价格/时段逻辑可用独立测试工具验证：

```bash
swiftc -O -disable-sandbox \
  -module-cache-path build/ModuleCache \
  Sources/Localization.swift Sources/Pricing.swift Tools/price_test.swift \
  -o build/price_test
./build/price_test
```

## 排错

**显示「未找到 DSH 登录状态」**

先在 DeepSeek Harness 里登录 DeepSeek 账号，再点刷新。工具需要在 `~/.dsh/.credentials.yaml` 中找到账号令牌。

**显示「DSH 登录已过期」**

在 DeepSeek Harness 的账号设置中重新登录，然后点刷新。

**显示离线 / 网络连接失败**

检查网络和 `platform.deepseek.com` 是否能访问。面板会保留上次成功读取的数据；设置中的价格表和规则仍可离线查看。

**谷价时间不对**

检查系统时区是否为北京时间；价格规则固定按 `Asia/Shanghai` 计算。若年份超出 2026–2027，需要更新内置节假日表。

**菜单栏没有图标**

macOS 菜单栏图标太多时可能被折叠。仍然可以通过重新打开 App 或使用活动监视器退出后重开来恢复。

## 目录

```
Sources/
  Main.swift              入口、--dump 调试
  App.swift               缩略窗、顶部详情、拖动、状态栏菜单
  Appearance.swift        外观模式与 NSAppearance 映射
  Store.swift             刷新、外观、倒计时时钟、历史数据
  Models.swift            令牌读取、平台接口、聚合、格式化
  Pricing.swift           峰谷时段、官方价格、节假日、倒计时
  WidgetView.swift        SwiftUI 界面、Liquid Glass、概览/设置
  VisualEffectView.swift  旧系统 vibrancy 回退
  HotReload.swift         构建戳检测、自动重启、热更新菜单
Resources/
  Info.plist
  AppIcon.icns
  make_icon.py
  安装说明.txt            DMG 内安装说明源文件
Tools/
  mouse_tool.swift        验证窗口、点击和拖动的辅助工具
  price_test.swift        峰谷时段与节假日测试
  DemoBackdrop.swift      截图用彩色背景
  demo-backdrop.png
  PulseAX.swift           辅助功能驱动的窗口/状态栏 UI 测试
screenshots/              README / Release 截图（演示数据）
build.sh                 编译、签名、打包 DMG
hot-update.sh            本地热更新 / --watch
LICENSE
SECURITY.md
CHANGELOG.md
```
