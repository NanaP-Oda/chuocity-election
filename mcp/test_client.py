"""MCP のクライアント（公式 SDK）から、全部の道具を 1 回ずつ呼んで確かめる。結果の例を TEST.md に書く

使い方（サーバーを先に起こしておく）
  python mcp/test_client.py http://127.0.0.1:8080/mcp [--md mcp/TEST.md]
"""
from __future__ import annotations

import argparse
import asyncio
import json
import time

from mcp import Client

CALLS = [
    ("search_members", {"query": "高橋", "limit": 5}),
    ("search_members", {"current_only": True, "faction": "公明", "limit": 3}),
    ("get_member", {"person_id": "P0001"}),
    ("search_bills", {"query": "補正予算", "divided_only": True, "limit": 3}),
    ("get_bill_votes", {"bill_id": "B000002"}),
    ("get_member_votes", {"person_id": "P0001", "choice": "反対", "limit": 5}),
    ("search_speeches", {"query": "保育園 待機", "limit": 3}),
    ("search_speeches", {"query": "防災", "person_id": "P0001", "date_from": "2024-01-01", "limit": 3}),
    ("get_speech", {"speech_id": "SP000014", "limit": 3}),
    ("get_pledges", {"person_id": "P0001", "election_id": "E2023", "limit": 3}),
    ("get_pledges", {"query": "子育て", "election_id": "E2023", "limit": 3}),
    ("get_member_speeches", {"person_id": "P0001", "kind": "一般質問", "period": "今の任期", "limit": 5}),
    ("get_member_speeches", {"person_id": "P0001", "kind": "委員会の質疑", "date_from": "2025-01-01", "limit": 3}),
    ("search_speeches", {"query": "資料要求", "include_procedural": True, "limit": 2}),
    ("get_ward_stats", {}),
    ("get_ward_stats", {"query": "0〜14歳 構成比", "area": "中央区", "population_scope": "総数", "year_from": 2016, "limit": 20}),
    ("get_ward_stats", {"query": "0〜14歳 構成比", "area": "23区", "population_scope": "総数", "latest_only": True, "limit": 23}),
    ("get_ward_stats", {"query": "人口", "area": "京橋 日本橋 月島", "latest_only": True, "limit": 6}),
    ("get_ward_stats", {"field": "暮らし"}),
    ("get_ward_stats", {"field": "暮らし", "query": "一般世帯数", "category": "単独世帯", "area": "23区", "latest_only": True, "limit": 23}),
    ("get_ward_stats", {"query": "待機児童", "area": "中央区"}),
    # 守りの確かめ（エラーになるのが正しい）
    ("get_member", {"person_id": "P0001'; DROP TABLE person;--"}),
    ("search_speeches", {"query": "あ" * 51}),
    ("search_members", {"limit": 1000}),
    ("search_speeches", {"query": "a b c d e f"}),
    ("get_member_speeches", {"person_id": "P0001", "period": "来期"}),
    ("get_ward_stats", {"area": "横浜市"}),
    ("get_ward_stats", {"field": "財政"}),
    ("get_ward_stats", {"category": "単独"}),
]


def short(x, n=1500):
    s = json.dumps(x, ensure_ascii=False, indent=1)
    return s if len(s) <= n else s[:n] + "\n…（以下略）"


async def main(url: str, md: str | None):
    out = []
    async with Client(url) as client:
        info = client.server_info
        tools = (await client.list_tools()).tools
        out.append(f"- サーバー: `{info.name}` {info.version}（{info.title}）")
        out.append(f"- 道具: {', '.join(t.name for t in tools)}")
        out.append(f"- 道具の注記（readOnlyHint）: {sorted({str(t.annotations.read_only_hint) for t in tools if t.annotations})}")
        print("\n".join(out))
        for name, args in CALLS:
            t0 = time.perf_counter()
            r = await client.call_tool(name, args)
            ms = (time.perf_counter() - t0) * 1000
            body = r.structured_content if r.structured_content is not None else [c.text for c in r.content if hasattr(c, "text")]
            if isinstance(body, dict) and "result" in body and len(body) == 1:
                body = body["result"]
            size = len(json.dumps(body, ensure_ascii=False).encode())
            if r.is_error:
                head = f"エラー（正しく断った）: {[c.text for c in r.content if hasattr(c, 'text')][0][:200]}"
            else:
                pg = body.get("paging") if isinstance(body, dict) else None
                head = (f"OK {ms:.0f} ms、{size:,} バイト、出典 {len(body.get('sources', []))} 件、"
                        f"注記 {'あり' if body.get('notice') else 'なし'}" + (f"、paging {pg}" if pg else ""))
            print(f"\n## {name} {json.dumps(args, ensure_ascii=False)[:120]}\n{head}")
            out.append(f"\n### `{name}` `{json.dumps(args, ensure_ascii=False)[:120]}`\n\n{head}\n")
            if not r.is_error:
                ex = dict(body)
                ex.pop("notice", None)
                for k in ("items", "sources", "decisions"):
                    if isinstance(ex.get(k), list) and len(ex[k]) > 2:
                        ex[k] = ex[k][:2] + [f"…ほか {len(ex[k]) - 2} 件"]
                out.append("```json\n" + short(ex) + "\n```")
    if md:
        with open(md, "a", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(out) + "\n")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("url")
    ap.add_argument("--md", default=None)
    a = ap.parse_args()
    asyncio.run(main(a.url, a.md))
