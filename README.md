# Myself-Config-TV

自用的 TVBox / 影视仓 源配置聚合仓。

**只用一条路**：U 盘装 APK → 填一个远端配置地址 → 完事。不碰 adb，不往电视拷文件，换软件也不影响源。

---

## 架构

```
本地 Windows                          GitHub                     电视
──────────                          ────────                    ─────
双击 refresh.bat
   │  check.py 检测源
   │  写 repo.json
   └─ git push ───────────────────►  repo.json  ◄──── 配置地址拉取 ──── 壳(APK)
                                     config.json                       │
                                                                       └─ 选源播放
```

一切都是**远程拉取**，电视端零文件。

---

## 三步上电视

> 本节按 **TCL 65T7G** 写。它是 **32 位系统**，别下 arm64 包，详见 [TCL 65T7G 专用说明](#tcl-65t7g-专用说明)。

### 1. 装壳（一次）

从 GitHub Releases 下载，只从这里下：

| 优先 | 软件 | 地址 | 65T7G 选哪个文件 |
|---|---|---|---|
| **①** | TVBoxOSC | `github.com/j4Uq/TVBoxOSC/releases` | `...-java.apk`（31.8 MB，通用版） |
| ② | FongMi/TV 5.9.1 | `github.com/FongMi/Release/releases` | `leanback-armeabi_v7a.apk`（49.6 MB） |
| ③ | FongMi 备选 | 同上 | `mobile-armeabi_v7a.apk`（49.5 MB） |

用 `usb/verify-apk.ps1` 对着官方 SHA-256 验过再装。

### 2. 拷 U 盘装 APK

```
U 盘根目录 → xxx.apk
电视 USB → 文件管理器 → 安装
```

TCL 有两道拦截，**按顺序开**：

```
① 设置 → 安全与限制 → 未知来源应用安装 → 开
② 设置 → 系统 → 关于 → 版本信息 → 遥控器连按「确定」5~7 次
   → 返回上一级 → 开发者选项 → USB 调试 → 开
```

只开第一道，新固件经常照样装不上。

### 3. 填配置地址（一次）

打开壳 → **设置 → 配置地址** → 粘这一行：

```
https://cdn.jsdelivr.net/gh/SothepOg/Myself-Config-TV@main/config.json
```

保存 → 回首页 → 弹出源列表 → 选一个开始用。

> 为什么填 `config.json` 而不是 `repo.json`？`config.json` 里排了四条通道（jsDelivr / gh-proxy / raw / 外部聚合兜底），哪条通走哪条；`repo.json` 只有一份，挂了就没了。

---

## TCL 65T7G 专用说明

### 硬件底子

| 项目 | 参数 |
|---|---|
| 发布 | 2022-08（电光蓝真高刷电视 II） |
| SoC | 联发科 **MT9652**，4×Cortex-A73 1.3GHz + Mali-G52 MP2 |
| 内存 / 存储 | **4GB + 64GB** |
| 系统 | **Android 11** + 灵控桌面 `com.tcl.cyberui` |
| 屏幕 | 4K 144Hz，百级分区，1000nits |
| **ABI** | **armeabi-v7a（32 位）** |

4G+64G 跑 TVBox 绰绰有余，性能不是瓶颈，卡顿基本都是源的问题。

### 为什么必须用 32 位包

芯片是 64 位的 A73，但**国内 TCL 的 Android 11 把用户空间编译成了 32 位**：

- 同代 TCL（Android 11，MT9652 / `mt5867`）在 Geekbench 上标记为 `Android ARMv7`
- TCL 55Q10G Pro（China, Android 11）实测 `ro.product.cpu.abilist = armeabi-v7a,armeabi` —— **没有 arm64，也没有 Google 服务**
- 只有 2024 年后 MT9655 + Android 14 的新机型才是 `arm64-v8a,armeabi-v7a,armeabi`

装 64 位包的结果就是「应用未安装」或者装完闪退。FongMi 官方 FAQ 也专门答过这条：*"64 位芯片为什么装不了 64 位包？安装包要匹配 Android 系统支持的 ABI。"*

### 下载清单

| 优先 | 文件 | 大小 | SHA-256 |
|---|---|---|---|
| **①** | `TVBox_q215613905_20261111-1518-java.apk` | 31.8 MB | `07bf47dff8e23312876eb02b0ca112ee66664bd0c9fb7f2a7313d5ec03e634be` |
| ② | `leanback-armeabi_v7a.apk` | 49.6 MB | `42d3a4f414640d701ac3559239e92a5cc5aeb473c7843a0d6cd63e8892332765` |
| ③ | `mobile-armeabi_v7a.apk` | 49.5 MB | `25e0aba84e808b564b7442bc9a304111332b173c660e70942cda6b303286328b` |

**为什么首选通用版**：`java.apk` 把 arm64-v8a 和 armeabi-v7a 两套 native 库都打进去了，装上去自动适配，不用赌架构。

**FongMi 为什么排第二**：它的 `leanback` 版在 manifest 里声明了 `android.software.leanback` 这个必需特性。TCL 国内固件可能不声明它，系统会直接判「与设备不兼容」拒装。真遇到了就换 `mobile` 版（没这个要求，但界面是竖屏逻辑，遥控器操作别扭一些）。

### 装不上排查表

| 现象 | 原因 | 处理 |
|---|---|---|
| 提示「不支持安装」 | 未知来源没开 | 设置 → 安全与限制 → 未知来源应用安装 |
| 开了还装不上 | 新固件要两道都开 | 再开 开发者选项 → USB 调试 |
| `INSTALL_FAILED_VERIFICATION_FAILURE` | 安装管理器校验拦截 | 只能 ADB：`setprop persist.tcl.installapk 1` |
| 「应用与设备不兼容」 | APK 带 leanback 必需特性 | 换 mobile 版 |
| 装完闪退 | 架构不匹配 | 换 32 位包 |
| 「解析错误」 | 文件损坏 | 重下，跑 verify-apk.ps1 |

### 想确认架构（2 分钟）

电视上装 **AIDA64** 或 **Device Info HW**，打开看 CPU 那一栏：

- `armeabi-v7a` / `armv7` → 32 位，用 v7a 包
- `arm64-v8a` → 64 位，用 arm64 包
- 两个都列出 → 通用版最省事

### TCL ADB 入口（备用，不装 adb 可跳过）

```
设置 → 关于 → 本机信息 → 一秒内连按遥控器 上、下、左、右
→ 底部出现「更多」→ 打开 ADB
```

或者另一条路径：

```
设置 → 系统 → 关于 → 版本信息 → 连按「确定」5~7 次 → 开发者选项 → USB 调试
```

---

## 日常刷新

```bash
双击 refresh.bat
```

它只做两件事：

```
[1/2] 本地检测源 → 写 repo.json
[2/2] 提交并推送到 GitHub
```

电视端**什么都不用动**，下次打开自动拉到新列表。

### 为什么必须本地跑

| | 本地跑 | 云端 runner |
|---|---|---|
| 位置 | 国内，直连国内源 | 境外，访问国内域名常失败 |
| 准确度 | 高 | 低，容易把好源误判成失效 |
| 角色 | **权威** | 兜底（电脑不开机时） |

---

## 文件

| 文件 | 作用 |
|---|---|
| `check.py` | 批量检测源，输出 `repo.json` |
| `repo.json` | 源列表（`updated_at` + `urls`），电视实际读这个 |
| `config.json` | 电视端填的配置地址，四条通道 |
| `refresh.bat` | 一键刷新（**GBK 编码**，别存成 UTF-8） |
| `.github/workflows/update.yml` | 云端兜底刷新 |
| `usb/verify-apk.ps1` | APK 指纹校验 |

---

## 触发方式

| 方式 | 时机 | 说明 |
|---|---|---|
| `refresh.bat` | 你想刷就刷 | **推荐**，本地网络最准 |
| `workflow_dispatch` | 手动点 | Actions 页 → Run workflow |
| `push` | 推代码时 | 改了源列表或脚本自动跑 |
| `schedule` | 每天北京 04:00 | 兜底，本地 20h 内跑过会跳过 |

> cron 是 UTC：`0 20 * * *` = 北京次日 04:00。GitHub 定时不精确，高峰期可能延迟 15–30 分钟。
> 仓库连续 60 天无 commit，schedule 会被自动停用（本项目每天有自动提交，不会碰到）。

---

## 加源

编辑 `check.py` 顶部：

```python
# 手工补充的单仓直链
MANUAL = [
    ("名字", "https://example.com/config.json"),
]

# 公开聚合仓，自动收割候选
SEEDS = [
    "https://raw.githubusercontent.com/xxx/yyy/main/output/多仓订阅.json",
]
```

改完双击 `refresh.bat`。

---

## 访问加速

国内直连 `raw.githubusercontent.com` 经常失败，优先用 jsDelivr：

```
https://cdn.jsdelivr.net/gh/SothepOg/Myself-Config-TV@main/config.json
```

备用前缀：`https://gh-proxy.com/https://raw.githubusercontent.com/...`

> jsDelivr 对新提交有几分钟缓存延迟，刚 push 完打不开是正常的。

---

## APK 校验

装任何壳之前先验货：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\usb\verify-apk.ps1

powershell -NoProfile -ExecutionPolicy Bypass -File .\usb\verify-apk.ps1 `
  -Path "C:\path\to\xxx.apk" -Expect "官方sha256"
```

内置 FongMi 5.9.1 与 TVBoxOSC 20261111-1518 的官方指纹。

---

## 注意

- `config.json` / `repo.json` 必须 **UTF-8 无 BOM**，带 BOM 会解析失败
- `refresh.bat` 必须 **GBK/ANSI 编码**，存 UTF-8 会让 cmd 把中文拆成乱码命令
- 源失效是常态，每周跑一次 `refresh.bat` 足够
- 换壳（FongMi ↔ TVBoxOSC）后配置地址要重填一次，包名不同各存各的

---

## 常见问题

**Q：`git push` 报 `the receiving end does not support this repository's hash algorithm`**

哈希算法不一致。本地 SHA-1、远程 SHA-256（GitHub 2026-12 起支持但仍是 preview）。**两者不可互转**，只能删掉远程仓库重建时选 SHA-1，或本地 `git init --object-format=sha256` 重建。

**Q：`git push` 报 `! [rejected] main -> main (fetch first)`**

CI 抢先提交了。`refresh.bat` 已内置 `git fetch` + `git merge -X ours origin/main`，冲突时保留本地结果。手动补：

```bash
git fetch origin
git merge -X ours --no-edit origin/main
git push
```

**Q：Action 显示成功但 `repo.json` 没变**

正常。要么结果和上次一样（无 diff 不提交），要么被 20 小时守卫跳过。

**Q：`repo.json` 会不会被刷成空列表**

不会。`check.py` 全部源失效时保留原文件不动并正常退出。

**Q：本地和 CI 结果不一致**

正常，网络环境不同。以本地为准。
