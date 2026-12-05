# Myself-Config-TV

自用的 TVBox / 影视仓 配置聚合仓。不打包 APK，只维护"源清单"：电视端用开源壳 + 本地或远程配置加载。

**核心思路**：壳（APK）负责播放，源（JSON）负责内容。两者解耦，源失效不用重装软件。

---

## 架构

```
电视 /sdcard/Download/tvbox/config.json     主控 (file:// 加载)
   ├─ jsDelivr  ├─ 本仓 repo.json            本地网络检测后推送, 权威数据
   ├─ gh-proxy  ├─ 本仓 repo.json            备用通道
   └─ file://   └─ 本地 repo.json            断网兜底
```

三层容错：本地主控不怕失效 → GitHub 上有每天筛过的源 → 断网还能用本地缓存。

---

## 文件

| 文件 | 作用 |
|---|---|
| `check.py` | 批量检测源可用性，输出 `repo.json` |
| `repo.json` | 检测产物，电视实际读取的源列表（`updated_at` + `urls`） |
| `config.json` | 电视端主控，填到壳的"配置地址" |
| `refresh.bat` | 一键：本地检测 → 提交 → push → 推电视（**GBK 编码**） |
| `.github/workflows/update.yml` | 云端兜底刷新 |
| `usb/` | U 盘安装包（config.json + repo.json + 说明） |
| `usb/verify-apk.ps1` | APK 指纹校验脚本 |

---

## 日常使用（本地为准）

**本地网络检测最准，所以以本地结果为准。**

```bash
# 一键：检测 → 提交 → push → 推电视
refresh.bat
```

或分步：

```bash
python check.py
git add repo.json && git commit -m "refresh" && git push
```

### 为什么本地优先

| | 本地跑 | 云端 runner |
|---|---|---|
| 地理位置 | 国内，直连国内源 | 境外，访问国内域名常失败 |
| 判定准确度 | 高 | 低，容易把好源误判成失效 |
| 角色 | **权威** | 兜底（电脑不开机时） |

因此 `check.py` 里有一条保护：**在 CI 环境（`CI=true`）下，如果 `repo.json` 的 `updated_at` 在 20 小时内，直接跳过不覆盖**。这样云端不会把你本地刚测好的结果刷成境外视角的残缺列表。

---

## 触发方式

| 方式 | 时机 | 说明 |
|---|---|---|
| `refresh.bat` | 你想刷就刷 | **推荐**，本地网络，结果最准 |
| `workflow_dispatch` | 手动点按钮 | Actions 页 → Run workflow |
| `push` | 推代码时 | 改了源列表或脚本自动跑 |
| `schedule` | 每天北京 04:00 | 兜底，本地 20h 内跑过会自动跳过 |

> cron 写的是 UTC：`0 20 * * *` = 北京次日 04:00。
> GitHub 的定时任务不精确，高峰期可能延迟 15–30 分钟，偶尔跳过。
> 仓库连续 60 天无 commit，schedule 会被自动停用（本项目每天有自动提交，不会触发）。

---

## 电视端配置

把下面任一地址填进壳的「设置 → 配置地址」：

**本地（最快，需先拷文件）**
```
file:///sdcard/Download/tvbox/config.json
```

**远程（无需任何文件）**
```
https://cdn.jsdelivr.net/gh/SothepOg/Myself-Config-TV@main/repo.json
```

`repo.json` 本身就是多仓格式，直接填它也认，会弹出源选择列表。

> 路径坑：Android 11+ 分区存储下根目录 `/sdcard/` 写入受限，优先用 `/sdcard/Download/tvbox/`。若读不到，依次换 `/storage/emulated/0/tvbox/`、`/sdcard/tvbox/`。

---

## 加源

编辑 `check.py` 顶部：

```python
# 手工补充的单仓直链
MANUAL = [
    ("名字", "https://example.com/config.json"),
]

# 公开聚合仓，自动收割里面的候选
SEEDS = [
    "https://raw.githubusercontent.com/xxx/yyy/main/output/多仓订阅.json",
]
```

改完跑 `refresh.bat` 即可。

---

## 访问加速

国内直连 `raw.githubusercontent.com` 常失败，优先用 jsDelivr：

```
https://cdn.jsdelivr.net/gh/SothepOg/Myself-Config-TV@main/repo.json
```

备用前缀：`https://gh-proxy.com/https://raw.githubusercontent.com/...`

> jsDelivr 对新提交有几分钟缓存延迟，刚 push 完打不开是正常的。

---

## APK 校验

装任何 TVBox 壳之前，先对着官方 SHA-256 验货：

```powershell
# 自动扫描全盘 apk 并校验
powershell -NoProfile -ExecutionPolicy Bypass -File .\usb\verify-apk.ps1

# 手动指定
powershell -NoProfile -ExecutionPolicy Bypass -File .\usb\verify-apk.ps1 `
  -Path "C:\path\to\xxx.apk" -Expect "官方sha256"
```

脚本内置了 FongMi 5.9.1 与 TVBoxOSC 20261111-1518 的官方指纹。

---

## 注意

- `config.json` / `repo.json` 必须是 **UTF-8 无 BOM**，带 BOM 会解析失败
- `refresh.bat` 必须是 **GBK/ANSI 编码**，存成 UTF-8 会让 cmd 把中文拆成乱码命令
- 源失效是常态，每周跑一次 `refresh.bat` 足够
- 电视端换壳时注意包名：不同壳之间配置地址要重填一次

---

## 常见问题

**Q：`git push` 报 `the receiving end does not support this repository's hash algorithm`**

仓库哈希算法不一致。本地 SHA-1，远程 SHA-256（GitHub 2026-12 起支持但仍是 preview）。该算法**不可互转**，只能删掉远程仓库重建时选 SHA-1，或本地用 `git init --object-format=sha256` 重建。

**Q：Action 显示成功但 `repo.json` 没变**

正常。要么本次测出的结果和上次一模一样（无 diff 就不提交），要么触发了 20 小时守卫被跳过。

**Q：`repo.json` 被刷成空列表**

已修。`check.py` 现在全部源失效时**保留原文件不动**并正常退出，不会覆盖。

**Q：本地和 CI 结果不一致**

正常，两边网络环境不同。以本地为准，CI 只是兜底。

**Q：`git push` 报 `! [rejected] main -> main (fetch first)`**

CI 抢先提交了。`refresh.bat` 里已内置处理：push 前先 `git fetch` + `git merge -X ours origin/main`，冲突时**保留本地结果**。

手动补：

```bash
git fetch origin
git merge -X ours --no-edit origin/main
git push
```

`-X ours` 是合并策略选项，意思是"冲突文件用当前分支（本地）的版本"，正好符合"本地网络检测更准"的原则。
