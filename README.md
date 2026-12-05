# Myself-Config-TV

自用的 TVBox / 影视仓 配置聚合仓。不打包 APK, 只维护"源清单", 电视端用原版壳 + 本地配置加载。

## 架构

```
电视 /sdcard/tvbox/config.json     主控 (file:// 加载, 永不失效)
   ├─ 本仓 repo.json (jsDelivr)    每天自动检测刷新
   ├─ 本仓 repo.json (raw)         备用通道
   ├─ file:///sdcard/tvbox/repo.json  本地缓存兜底
   └─ 饭太硬 / 肥猫               直连冗余
```

三层容错: 主控在本地不怕失效 → 自建仓每日筛源 → 直连源保底。

## 文件

| 文件 | 作用 |
|---|---|
| `config.json` | 电视端主控, 填到 TVBox 的"配置地址" |
| `check.py` | 批量检测源可用性, 输出 `repo.json` |
| `repo.json` | 检测产物, 电视实际读取的源列表 |
| `refresh.bat` | 一键: 本地检测 → push → adb 推到电视 |
| `.github/workflows/update.yml` | 每天 UTC 20:00 自动跑一次 |

## 日常使用

```bash
# 本地刷新 (推荐, 在本机网络下检测最准)
refresh.bat

# 或者分步
python check.py
git add repo.json && git commit -m "refresh" && git push
```

电视端路径: `file:///sdcard/tvbox/config.json`
若读不到, 依次换 `/sdcard/Download/tvbox/` → `/storage/emulated/0/tvbox/`。

## 加源

编辑 `check.py` 顶部的 `MANUAL` 列表, 加一行 `("名字", "地址")` 即可;
或者往 `SEEDS` 里加更多公开聚合仓, 让它自动收割。

## 访问加速

国内直连 `raw.githubusercontent.com` 常超时, 优先用 jsDelivr:

```
https://cdn.jsdelivr.net/gh/SothepOg/Myself-Config-TV@main/repo.json
```

推送后在 GitHub 仓库 Settings → Pages 开启 Pages, 可多一条 `*.github.io` 通道。

## 注意

- `config.json` 必须是 UTF-8 **无 BOM**, 带 BOM 会解析失败
- GitHub Actions 的 runner 在境外, 测国内源会误判; 以本地 `check.py` 结果为准
- 源失效是常态, 每周跑一次 `refresh.bat` 就够
