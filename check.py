# -*- coding: utf-8 -*-
"""
TVBox / 影视仓 源批量检测 + 多仓生成
-------------------------------------------------
用法:  python check.py
输入:  SEEDS 里的公开聚合仓 + MANUAL 里的单仓直链
输出:  repo.json   (TVBox 多仓格式, 只含当前可用的源)

要点:
  1. 中文域名自动转 punycode (饭太硬.top -> xn--sss604efuw.top)
  2. 低并发 + 随机间隔 + 失败重试, 避免被 WAF 当爬虫 (这是关键)
  3. 检测标准是"返回合法 json 且 sites 非空", 不只是能连上
  4. 本机网络跑最准; GitHub Actions 的 runner 在境外, 国内域名会误判
"""

import json
import os
import random
import re
import sys
import time
import datetime
import urllib.request
import urllib.error
import concurrent.futures
from urllib.parse import urlsplit, urlunsplit, quote

# CI 兜底模式: 本地 20 小时内刚更新过, 就不让云端覆盖
CI_MIN_AGE_HOURS = 20

# ---------------- 候选: 公开聚合仓 (多仓订阅) ----------------
SEEDS = [
    "https://raw.githubusercontent.com/Lightconer/tvbox-ysc-config/main/output/多仓订阅.json",
    "http://xmbjm.fh4u.org/dc.txt",
]

# ---------------- 手工补充的单仓直链 ----------------
MANUAL = [
    ("肥猫", "https://6296.kstore.vip/facat.json"),
    ("王二小", "https://d.kstore.dev/download/9280/wex.json"),
    ("老刘备", "https://raw.liucn.cc/box/m.json"),
    ("小马", "https://szyyds.cn/tv/x.json"),
    ("4K小盒子", "http://xhztv.top/4k.json"),
    ("小盒子单仓", "http://xhztv.top/xhz"),
    ("挺好分享多仓", "http://ztha.top/TVBox/GYCK.json"),
    ("饭太硬", "http://xn--sss604efuw.top/tv"),
]

UA = "okhttp/4.9.3"
TIMEOUT = 20
MAX_CANDIDATES = 80
WORKERS = 4          # 关键: 高了会被 WAF 拦
RETRY = 2


def norm_url(u):
    """中文域名 / 中文路径 -> 可请求的 ASCII URL"""
    p = urlsplit(u.strip())
    host = p.hostname or ""
    try:
        host_ascii = host.encode("idna").decode("ascii")
    except Exception:
        host_ascii = host
    netloc = host_ascii
    try:
        if p.port:
            netloc += ":%d" % p.port
    except ValueError:
        pass
    path = quote(p.path, safe="/%")
    query = quote(p.query, safe="=&%")
    return urlunsplit((p.scheme or "http", netloc, path, query, ""))


def strip_json_comments(text):
    """部分接口在 json 里塞 // 注释, 先剔掉"""
    text = text.lstrip("\ufeff")
    text = re.sub(r"^\s*//.*$", "", text, flags=re.MULTILINE)
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
    return text


def fetch(url, timeout=TIMEOUT):
    req = urllib.request.Request(
        norm_url(url),
        headers={
            "User-Agent": UA,
            "Accept": "application/json,text/plain,*/*",
            "Accept-Language": "zh-CN,zh;q=0.9",
        },
    )
    with urllib.request.urlopen(req, timeout=timeout) as r:
        raw = r.read()
    for enc in ("utf-8-sig", "utf-8", "gbk"):
        try:
            return raw.decode(enc)
        except UnicodeDecodeError:
            continue
    return raw.decode("utf-8", "ignore")


def loads(text):
    """宽松解析: 部分接口带非法控制字符"""
    try:
        return json.loads(text, strict=False)
    except json.JSONDecodeError:
        return json.loads(strip_json_comments(text), strict=False)


