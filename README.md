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

### 1. 装壳（一次）

从 GitHub Releases 下载，只从这里下：

| 软件 | 地址 | 选哪个文件 |
|---|---|---|
| FongMi/TV 5.9.1 | `github.com/FongMi/Release/releases` | `leanback-arm64_v8a.apk`（58 MB） |
| TVBoxOSC | `github.com/j4Uq/TVBoxOSC/releases` | `TVBox_q215613905_20261111-1518-java64.apk`（19.8 MB） |

用 `usb/verify-apk.ps1` 对着官方 SHA-256 验过再装。

### 2. 拷 U 盘装 APK

```
U 盘根目录 → xxx.apk
电视 USB → 文件管理器 → 安装
```

TCL 若拦截安装：设置 → 应用 → 允许安装未知来源。

### 3. 填配置地址（一次）

打开壳 → **设置 → 配置地址** → 粘这一行：

```
https://cdn.jsdelivr.net/gh/SothepOg/Myself-Config-TV@main/config.json
```

保存 → 回首页 → 弹出源列表 → 选一个开始用。

> 为什么填 `config.json` 而不是 `repo.json`？`config.json` 里排了四条通道（jsDelivr / gh-proxy / raw / 外部聚合兜底），哪条通走哪条；`repo.json` 只有一份，挂了就没了。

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