def try_fetch(url):
    last = None
    for i in range(RETRY):
        try:
            return fetch(url)
        except urllib.error.HTTPError as e:
            last = "HTTP %d" % e.code
            if 400 <= e.code < 500 and e.code not in (408, 429):
                break          # 确定性失败, 不重试
        except Exception as e:
            last = type(e).__name__
        time.sleep(random.uniform(0.4, 1.2))
    raise RuntimeError(last or "unknown")


def harvest():
    """从聚合仓收集候选 (name, url)"""
    cands, seen = [], set()
    for s in SEEDS:
        try:
            data = loads(try_fetch(s))
        except Exception as e:
            print("[seed fail] %s -> %s" % (s, e))
            continue
        items = data.get("urls") or []
        if not items:
            print("[seed skip] %s -> 不是多仓格式" % s)
            continue
        for it in items:
            u = (it.get("url") or "").strip()
            n = (it.get("name") or u)[:40]
            if not u:
                continue
            k = norm_url(u)
            if k in seen:
                continue
            seen.add(k)
            cands.append((n, u))
        print("[seed ok]   %s -> %d 条" % (s, len(items)))

    for n, u in MANUAL:
        k = norm_url(u)
        if k in seen:
            continue
        seen.add(k)
        cands.append((n, u))

    return cands[:MAX_CANDIDATES]


def probe(item):
    name, url = item
    t0 = time.time()
    try:
        body = try_fetch(url)
        data = loads(body)
    except Exception as e:
        print("[--] %-26s %s" % (name, e))
        return None

    sites = data.get("sites") or []
    if not sites:
        print("[--] %-26s 无 sites 字段 (可能是多仓)" % name)
        return None

    ms = int((time.time() - t0) * 1000)
    parses = data.get("parses") or []
    print("[ok] %-26s sites=%-4d parses=%-3d %dms" % (name, len(sites), len(parses), ms))
    return {"url": url, "name": "%s(%d站)" % (name, len(sites))}


def ci_should_skip():
    """云端 runner 在境外, 测国内源不准, 只做兜底。
    本地 20 小时内更新过就跳过, 避免把准的结果刷成不准的。"""
    if os.environ.get("CI") != "true":
        return False
    try:
        with open("repo.json", encoding="utf-8") as f:
            old = json.load(f)
        ts = old.get("updated_at")
        if not ts:
            return False
        dt = datetime.datetime.fromisoformat(ts.replace("Z", "+00:00"))
        age = (datetime.datetime.now(datetime.timezone.utc) - dt).total_seconds() / 3600
        if age < CI_MIN_AGE_HOURS:
            print("本地 %.1f 小时前刚更新过 -> 云端跳过, 保留原 repo.json" % age)
            return True
    except Exception:
        pass
    return False


def main():
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass

    print("=" * 64)
    print("TVBox 源检测")
    print("=" * 64)

    if ci_should_skip():
        return 0

    cands = harvest()
    print("\n候选 %d 个, 并发检测 (workers=%d)\n" % (len(cands), WORKERS))

    ok = []
    with concurrent.futures.ThreadPoolExecutor(WORKERS) as ex:
        for r in ex.map(probe, cands):
            if r:
                ok.append(r)

    def site_count(x):
        try:
            import re as _re
            m = _re.search(r"\((\d+)站\)", x["name"])
            return -int(m.group(1)) if m else 0
        except Exception:
            return 0

    ok.sort(key=site_count)

    print("\n" + "=" * 64)
    print("可用 %d/%d" % (len(ok), len(cands)))
    print("=" * 64)

    if not ok:
        # 关键: 全挂时绝不覆盖已有 repo.json, 避免 CI 把好文件刷成空的
        print("本次全部失效, 保留原 repo.json 不动")
        return 0

    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    with open("repo.json", "w", encoding="utf-8") as f:
        json.dump({"updated_at": stamp, "urls": ok}, f, ensure_ascii=False, indent=2)
    print("已写入 repo.json (%d 条, %s)" % (len(ok), stamp))
    return 0


if __name__ == "__main__":
    sys.exit(main())
