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
    ("get_candidates", {"person_id": "P0107"}),                                           # 12/28 B41：足した立候補予定者
    ("get_member", {"person_id": "P0101"}),                                               # 12/28 B41：現職でない立候補予定者の経歴
    ("get_pledges", {"person_id": "P0033", "limit": 50}),                                 # 12/28 B41：現職でない立候補予定者の公報の公約
    # 12/29 B45：今の議員ではないが、前の任期に議員だった立候補予定者（渡部 博年）。今の任期の記録と出ないこと
    ("get_member", {"person_id": "P0033"}),
    ("get_member_speeches", {"person_id": "P0033", "kind": "一般質問", "limit": 50}),
    ("get_member_speeches", {"person_id": "P0033", "period": "今の任期"}),
    ("get_member_votes", {"person_id": "P0033", "limit": 50}),
    ("get_expenses", {"person_id": "P0033"}),
    ("get_meetings", {"person_id": "P0033", "limit": 3}),
    ("get_bill_votes", {"bill_id": "B000161"}),                                           # 前の任期の議案：is_incumbent と注
    ("get_bill_votes", {"bill_id": "B000553"}),
    ("get_member_activities", {"person_id": "P0018", "verdict": "保留", "limit": 50}),    # しらす 夏の前任期の活動
    ("get_pledges", {"kind": "いま公開している政策", "limit": 50}),
    ("get_pledges", {"kind": "いま公開している政策", "person_id": "P0106"}),
    ("get_pledges", {"kind": "いま公開している政策", "query": "防災"}),
    ("search_members", {"query": "石川"}),
    ("get_member_speeches", {"person_id": "P0016", "kind": "一般質問", "limit": 10}),     # 12/28 B40：会議録がまだ無い質問
    ("get_member_votes", {"person_id": "P0024", "choice": "欠席", "limit": 1}),           # 12/28 B40：欠席は日数を先に
    ("get_pledges", {"person_id": "P0005", "election_id": "E2023", "limit": 50}),         # 12/28 B42：公約と、議会で取り上げた記録
    ("get_pledges", {"person_id": "P0015", "election_id": "E2023", "limit": 50}),         # 12/28 B42：当てはめない項目がある人
    ("get_pledges", {"person_id": "P0019", "limit": 50}),                                 # 12/28 B42：公報に公約の項目の一覧が無い人
    ("get_pledges", {"kind": "いま公開している政策", "person_id": "P0006"}),              # 12/28 B42：立候補しない旨を表明した人
    ("get_expenses", {"person_id": "P0021"}),                                             # 12/28 B40：名前の突き合わせが推定の行
    ("get_member", {"person_id": "P0024"}),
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
    # 12/15 KH3：昼夜間人口・地価・交通・施設・安全・防災・財政・投票率
    ("get_ward_stats", {"field": "昼夜間人口"}),
    ("get_ward_stats", {"field": "昼夜間人口", "query": "昼夜間人口比率", "category": "総数", "area": "23区", "latest_only": True, "limit": 23}),
    ("get_ward_stats", {"field": "昼夜間人口", "query": "昼間人口", "area": "銀座", "limit": 8}),
    ("get_ward_stats", {"field": "地価", "query": "平均価格", "category": "商業地", "area": "中央区 区部", "latest_only": True}),
    ("get_ward_stats", {"field": "交通", "catalog": True, "query": "BRT"}),
    ("get_ward_stats", {"field": "交通", "query": "乗降人員", "area": "中央区", "latest_only": True, "limit": 5}),
    ("get_ward_stats", {"field": "施設", "query": "病院数", "area": "中央区", "latest_only": True, "limit": 5}),
    ("get_ward_stats", {"field": "安全防災", "query": "刑法犯", "category": "総数", "area": "京橋 日本橋 月島", "latest_only": True}),
    ("get_ward_stats", {"field": "安全・防災", "query": "刑法犯", "category": "総数", "area": "中央区", "year_from": 2025}),
    ("get_ward_stats", {"field": "財政", "query": "地方債現在高", "area": "中央区", "limit": 6}),
    ("get_ward_stats", {"field": "財政", "query": "性質別歳出決算額", "category": "扶助費", "area": "23区", "latest_only": True, "limit": 23}),
    ("get_ward_stats", {"field": "投票率", "query": "投票率", "category": "総数", "area": "第1投票区", "limit": 6}),
    ("get_ward_stats", {"field": "投票率", "query": "中央区長選挙 投票率", "category": "総数", "area": "中央区", "limit": 10}),
    ("get_ward_facilities", {}),
    ("get_ward_facilities", {"field": "施設", "kind": "小学校 中学校", "chiiki": "月島", "limit": 5}),
    ("get_ward_facilities", {"field": "安全・防災", "kind": "指定緊急避難場所", "query": "晴海", "limit": 3}),
    ("get_ward_facilities", {"field": "地価", "query": "銀座", "limit": 2}),
    ("get_ward_facilities", {"field": "投票率", "limit": 3}),
    ("get_ward_facilities", {"query": "聖路加", "limit": 3}),
    # 12/15 KH3 の検証の直し：空白を含む区分・区議選の値・23区が全部同じ値の順位・地域の無い種類
    ("get_ward_stats", {"field": "地価", "category": "標準地 中央5-18（商業地）", "limit": 4}),
    ("get_ward_stats", {"field": "昼夜間人口", "category": "G 情報通信業", "area": "中央区", "latest_only": True, "limit": 4}),
    ("get_ward_stats", {"field": "投票率", "query": "中央区議会議員選挙 投票率", "area": "中央区", "category": "総数", "limit": 6}),
    ("get_ward_stats", {"field": "投票率", "query": "中央区議会議員選挙 投票率", "category": "女", "limit": 4}),
    ("get_ward_stats", {"field": "安全・防災", "query": "火災 林野", "area": "中央区", "latest_only": True, "limit": 3}),
    ("get_ward_facilities", {"kind": "鉄道駅", "query": "月島", "limit": 3}),
    # 守りの確かめ（エラーになるのが正しい）
    ("get_member", {"person_id": "P0001'; DROP TABLE person;--"}),
    ("search_speeches", {"query": "あ" * 51}),
    ("search_members", {"limit": 1000}),
    ("search_speeches", {"query": "a b c d e f"}),
    ("get_member_speeches", {"person_id": "P0001", "period": "来期"}),
    ("get_ward_stats", {"area": "横浜市"}),
    ("get_ward_stats", {"field": "福祉"}),
    ("get_ward_stats", {"category": "単独"}),
    ("get_ward_stats", {"field": "昼夜間人口", "query": "昼間人口", "area": "中央区", "year_from": 2025, "year_to": 2025}),
    ("get_ward_stats", {"query": "BRT 利用者数"}),
    ("get_ward_stats", {"population_scope": "法人"}),
    ("get_ward_facilities", {"kind": "コンビニ"}),
    ("get_ward_facilities", {"field": "財政"}),
    ("get_ward_facilities", {"kind": "小学校", "query": "横浜"}),
    ("get_ward_stats", {"field": "財政", "query": "財政力指数", "area": "区部"}),
    ("get_ward_facilities", {"kind": "鉄道駅", "chiiki": "月島"}),
    # 請願と紹介議員・立候補予定者（12/15）
    ("get_member_petitions", {"person_id": "P0008", "limit": 3}),
    ("get_member_petitions", {"person_id": "P0005", "term": "それより前", "limit": 2}),
    ("get_member_petitions", {"person_id": "P0006"}),
    ("get_member_petitions", {"person_id": "P0002"}),
    ("get_member_petitions", {"query": "図書館", "limit": 3}),
    ("get_member_petitions", {"term": "今の任期", "limit": 2}),
    ("get_bill_votes", {"bill_id": "B000796"}),
    ("get_candidates", {}),
    ("get_candidates", {"election": "区長選"}),
    ("get_candidates", {"party": "公明"}),
    ("get_candidates", {"party": "立憲"}),
    ("get_candidates", {"person_id": "P0013"}),
    ("get_candidates", {"person_id": "P0001"}),
    ("get_candidates", {"party": "存在しない党"}),
    # 12/15 検証の直し（SCK）：現職でない人の在職（P0033 は前の任期 0）・絞り込んだ件数 matched・公明の注記・区長選の election
    ("get_member_petitions", {"person_id": "P0033"}),
    ("get_member_petitions", {"person_id": "P0035"}),
    ("get_member_petitions", {"person_id": "P0008", "term": "今の任期", "limit": 2}),
    ("get_candidates", {"party": "公明党", "election": "区議選"}),
    ("get_candidates", {"person_id": "P0026"}),
    # 12/15 夜（WEB2 の統合）：公明党の第4次公認・都営地下鉄の各駅乗降人員（2025年度）・都営バス GTFS-JP（系統・停留所）
    ("get_candidates", {"person_id": "P0016"}),
    ("get_candidates", {"party": "公明党", "election": "区長選"}),
    ("get_ward_stats", {"field": "交通", "query": "都営地下鉄の各駅乗降人員", "category": "都営地下鉄・浅草線・東銀座駅"}),
    ("get_ward_stats", {"field": "交通", "query": "都営地下鉄の各駅乗降人員 乗車人員", "limit": 3}),
    ("get_ward_facilities", {"field": "交通", "kind": "バスの系統", "query": "都営バス", "limit": 3}),
    ("get_ward_facilities", {"field": "交通", "kind": "路線バス停留所", "query": "はるみらい"}),
    ("get_ward_facilities", {"field": "交通", "kind": "バスの系統", "query": "深夜13"}),
    # 12/15 夜 §39 への検証の直し（RTV）：名前が違う同じ停留所・数寄屋橋の位置・出典の license（CC BY 4.0）・公明党の主な出典
    ("get_ward_facilities", {"field": "交通", "kind": "路線バス停留所", "query": "山九本社前"}),
    ("get_ward_facilities", {"field": "交通", "kind": "路線バス停留所", "query": "数寄屋橋"}),
    ("get_candidates", {"party": "公明党"}),
    ("get_member_petitions", {"person_id": "X1"}),
    ("get_member_petitions", {"person_id": "P9999"}),
    ("get_member_petitions", {"term": "来期"}),
    ("get_candidates", {"election": "都議選"}),
    ("get_candidates", {"person_id": "P9999"}),
    # 12/16 RBK（§43 RB への検証の直し）：議会の外の活動（サイトの「その他の活動」と同じ数）・前任期の役職と委員会の幅の根拠
    ("get_member_activities", {"person_id": "P0016", "limit": 3}),
    ("get_member_activities", {"person_id": "P0020", "verdict": "すべて", "limit": 5}),
    ("get_member_activities", {"person_id": "P0027", "verdict": "保留", "year": 2022, "limit": 5}),
    ("get_member_activities", {"person_id": "P0001", "verdict": "参考（本業）", "limit": 3}),
    ("get_member", {"person_id": "P0016"}),
    ("get_member_activities", {"person_id": "P9999"}),
    ("get_member_activities", {"person_id": "P0016", "verdict": "全部"}),
    # 12/16 §45 の残り（R46）：二瓶文徳の 2 行を P0035 にまとめた（P0045 は id_redirect。呼ぶと行き先を添えて断る）・取得の範囲に method を出さない
    ("get_member", {"person_id": "P0035"}),
    ("get_member_petitions", {"person_id": "P0045"}),
    ("get_member_activities", {"person_id": "P0012", "limit": 1}),
    # 12/16 R46K（§46 への検証の直し）：まとめた ID は公約・発言の検索でも断る・二瓶（会議録の表記）で P0035 が引ける
    ("get_pledges", {"person_id": "P0045"}),
    ("search_speeches", {"query": "防災", "person_id": "P0045"}),
    ("search_members", {"query": "二瓶"}),
    # 12/16 R49（運営者の判断）：議長の在任中に議長として行った公務を数える（P0027 の 4 件を参考（公務）から数えるに。50 → 54）
    ("get_member_activities", {"person_id": "P0027", "verdict": "参考（公務）"}),
    ("get_member_activities", {"person_id": "P0027", "verdict": "数える", "year": 2026, "limit": 50}),
    ("get_member_activities", {"person_id": "P0027", "verdict": "数える", "year": 2026, "limit": 50, "offset": 50}),      # 12/31 B52：AC006391 が 52 件目に移った
    # 1/1 B55：2027 年の活動（年をまたいだ初めての回）。年ごとの数に 2027 が出て、和が計と同じ
    ("get_member_activities", {"person_id": "P0027", "verdict": "数える", "year": 2027}),
    ("get_member_activities", {"person_id": "P0009", "verdict": "すべて", "year": 2027}),
    ("get_member_activities", {"person_id": "P0003", "verdict": "数える", "year": 2027}),      # 1/1 B56
    ("get_member_activities", {"person_id": "P0016", "verdict": "数える", "year": 2027}),
    ("get_member", {"person_id": "P0027"}),
    # 12/16 R50（note 3 人と選挙ドットコム内ブログ P0025 の本文を読んだ）：第3版で数えた数 P0012 133→135・P0025 58→59・P0002 94・P0003 943
    ("get_member", {"person_id": "P0012"}),
    ("get_member_activities", {"person_id": "P0002", "limit": 1}),
    ("get_member_activities", {"person_id": "P0003", "limit": 1}),
    # 12/16 B8 で P0025 の 2023 年の数える は 51 件、12/16 B8K で 61 件（AC001752 は 2023-03-17 で一番古い）。51 件目からを読む
    # 12/18 B13 で 80 件（AC001752 は 80 件目）。61 件目からを読む
    ("get_member_activities", {"person_id": "P0025", "verdict": "数える", "year": 2023, "offset": 67}),   # 12/24 B33：第7版で 82 件（AC001752 は 82 件目）。12/31 B54：87 件（87 件目）
    # 12/16 R50K（§50 への検証の直し）：P0012 135→136（要望書の提出は調査と同じ件・日付が以前だけの区民相談 2 を数える）、
    # P0005 196→195（題名と日付だけの AC001479 を保留）
    ("get_member_activities", {"person_id": "P0005", "verdict": "保留", "year": 2024, "limit": 50}),
    # 12/16 B8（X の 12/15 夕〜12/16 の取得を統合。第3版）：P0025 59→180・P0026 4→27・P0027 54→178・P0029 0→101・P0030 81→91
    # 12/16 B8K（§52 への検証の直し。1 人 1 日 1 件を外した・分けた 3・判定の直し 8）：P0025 199・P0026 29・P0027 194・P0029 104・P0030 90
    ("get_member", {"person_id": "P0025"}),
    ("get_member", {"person_id": "P0026"}),
    ("get_member", {"person_id": "P0029"}),
    ("get_member", {"person_id": "P0030"}),
    ("get_member_activities", {"person_id": "P0026", "verdict": "数える", "year": 2025, "limit": 50}),
    ("get_member_activities", {"person_id": "P0029", "verdict": "数える", "year": 2025, "limit": 50}),
    ("get_member_activities", {"person_id": "P0030", "limit": 1}),
    # 12/17 B9（X の 12/17 朝の取得を統合。P0030 2026-02-02〜2026-07-29。第3版・1 人 1 日 1 件は当てない）：P0030 90→95。
    # 2026 年の数える 16 件に新しい 5（衆院選2026・下野市議選2026 の応援・水の消防ページェント・区政報告会・ラジオ体操会）
    ("get_member_activities", {"person_id": "P0030", "verdict": "数える", "year": 2026, "limit": 50}),
    # 12/17 B10（X の 12/17 昼の取得を統合。P0030 2025-01-13〜2026-02-02・P0027 2025-03-05〜2025-05-04。第3版）：P0027 194→214・P0030 95→110。
    # P0030 の 2025 年の数える 16 件に新しい 12、2026 年は 16→19。P0027 の 2025 年の数える 96 件（51 件目から。新しい 20 は 3〜5 月で後ろの方）
    ("get_member_activities", {"person_id": "P0030", "verdict": "数える", "year": 2025, "limit": 50}),
    ("get_member_activities", {"person_id": "P0027", "verdict": "数える", "year": 2025, "limit": 50, "offset": 100}),
    # 12/17 B11（X の 12/17 午後の取得を統合。P0030 2024-07-10〜2025-01-13・P0027 2025-02-14〜2025-03-05。第3版）：P0027 214→219・P0030 110→118。
    # P0030 の 2024 年の数える 42→50 件（新しい 8）。P0027 の 2025 年の数える 96→101 件（新しい日付の古い 5 は 97〜101 件目。101 件目は次の呼び出し）
    ("get_member_activities", {"person_id": "P0030", "verdict": "数える", "year": 2024, "limit": 50}),
    ("get_member_activities", {"person_id": "P0027", "verdict": "数える", "year": 2025, "limit": 50, "offset": 150}),
    # 12/18 B12（運営者 12/18：招かれた催し・観覧としての来場も数える。数え方の第4版 RV0006）：第3版の H_SHITEKI の保留 38 を数えるに。
    # P0003 943→951・P0004 101→105・P0005 195→196・P0012 136→144・P0013 357→358・P0014 52→55・P0025 199→206・P0027 219→224・P0030 118→119、計 4,232。
    # AC007326 は AC007428 にまとめた（id_redirect）。P0025 の 2024 年の数える（箱根駅伝・GINZA SKY WALK・東をどり など）
    ("get_member_activities", {"person_id": "P0025", "verdict": "数える", "year": 2024, "limit": 50}),
    ("get_member_activities", {"person_id": "P0025", "verdict": "数える", "year": 2024, "limit": 50, "offset": 50}),
    ("get_member_activities", {"person_id": "P0014", "verdict": "数える", "limit": 50}),
    # 12/18 B13（運営者 12/18 08:49：地域や団体の催し・集まりに出向いたこと自体を数える。数え方の第5版 RV0007）：第4版の保留 567 を数えるに。
    # 計 4,232→4,799（P0003 951→1086・P0013 358→483・P0025 206→299・P0027 224→258・P0030 119→142 など 22 人）。
    # P0025 の 2024 年の数える は 120 件（B12 の AC006592 は 119 件目）。P0013 の数えた数
    ("get_member_activities", {"person_id": "P0025", "verdict": "数える", "year": 2024, "limit": 50, "offset": 100}),
    ("get_member", {"person_id": "P0013"}),
    ("get_member_activities", {"person_id": "P0013", "verdict": "数える", "year": 2025, "limit": 50}),
    # 12/18 B14（X の 12/18 の取得を統合。P0030 2023-05-01〜2024-07-10・P0027 2023-10-26〜2025-02-14。第5版）：P0027 258→493・P0030 142→151。
    # P0030 は今の任期の X を読み終えた（X の範囲はどれも 確認済み）。P0030 の 2023 年の数える 42 件に B14 の 5、2024 年は 60→64。
    # P0027 の 2024 年の数える 173 件はどれも B14 の活動。2025 年は 113→129（新しい 16 は 2025-01-03〜02-08 で 114〜129 件目）
    ("get_member_activities", {"person_id": "P0030", "verdict": "数える", "year": 2023, "limit": 50}),
    ("get_member_activities", {"person_id": "P0027", "verdict": "数える", "year": 2024, "limit": 50}),
    ("get_member_activities", {"person_id": "P0027", "verdict": "数える", "year": 2024, "limit": 50, "offset": 150}),
    # 12/18 B16（X の 12/18 午後の取得を統合。P0027 2023-05-01〜2023-10-26・元の議員 P0007 2024-10-14〜2025-06-13。第5版）：P0027 493→570・P0007 0→100。
    # P0027 は今の任期の X を読み終えた（X の範囲はどれも 確認済み）。2023 年の数える 50→127（101〜127 件目は 2023-05〜06 の B16 の活動とブログの行）。
    # 参考（公務）に 2023 年の委員会の視察 2（AC007834・AC007891）。P0007 は元の議員（任期の行・議員のページは無い）で、在任の 2025-06-13 までの活動だけ
    ("get_member_activities", {"person_id": "P0027", "verdict": "数える", "year": 2023, "limit": 50, "offset": 100}),
    ("get_member", {"person_id": "P0007"}),
    ("get_member_activities", {"person_id": "P0007", "verdict": "すべて", "limit": 50}),
    ("get_member_activities", {"person_id": "P0007", "verdict": "数える", "year": 2025, "limit": 50}),
    # 12/18 B15（MAYOR：中央区長選挙と今の区長の任期の記録）：区長の道具・区長の絞り込み・区長は議員の道具に出ない（議員の数は r20261218rd と同じ）
    ("get_mayor", {}),
    ("get_mayor", {"term": "2期目"}),
    ("get_mayor_elections", {}),
    ("get_mayor_elections", {"year": 2023}),
    ("get_mayor_elections", {"year": 2019}),
    ("search_speeches", {"query": "築地", "speaker": "区長", "limit": 5}),
    ("search_bills", {"submitter": "区長", "divided_only": True, "limit": 5}),
    ("search_bills", {"submitter": "区長", "limit": 1}),
    ("get_pledges", {"election_id": "E2023K", "limit": 20}),
    ("get_candidates", {"election": "区長選", "party": ""}),
    ("search_members", {"current_only": True, "limit": 50}),
    ("search_members", {"query": "山本", "limit": 20}),
    ("get_bill_votes", {"bill_id": "B000553"}),
    ("get_member_votes", {"person_id": "P0001", "limit": 1}),
    ("get_member", {"person_id": "P0089"}),
    ("get_member_votes", {"person_id": "P0089"}),
    ("get_member_speeches", {"person_id": "P0091"}),
    ("search_speeches", {"query": "築地", "person_id": "P0089"}),
    ("get_mayor", {"term": "3期目"}),
    ("get_mayor_elections", {"year": 2020}),
    # 12/18 B17（運営者 12/18 17:32：家族として出た行事・家族の用事は数えない。数え方の第6版 RV0008）：第5版の数える 12 を数えないに。
    # 12/21 B23（X の 12/21 の新しいポスト。第6版）：計 5,208→5,234（P0001 317→318・P0003 1085→1101・P0004 106→107・P0005 204→205・P0010 66→67・P0016 224→226・P0025 299→301・P0027 570→572）
    # 12/21 B24（X の 12/21 12:17 の新しいポスト。第6版）：計 5,234→5,235（P0003 1101→1102。12-21 の朝の街頭）
    # 12/22 B26（X の 12/22 12:17 の新しいポスト。第6版）：計 5,235→5,237（P0002 106→107〈12-21 に本人が開いた催し〉・P0011 110→111〈12-22 の朝の街頭〉）
    # 12/23 B30（X の 12/23 12:17 の新しいポスト。第6版）：計 5,237→5,240（P0003 1102→1103。12-22 の朝の街頭・P0025 301→303。12-22 の区民相談 2 件）
    # 12/24 B32（X の 12/24 12:17 の新しいポスト。第6版）：計 5,240→5,243（P0003 1103→1104。12-24 の朝の街頭・P0010 67→68。12-20 の餅つき・P0013 483→484。感謝状の贈呈）
    # 計 5,220→5,208（P0002 107→106・P0003 1086→1085・元の議員 P0007 100→95・P0012 164→160・P0030 151→150）。P0007 の 2025 年の数える 77→73
    ("get_member_activities", {"person_id": "P0007", "verdict": "数えない", "limit": 50}),
    ("get_member_activities", {"person_id": "P0012", "verdict": "数えない", "limit": 50}),
    # 12/24 B33（講演・勉強会・視察・ボランティア・町を歩いて回る活動を数える。数え方の第7版 RV0009）：計 5,243→5,924。第6版の保留 681 を数えるに・38 を参考（公務）に。
    # 一覧に要約（summary。人 × 活動に 1 つ。参考（本業）は null）。種類「公務の視察・見学」は「視察・見学」と出す。P0029 の党の街頭演説（本人が演説・ビラ配りをした物）も数える
    ("get_member_activities", {"person_id": "P0029", "verdict": "数える", "year": 2023, "limit": 50}),
    ("get_member_activities", {"person_id": "P0019", "limit": 50}),
    ("get_member_activities", {"person_id": "P0018", "verdict": "すべて", "limit": 50}),
    ("get_member_activities", {"person_id": "P0006", "verdict": "参考（公務）", "limit": 50}),
    ("get_member_activities", {"person_id": "P0003", "verdict": "数える", "year": 2025, "limit": 50, "offset": 100}),   # 12/25 B34：要約の選び方
    ("get_member_activities", {"person_id": "P0003", "verdict": "数える", "year": 2024, "limit": 50, "offset": 50}),   # 12/27 B36：要約の次の候補
    ("get_rules", {"topic": "活動の数え方", "version": "RV0008"}),
    # 12/28 B39（来訪・面会などと、行われている最中の本人の発信がある行事を数える。数え方の第8版 RV0010）：計 5,936→6,076。前の版（第7版 RV0009）の判定も引ける
    ("get_rules", {"topic": "活動の数え方", "version": "RV0009"}),
    ("get_member_activities", {"person_id": "P0021", "verdict": "数える", "year": 2025, "limit": 50}),
    ("get_member", {"person_id": "P0002"}),
    # 12/18 B18（運営者 12/18 19:59「MCPであらゆる情報読めるようにしておいてね。」）：サイトと配布データの中身を全部 MCP から。
    # 会派・政党・委員会・会議と出欠・会期・政務活動費・区議会議員選挙・発信媒体の数・数え方とサイトの説明、と既存の道具の足し
    ("get_orgs", {"kind": "会派", "current_only": True, "limit": 50}),
    ("get_orgs", {"org_id": "O0027", "limit": 50}),
    ("get_orgs", {"org_id": "O0005"}),
    ("get_orgs", {"query": "自民", "limit": 5}),
    ("get_committees", {}),
    ("get_committees", {"committee_id": "CM0001", "limit": 50}),
    ("get_meetings", {"limit": 3}),
    ("get_meetings", {"meeting_id": "M0014"}),
    ("get_meetings", {"person_id": "P0001", "limit": 3}),
    ("get_meetings", {"committee_id": "CM0001", "date_from": "2025-01-01", "limit": 3}),
    ("get_sessions", {}),
    # 12/30 B50：前任期の会派の所属の幅を、区議会だよりの議員の一覧で狭めた（賛成（会派は不確定）の 88 が確定に。賛否の値は同じ）
    ("get_bill_votes", {"bill_id": "B000086"}),
    ("get_bill_votes", {"bill_id": "B000396"}),
    ("get_bill_votes", {"bill_id": "B000184"}),
    ("get_member", {"person_id": "P0028"}),
    # 12/29 B49：区議会だよりの第2段（無所属の賛否・改革の会・出典の号の面・会派の態度の要旨・会派の役職の幅）
    ("get_bill_votes", {"bill_id": "B000091"}),
    ("get_bill_votes", {"bill_id": "B000794"}),
    ("get_bill_votes", {"bill_id": "B000223"}),
    ("get_orgs", {"org_id": "O0049", "limit": 3}),
    ("get_orgs", {"org_id": "O0014", "limit": 3}),
    ("get_orgs", {"org_id": "O0011", "limit": 3}),
    ("get_member", {"person_id": "P0004"}),
    # 12/29 B48：区議会だより・令和8年第四回定例会・会派の幹事長
    ("get_sessions", {"newsletters": True, "limit": 50}),
    ("get_sessions", {"newsletters": True, "year": 2027}),
    ("search_bills", {"query": "指定管理者", "year": 2026, "divided_only": True}),
    ("get_bill_votes", {"bill_id": "B000807"}),
    ("get_bill_votes", {"bill_id": "B000810"}),
    ("get_orgs", {"org_id": "O0002", "limit": 3}),
    ("get_orgs", {"org_id": "O0008", "limit": 3}),
    ("get_member_votes", {"person_id": "P0007"}),
    ("get_member_votes", {"person_id": "P0030", "choice": "反対", "year": 2026}),
    ("get_expenses", {"person_id": "P0001"}),
    ("get_expenses", {"person_id": "P0008", "limit": 3}),
    ("get_expenses", {"fiscal_year": 2024, "limit": 3}),
    ("get_elections", {}),
    ("get_elections", {"year": 2019}),
    ("get_elections", {"election_id": "E2023"}),
    ("get_media_stats", {"person_id": "P0002", "limit": 5}),
    ("get_rules", {}),
    ("get_rules", {"topic": "活動の数え方"}),
    ("get_rules", {"topic": "活動の数え方", "version": "RV0007"}),
    ("get_rules", {"topic": "発言の数え方"}),
    ("get_rules", {"topic": "このサイトについて"}),
    ("get_rules", {"topic": "出典を確認できた範囲"}),
    ("get_rules", {"topic": "分類のタグ", "limit": 5}),
    ("get_rules", {"topic": "列のライセンス"}),
    ("get_rules", {"topic": "訂正"}),
    ("get_member", {"person_id": "P0001"}),
    ("get_bill_votes", {"bill_id": "B000002"}),
    ("get_pledges", {"person_id": "P0001", "limit": 50}),
    ("search_speeches", {"query": "", "speaker": "区長", "limit": 3}),
    # 守りの確かめ（B18。断るのが正しい）
    ("get_orgs", {"org_id": "O9999"}),
    ("get_orgs", {"org_id": "X1"}),
    ("get_committees", {"committee_id": "CM9999"}),
    ("get_meetings", {"meeting_id": "M99999"}),
    ("get_meetings", {"status": "欠席"}),
    ("get_meetings", {"person_id": "P0045"}),
    ("get_meetings", {"person_id": "P0089"}),
    ("get_expenses", {"person_id": "P0001", "org_id": "O0027"}),
    ("get_elections", {"election_id": "E2023K"}),
    ("get_media_stats", {"person_id": "P0089"}),
    ("get_rules", {"version": "RV0007"}),
    ("get_rules", {"topic": "活動の数え方", "version": "RV9999"}),
    ("search_speeches", {"query": ""}),
    # 12/20 B21：次の選挙への本人の表明（P0006 の 立候補しない。政党の発表 get_candidates の items には入れず、注記で知らせる）
    ("get_member", {"person_id": "P0006"}),
    ("get_candidates", {"person_id": "P0006"}),
]

# 断るべき呼び出しのうち、断りの文に行き先の ID を添えるもの（12/16 R46K）。断らない・行き先が無いと NG
MUST_REDIRECT = {("get_member_petitions", "P0045"): "P0035", ("get_pledges", "P0045"): "P0035", ("search_speeches", "P0045"): "P0035",
                 # 12/18 B15：区長・区長選の候補者は議員の道具で断り、区長の道具に案内する
                 ("get_member", "P0089"): "get_mayor", ("get_member_votes", "P0089"): "get_mayor", ("get_member_speeches", "P0091"): "get_mayor",
                 ("search_speeches", "P0089"): "区長",
                 # 12/18 B18
                 ("get_meetings", "P0045"): "P0035", ("get_meetings", "P0089"): "get_mayor", ("get_media_stats", "P0089"): "get_mayor",
                 ("get_elections", "E2023K"): "get_mayor_elections"}

# 数の確かめ（12/16 RBK）。合わなければ最後に NG を出して終わりのコードを 1 に
# 12/17 B10 の新しい数える（P0027 20・P0030 の 2025 年 12）
P0027_B10_COUNTED = {"AC007328", "AC007330", "AC007332", "AC007333", "AC007334", "AC007335", "AC007342", "AC007343", "AC007347", "AC007348",
                     "AC007351", "AC007352", "AC007353", "AC007354", "AC007355", "AC007356", "AC007359", "AC007361", "AC007367", "AC007369"}
P0030_B10_COUNTED_2025 = {"AC007370", "AC007371", "AC007373", "AC007374", "AC007380", "AC007388", "AC007394", "AC007395", "AC007396",
                          "AC007400", "AC007405", "AC007414"}
# 12/17 B11 の新しい数える（P0027 5〈2025-02-15〜03-02。一覧は日付の新しい順で、2025 年の 97〜101 件目〉・P0030 8〈すべて 2024 年〉）
P0027_B11_COUNTED = {"AC007422", "AC007425", "AC007426", "AC007428", "AC007429"}
P0030_B11_COUNTED_2024 = {"AC007432", "AC007443", "AC007448", "AC007451", "AC007452", "AC007455", "AC007456", "AC007465"}
# 12/18 B12 の第4版で数えるにしたもの（人ごと。理由は「招かれて訪れた催し」か「区内で開かれた学校・地域の催しへの来場」で始まる）
B12_INV = "招かれて訪れた催しのため、件数に含めています。"
B12_LOC = "区内で開かれた学校・地域の催しへの来場のため、件数に含めています。"
P0027_B12_COUNTED_2025 = {"AC007360", "AC007421", "AC007423", "AC007424"}
P0025_B12_COUNTED_2024 = {"AC006592", "AC006643", "AC006644", "AC006658"}
P0014_B12_COUNTED = {"AC005790", "AC005819", "AC005821"}
# 12/18 B13 の第5版で数えるにしたもの（理由は「集まりへの出席」か「催し・集まりへの参加・来場」で始まる）
B13_G = "地域や団体の総会・懇親会などの集まりへの出席のため、件数に含めています。"
B13_E = "地域や団体の催し・集まりへの参加・来場のため、件数に含めています。"
# P0027 の 2025 年の数える 113 件のうち 101〜113 件目（offset 100。2025-02-14〜03-06 ごろ。B10 の古い 5・B11 の 5・B12 の 3）。
# 12/18 B14 で 129 件になり、offset 100 の一覧はこの 13 と P0027_B14_COUNTED_2025 の 16
P0027_2025_TAIL = {"AC007342", "AC007333", "AC007332", "AC007330", "AC007328", "AC007429", "AC007428", "AC007426",
                   "AC007425", "AC007424", "AC007423", "AC007422", "AC007421"}
# 12/18 B14 の新しい数える（P0030 の 2023 年 5・2024 年 4。P0027 の 2025 年 16〈2025-01-03〜02-08。2025 年の 114〜129 件目〉）
P0027_B16 = (lambda i: "AC007793" <= i["activity_id"] <= "AC007895")   # 12/18 B16 の P0027 の新しい活動
P0007_LAST_DAY = "2025-06-13"   # 12/18 B16：元の議員 P0007 の区議会議員の在任の終わり（この日より後の活動は無い）
P0030_B14_COUNTED_2023 = {"AC007771", "AC007774", "AC007776", "AC007777"}   # 12/18 B17：AC007770（帰省の折の区外の祭り）は第6版で数えない
P0030_B14_COUNTED_2024 = {"AC007783", "AC007785", "AC007789", "AC007791"}
P0027_B14_COUNTED_2025 = {"AC007746", "AC007747", "AC007748", "AC007750", "AC007751", "AC007753", "AC007754", "AC007757",
                          "AC007758", "AC007759", "AC007760", "AC007761", "AC007764", "AC007765", "AC007766", "AC007767"}
RUBRIC_ID, RUBRIC_LABEL = "RV0010", "暫定版 第8版・2026年12月"


def years_ok(b) -> bool:
    """議会の外の活動：年ごとの数（判定ごと・種類ごと）の和が計と同じで、どの年も years にある"""
    m = b["summary"]; ys = {str(y) for y in m["years"]}
    return (all(sum(x["by_year"].values()) == x["total"] and set(x["by_year"]) <= ys for x in m["by_verdict"] + m["counted_by_kind"])
            and sum(x["total"] for x in m["by_verdict"]) == m["total_judged"] and sum(x["total"] for x in m["counted_by_kind"]) == m["total_counted"])

# 12/18 B17 の第6版で数えないにしたもの（理由は「家族として出た行事・家族の用事」で始まる）
B17_FAM = "家族として出た行事・家族の用事のため、件数に含めていません。"
P0007_B17_FAM = {"AC007898", "AC007921", "AC007972", "AC008041", "AC008057"}
P0012_B17_FAM = {"AC004932", "AC004983", "AC005041", "AC005106"}


def b33(b):
    """12/24 B33：どの行にも要約の欄があり、参考（本業）は null、種類は「公務の視察・見学」と出さない。注に第7版の種類と要約の説明"""
    return (all("summary" in i and i["kind"] != "公務の視察・見学" and (i["verdict"] != "参考（本業）" or i["summary"] is None) for i in b["items"])
            and all(k["kind"] != "公務の視察・見学" for k in b["summary"]["counted_by_kind"])
            and any("講演会・勉強会・研修など" in n for n in b["notes"]) and any(n.startswith("summary は") for n in b["notes"])
            and not any("講演・研修、審議会" in n for n in b["notes"]))


B39_MEN = "来訪・面会・打合せ・意見交換・聞き取りなどのため、件数に含めています。"
B39_NOW = "行われている最中の本人の発信があるため、件数に含めています。発信に、本人が参加・出席したとの記載はありません。"


def b39(b):
    """12/28 B39：行われている最中の発信で数えた活動は、理由にその旨があり、役割は 不明。注に第8版の決まり。保留の説明に来訪・面会が残っていない"""
    return (all(i["verdict"] == "数える" and i["role"] == "不明" for i in b["items"] if (i["reason"] or "").startswith("行われている最中"))
            and any("行われている最中の本人の発信がある行事" in n for n in b["notes"]) and any("来訪・面会・打合せ・意見交換・聞き取り・あいさつの訪問も「数える」" in n for n in b["notes"])
            and not any("来訪・面会" in n and "保留です" in n for n in b["notes"]))


def b12(i):
    return (i["reason"] or "").startswith((B12_INV, B12_LOC))


def b13(i):
    return (i["reason"] or "").startswith((B13_G, B13_E))


# 12/18 B15（区長）の確かめ
MAYOR_ID = "P0089"
MUST_OK = {("get_mayor", None), ("get_mayor", "1期目"), ("get_mayor", "2期目"), ("get_mayor_elections", None),
           ("get_mayor_elections", 2023), ("get_mayor_elections", 2019), ("get_pledges", "E2023K")}


def call_key(name, args):
    """EXPECT・MUST_REDIRECT の鍵。前からの鍵（person_id か query）を先に、無ければ区長の道具の引数（12/18 B15）"""
    for k in ("person_id", "query", "term", "year", "election", "election_id", "submitter", "bill_id",
              "org_id", "committee_id", "meeting_id", "topic", "fiscal_year"):   # 後ろの 5 つは 12/18 B18
        if args.get(k):
            return (name, args[k])
    if args.get("kind") == "いま公開している政策":   # 12/28 B41
        return (name, "いま公開")
    if args.get("current_only") and set(args) <= {"current_only", "limit"}:
        return (name, "current_only")
    return (name, None)


def no_birth(x):
    s = json.dumps(x, ensure_ascii=False)
    return "birth" not in s and "1948" not in s and "資産" not in s


def mayor_all(b):
    m, ts, pl = b["mayor"], b["terms"], b["pledges"]
    fol = [f for g in pl for i in g["items"] for f in i["followups"]]
    return (m["person_id"] == MAYOR_ID and [t["term"] for t in ts] == ["1期目", "2期目"] and ts[1]["is_ongoing"]
            and ts[1]["term_expires"] == "2027-04-26" and ts[0]["end_exclusive"] == "2023-04-27"
            and {g["election_id"]: len(g["items"]) for g in pl} == {"E2019K": 4, "E2023K": 9} and len(fol) == 132
            # 12/28 B41：記録の種類・区の自己評価（別の欄）・出典のページ・指標・次の区長選挙についての答弁
            and sum(1 for f in fol if f.get("record_type")) == 81 and sum(1 for f in fol if f.get("ward_self_assessment")) == 25
            and any("3,702件、5年度3,686件、6年度3,281件、7年度1,576件" in f["what"] and any("p.97" in (w["locator"] or "") for w in f["where"]) for f in fol)
            and sum(len(i["indicators"]) for g in pl for i in g["items"]) == 36
            and [(i["intent"], i["election_id"]) for i in b["candidacy_intents"]] == [("まだ決めていないと答弁", "E2027K")]
            and any("区の自己評価" in n for n in b["notes"]) and "truncated" not in b
            and all(i["text"] for g in pl for i in g["items"]) and len(b["statements"]) == 8
            and b["remarks_summary"]["speeches"] == 273 and b["remarks_summary"]["remarks"] == 281
            and sum(x["bills"] for x in b["bills_summary"]) == 768 and sum(x["not_unanimous"] for x in b["bills_summary"]) == 171
            and len(b["expenses"]) == 8 and all(len(y["by_category"]) == 8 for y in b["expenses"]) and len(b["trips"]) == 1
            and len(b["endorsements"]) == 3 and no_birth(b))


def mayor_t2(b):
    pl = b["pledges"]
    return (len(b["terms"]) == 1 and b["terms"][0]["term"] == "2期目" and [g["election_id"] for g in pl] == ["E2023K"]
            and len(pl[0]["items"]) == 9 and [s["held_on"][:4] for s in b["statements"]] == ["2026", "2025", "2024"]
            and [y["fiscal_year"] for y in b["expenses"]] == [2026, 2025, 2024, 2023] and b["endorsements"] == [] and no_birth(b))


PAST_NOTE = "この人は今の議員ではありません。"


def past_ok(b):
    """12/29 B45：今の議員でない人の答えに、その旨の注が先頭にある"""
    return b["notes"][0].startswith(PAST_NOTE) and "null なのは" in b["notes"][0]


def nittei(b):
    """2027年の選挙の告示日・投票日と、その出典（選挙管理委員会の日程のページ）。12/28 B44"""
    e = b["elections"][0]
    return ((e["notice_date"], e["vote_date"], e["source_id"]) == ("2027-04-18", "2027-04-25", "S013676")
            and _any(b["sources"], lambda s: s["url"].endswith("/202704_kugikutyou/nittei.html")) and "見込み" not in json.dumps(b, ensure_ascii=False))


def mayor_el(b):
    y = b["filter"]["year"]
    els = b["elections"]
    if y is None:
        return [e["election_id"] for e in els] == ["E2027K", "E2023K", "E2019K", "E2015K", "E2011K"] and els[0]["status"] == "予定" and [v["place"] for v in els[0]["events"]] == ["中央区役所8階大会議室"] and nittei(b)
    if y == 2023:
        e = els[0]
        return (len(els) == 1 and e["uncontested"] and len(e["candidates"]) == 1 and e["candidates"][0]["result"] == "無投票当選"
                and e["candidates"][0]["person_id"] == MAYOR_ID and e["turnout_pct"] is None)
    if y == 2019:
        e = els[0]
        c0 = e["candidates"][0]
        return (len(e["candidates"]) == 5 and c0["person_id"] == MAYOR_ID and c0["votes"] == 25278 and c0["result"] == "当選"
                and e["turnout_pct"] == 44.04 and e["total_candidate_votes"] == 52241
                and {x["by_whom"] for x in c0["endorsements"] if x["kind"] == "推薦"} == {"自由民主党", "公明党"}
                and all(x["basis"] == "選挙公報の記載" for c in e["candidates"] for x in c["endorsements"]))
    return False

EXPECT = {
    ("get_member_activities", "P0016"): lambda b: (b["summary"]["total_counted"] == 256 and years_ok(b) and b["summary"]["years"][-1] == 2027
                                                   and (b["filter"].get("year") != 2027 or [(i["activity_id"], i["date"]) for i in b["items"]] == [("AC008900", "2027-01-01")])),
    ("get_member_activities", "P0020"): lambda b: (b["summary"]["total_counted"] == 6 and b["summary"]["total_judged"] == 10
                                                   and b["paging"]["total"] == 10),
    # P0027 は 5 回呼ぶ（保留 2022・参考（公務）・数える 2026・数える 2025 の 2 ページ）。どれも数えた計は 224（12/16 R49 で 50→54、12/16 B8 で 178、12/16 B8K で 194、12/17 B10 で 214、12/17 B11 で 219、12/18 B12 で 224、12/18 B13 で 258、12/18 B14 で 493、12/18 B16 で 570）、一覧は絞った判定だけ。
    # 参考（公務）は 12/16 B8 の 5 件（副議長の時の 1 と、議長の在任中の委員会の視察など 4。議長として行った公務ではない）、
    # 数える 2026 には議長の公務 4 件（理由に「議長として」）。数え方は第5版（RV0007。12/16 R49K で第3版、12/18 B12 で第4版、12/18 B13 で第5版に版を改めた）
    ("get_member_activities", "P0027"): lambda b: (
        years_ok(b) and b["summary"]["years"][-1] == 2027
        and (b["filter"].get("year") != 2027 or [(i["activity_id"], i["date"]) for i in b["items"]] == [("AC008890", "2027-01-01")])
        and b["summary"]["total_counted"] == 710 and all(i["verdict"] == b["filter"]["verdict"] for i in b["items"])
        # 12/18 B14：X の範囲に 2023-10-26 より前の 未確認 が残る → 12/18 B16 で今の任期を読み終えて、どれも 確認済み
        and {c["completeness"] for c in b["collections"] if c["platform"] == "x"} == {"確認済み"}
        and b["summary"]["rubric"]["id"] == RUBRIC_ID and b["summary"]["rubric"]["label"] == RUBRIC_LABEL
        and any("招かれて、または議員として訪れた催し" in n for n in b["notes"])
        and any("出向いたこと自体" in n for n in b["notes"])
        and any("家族として出た行事" in n for n in b["notes"])
        and (b["filter"]["verdict"] != "参考（公務）"
             # 12/18 B14：2024 年の委員会の視察 3（AC007653・AC007656・AC007699）を足して 8
             # 12/18 B16：2023 年の委員会の視察 2（AC007834・AC007891）を足して 10
             or {i["activity_id"] for i in b["items"]} == {"AC006840", "AC007051", "AC007052", "AC007053", "AC007054",
                                                         "AC007653", "AC007656", "AC007699", "AC007834", "AC007891"})
        # 12/18 B16：2023 年の数える 127 件。101〜127 件目（offset 100）は 2023-05〜06 で、B16 の活動がほとんど
        and (b["filter"].get("year") != 2023
             # 12/24 B33：第7版で 136 件
             or (b["paging"]["total"] == 141   # 12/28 B39：第8版で 139 件。12/31 B54：足した 2（歯の相談会・人形市）で 141 件
                 and (b["paging"]["offset"] != 100 or (len(b["items"]) == 41 and sum(map(P0027_B16, b["items"])) >= 20))))
        and (b["filter"]["verdict"] != "数える" or b["filter"].get("year") != 2026
             or {i["activity_id"] for i in b["items"] if "議長として" in (i["reason"] or "")}
             == {0: {"AC006406", "AC006422", "AC008135", "AC008163", "AC008251"}, 50: {"AC006394", "AC006391"}}[b["paging"]["offset"]] and b["paging"]["total"] == 194)   # 12/21 B23：特別区議会議長会（2026-12-18）、12/27 B36：同（2026-12-25）、12/29 B46：区長らとの座談会（2026-12-28）
        # 12/17 B10：2025 年の数える 96 件の 51 件目から。新しい 20（AC007326〜AC007369 の数える）が入り、議長の公務は無い
        # 12/17 B11：2025 年は 101 件。51〜100 件目に B10 の 20 と B11 の 4、101 件目（offset 100）は B11 の AC007422（2025-02-15）だけ
        # 12/18 B12：2025 年は 105 件（第4版で 4 を数えるに：AC007360 2025-04-19・AC007424 02-20・AC007423 02-15・AC007421 02-14）。
        # 51〜100 件目に B10 の 20・B11 の 3（03-02・03-01・02-22）・B12 の AC007360、101〜105 件目（offset 100）は 2025-02-14〜02-21 の 5 件
        # 12/18 B13：2025 年は 113 件（第5版で 8 を数えるに）。51〜100 件目に B10 の 15 と B12 の AC007360、101〜113 件目は P0027_2025_TAIL
        and (b["filter"].get("year") != 2025
             # 12/18 B14：2025 年は 129 件。101〜129 件目は P0027_2025_TAIL と B14 の 16
             # 12/24 B33：第7版で 140 件。B12 の AC007360 は 94 件目、B10 の 15 のうち 9 が 100 件目まで、101〜140 件目に P0027_2025_TAIL と B14 の 16 が全部
             or (b["paging"]["total"] == 176 and not any("議長として" in (i["reason"] or "") for i in b["items"])
                 # 12/28 B39：第8版で 160 件。101〜150 件目に B12 の AC007360・B10 の 15・P0027_2025_TAIL の全部と B14 の 6、151〜160 件目は B14 の残り 10
                 and (b["paging"]["offset"] != 100
                      # 12/31 B54：176 件。101〜150 件目に B12 の AC007360・B10 の 20 の全部、151〜176 件目に P0027_2025_TAIL の残り 8・B14 の 16 の全部と B54 の 2
                      or ({"AC007360"} | P0027_B10_COUNTED <= {i["activity_id"] for i in b["items"]}
                          and not P0027_B14_COUNTED_2025 & {i["activity_id"] for i in b["items"]}))
                 and (b["paging"]["offset"] != 150
                      or (len(b["items"]) == 26 and {i["activity_id"] for i in b["items"]} == (P0027_2025_TAIL - P0027_B10_COUNTED) | P0027_B14_COUNTED_2025 | {"AC008645", "AC008646"}))))
        # 12/18 B14：2024 年の数える 173 件はどれも B14 の活動（AC007466〜AC007769）。151〜173 件目は 2024 年の初めの 23 件
        and (b["filter"].get("year") != 2024
             # 12/24 B33：第7版で 185 件（足した 12 も B14 の活動）
             or (b["paging"]["total"] == 188   # 12/28 B39：第8版で 187 件。12/31 B54：報道写真展（AC008643）を足して 188 件
                 and all("AC007466" <= i["activity_id"] <= "AC007769" or i["activity_id"] == "AC008643" for i in b["items"])
                 and len(b["items"]) == {0: 50, 150: 38}[b["paging"]["offset"]]))),
    ("get_member", "P0027"): lambda b: b["member"]["counts"]["activities_counted"] == 710,
    ("get_member_activities", "P0009"): lambda b: (b["summary"]["total_counted"] == 71 and years_ok(b) and b["summary"]["years"][-1] == 2027
                                                   and [(i["activity_id"], i["date"], i["verdict"]) for i in b["items"]] == [(x, "2027-01-01", "数える") for x in ("AC008906", "AC008898", "AC008885")]),
    # 12/18 B16：元の議員 P0007（2025-06-13 まで区議会議員）。数えた活動 100・判定 197、X は 2024-10-14〜 が確認済み・それより前は未確認、
    # 活動の日は在任の終わりまで。2025 年の数える 77
    # 12/18 B17：第6版で 5 を数えないに（家族の学校の行事・家族の部の会・家族のチームの大会・家族と訪れた区外の催し）。数えた活動 95、2025 年の数える 73
    ("get_member_activities", "P0007"): lambda b: (
        b["summary"]["total_counted"] == 141 and b["summary"]["total_judged"] == 206
        and {c["completeness"] for c in b["collections"] if c["platform"] == "x"} == {"確認済み", "未確認"}
        and all((i["date"] or "")[:10] <= P0007_LAST_DAY for i in b["items"])
        and (b["filter"]["verdict"] != "数える" or (b["paging"]["total"] == 104 and all(i["verdict"] == "数える" for i in b["items"])
                                                     and not P0007_B17_FAM & {i["activity_id"] for i in b["items"]}))
        and (b["filter"]["verdict"] != "数えない"
             or {i["activity_id"] for i in b["items"] if (i["reason"] or "").startswith(B17_FAM)} == P0007_B17_FAM)
        and (b["filter"]["verdict"] != "すべて" or b["paging"]["total"] == 206)),
    ("get_member_activities", "P0001"): lambda b: b["paging"]["total"] == 133 and all(i["place"] is None and i["summary"] is None for i in b["items"]) and b33(b),
    # 12/24 B33：P0019 は 178→246。P0018 の要約は、一覧に載っているというだけの物なのでどれも null。P0006 の参考（公務）に管外の区の施設の視察（AC004106）
    # 12/28 B39：P0021 の 2025 年に、行われている最中の発信で数えた 8
    ("get_member_activities", "P0021"): lambda b: (b["summary"]["total_counted"] == 229 and b["paging"]["total"] == 58 and b33(b) and b39(b)
                                                   and {"AC006138", "AC006141", "AC006151", "AC006152", "AC006153", "AC006154", "AC006155", "AC006163"}
                                                   == {i["activity_id"] for i in b["items"] if (i["reason"] or "").startswith(B39_NOW)}),
    ("get_member_activities", "P0019"): lambda b: (b["summary"]["total_counted"] == 247 and b["paging"]["total"] == 247 and b33(b) and len(b["items"]) == 50
                                                   and sum(1 for i in b["items"] if i["summary"]) >= 40 and "truncated" not in b),
    # 12/29 B45：前任期の活動 81（数える 64・保留 15・参考（公務） 2）を足して 47→111。要約が null なのは、今の任期の「一覧に載っている」だけの物
    ("get_member_activities", "P0018"): lambda b: (b["summary"]["total_counted"] == 111 and b33(b)
                                                   and all(i["summary"] is None for i in b["items"] if (i["date"] or "")[:10] >= "2023-05-01" and i["activity_id"] < "AC008169")
                                                   and (b["paging"]["total"] != 16 or all(i["verdict"] == "保留" for i in b["items"]) and sum(1 for i in b["items"] if i["activity_id"] >= "AC008169") == 15)),
    ("get_member_activities", "P0006"): lambda b: (b["summary"]["total_counted"] == 251 and b33(b) and "AC004106" in {i["activity_id"] for i in b["items"]}
                                                   and "視察・見学" in {i["kind"] for i in b["items"]}),
    ("get_member_petitions", "P0035"): lambda b: b["counts"]["前の任期"] == 1,
    ("get_member", "P0035"): lambda b: len(b["member"]["candidacies"]) == 2,
    ("search_members", "二瓶"): lambda b: [i["person_id"] for i in b["items"]] == ["P0035"],
    ("get_member_activities", "P0012"): lambda b: (bool(b["collections"]) and all("method" not in c for c in b["collections"])
                                                   and b["summary"]["total_counted"] == 237
                                                   and (b["filter"]["verdict"] != "数えない"
                                                        or {i["activity_id"] for i in b["items"] if (i["reason"] or "").startswith(B17_FAM)} == P0012_B17_FAM)
                                                   and all(c["completeness"] == "確認済み" for c in b["collections"] if c["platform"] in ("note", "web"))),
    ("get_member", "P0012"): lambda b: b["member"]["counts"]["activities_counted"] == 237,
    ("get_member", "P0002"): lambda b: b["member"]["counts"]["activities_counted"] == 167,
    ("get_member_activities", "P0005"): lambda b: (b["summary"]["total_counted"] == 500
                                                   and "AC001479" in {i["activity_id"] for i in b["items"]}),
    ("get_member_activities", "P0002"): lambda b: b["summary"]["total_counted"] == 167,
    ("get_member_activities", "P0003"): lambda b: (b["summary"]["total_counted"] == 1252 and b33(b) and years_ok(b) and b["summary"]["years"][-1] == 2027
                                                   and (b["filter"].get("year") != 2027 or [(i["activity_id"], i["date"]) for i in b["items"]] == [("AC008904", "2027-01-02")] + [(x, "2027-01-01") for x in ("AC008903", "AC008896", "AC008895", "AC008894")])
                                                   # 12/25 B34：要約は参加の様子が分かる報告を先に選ぶ（説明会の紹介だけの報告ではなく、伺ったとの報告）
                                                   and (b["filter"].get("year") != 2025
                                                        or "説明会に伺った" in next(i["summary"] for i in b["items"] if i["activity_id"] == "AC001378"))
                                                   # 12/27 B36：始まりの日が後の端だけ分かる活動も、題の繰り返しでなく中身のある報告を使う（サイトと同じ）
                                                   and (b["filter"].get("year") != 2024
                                                        or ("学生の防災の企画" in next(i["summary"] for i in b["items"] if i["activity_id"] == "AC001865")
                                                            and "創立50周年" in next(i["summary"] for i in b["items"] if i["activity_id"] == "AC001867")))),
    # 2023-03-17 の区政報告会（AC001752）を本文の日で数えるに（第3版だけ）。12/16 B8 で 59→180（2023 年の数える 51）、12/16 B8K で 199（61）
    # 12/18 B12 で 206（2023 年の数える 63：まるごとミュージアムの寄席・明治座の観劇会。2024 年に箱根駅伝・GINZA SKY WALK・浜離宮・東をどり）
    # 12/18 B13 で 299（2023 年の数える 80・2024 年の数える 120。総会・懇親会・地域の催しへの出席を数えるに）
    ("get_member_activities", "P0025"): lambda b: (b["summary"]["total_counted"] == 328
                                                   and (b["filter"].get("year") != 2023
                                                        or (b["paging"]["total"] == 87 and "AC001752" in {i["activity_id"] for i in b["items"]}))
                                                   # 2024 年の数える 120 件（新しい順）。B12 の 4 は 51〜100 件目に東をどり（05-24）・浜離宮（05-06）・GINZA SKY WALK（05-04）、
                                                   # 101〜120 件目に箱根駅伝（01-03）。1〜50 件目に B13 で数えるにしたものがある
                                                   and (b["filter"].get("year") != 2024
                                                        or (b["paging"]["total"] == 125 and all(i["verdict"] == "数える" for i in b["items"])
                                                            and {i["activity_id"] for i in b["items"] if b12(i)}
                                                            == {0: set(), 50: {"AC006658", "AC006644", "AC006643"}, 100: {"AC006592"}}[b["paging"]["offset"]]
                                                            and (b["paging"]["offset"] != 0 or any(b13(i) for i in b["items"]))))),
    ("get_member_activities", "P0014"): lambda b: (b["summary"]["total_counted"] == 75 and b["paging"]["total"] == 75
                                                   and {i["activity_id"] for i in b["items"] if b12(i)} == P0014_B12_COUNTED),
    # 12/16 B8・B8K（P0026 の 2 つの祭りは AC006772・AC007293 に分け、出席の記載の無い町会長会議 AC006762・AC006783 は保留。
    # P0029 の葛飾区議選2025 の応援 AC007194 は同じ日の別の活動があっても数える）
    ("get_member", "P0025"): lambda b: b["member"]["counts"]["activities_counted"] == 328,
    ("get_member", "P0026"): lambda b: b["member"]["counts"]["activities_counted"] == 35,
    ("get_member", "P0029"): lambda b: b["member"]["counts"]["activities_counted"] == 137,
    ("get_member", "P0030"): lambda b: b["member"]["counts"]["activities_counted"] == 206,
    ("get_member", "P0013"): lambda b: b["member"]["counts"]["activities_counted"] == 549,
    ("get_member_activities", "P0013"): lambda b: (b["summary"]["total_counted"] == 549 and b["summary"]["rubric"]["id"] == RUBRIC_ID
                                                   and all(i["verdict"] == "数える" for i in b["items"]) and any(b13(i) for i in b["items"])),
    ("get_member_activities", "P0026"): lambda b: (b["summary"]["total_counted"] == 35
                                                   and {"AC006772", "AC007293"} <= {i["activity_id"] for i in b["items"]}
                                                   and not {"AC006762", "AC006783"} & {i["activity_id"] for i in b["items"]}),
    ("get_member_activities", "P0029"): lambda b: (b["summary"]["total_counted"] == 137 and b33(b)
                                                   # 12/24 B33：2023 年は党の街頭演説で本人が演説・ビラ配りをした物（AC007073・AC007077・AC007082・AC007090）を街頭活動で数える
                                                   and ("AC007194" in {i["activity_id"] for i in b["items"]} if b["filter"]["year"] == 2025 else
                                                        {"AC007073", "AC007077", "AC007082", "AC007090"} <= {i["activity_id"] for i in b["items"]
                                                                                                             if i["kind"] == "街頭活動" and (i["reason"] or "").startswith("街頭での演説やビラ配りのため")})
                                                   and any(c["platform"] == "x" and c["completeness"] == "確認済み" for c in b["collections"])),
    # 12/17 B9 で 90→95。数える 2026 の一覧（16 件）に B9 の 5 件。12/17 B10 で 110（2026 年は 19 件に B10 の 3 件、2025 年は 16 件に B10 の 12 件）
    # 12/17 B11 で 118（2024 年は 50 件に B11 の 8 件。2025・2026 年は変わらない）
    # 12/18 B13 で 142（2026 年 20→28〈月島の上映会 AC007267 を含む〉・2025 年 16→17・2024 年 50→60）
    # 12/18 B14 で 151（2023 年 42 件に B14 の 5・2024 年 60→64）。今の任期の X を読み終えたので X の範囲はどれも 確認済み
    # 12/18 B17 で 150（2023 年 42→41。帰省の折の区外の祭り AC007770 を第6版で数えないに）
    ("get_member_activities", "P0030"): lambda b: (b["summary"]["total_counted"] == 206
                                                   and {c["completeness"] for c in b["collections"] if c["platform"] == "x"} == {"確認済み"}
                                                   and (b["filter"].get("year") != 2026
                                                        or (b["paging"]["total"] == 44 and all(i["verdict"] == "数える" for i in b["items"])
                                                            and {"AC007294", "AC007304", "AC007311", "AC007319", "AC007322",
                                                                 "AC007417", "AC007418", "AC007420", "AC007297", "AC007267"} <= {i["activity_id"] for i in b["items"]}
                                                            and any(i["activity_id"] == "AC007267" and b13(i) for i in b["items"])))
                                                   and (b["filter"].get("year") != 2025
                                                        or (b["paging"]["total"] == 24 and all(i["verdict"] == "数える" for i in b["items"])
                                                            and P0030_B10_COUNTED_2025 <= {i["activity_id"] for i in b["items"]}
                                                            # 12/25 B35：題の繰り返しだけの要約は、次の候補に替える（サイトと同じ）
                                                            and "タグを付けて" in next(i["summary"] for i in b["items"] if i["activity_id"] == "AC001525")))
                                                   and (b["filter"].get("year") != 2024
                                                        or (b["paging"]["total"] == 82 and all(i["verdict"] == "数える" for i in b["items"])
                                                            # 12/24 B33：第7版で 82 件。12 のうち 1 は 51 件目
                                                            and len((P0030_B11_COUNTED_2024 | P0030_B14_COUNTED_2024) & {i["activity_id"] for i in b["items"]}) == 11))
                                                   and (b["filter"].get("year") != 2023
                                                        or (b["paging"]["total"] == 56 and all(i["verdict"] == "数える" for i in b["items"])
                                                            and P0030_B14_COUNTED_2023 <= {i["activity_id"] for i in b["items"]}
                                                            and any(i["activity_id"] in P0030_B14_COUNTED_2023 and b13(i) for i in b["items"])))),
    # 12/18 B15：区長
    ("get_mayor", None): mayor_all,
    ("get_mayor", "2期目"): mayor_t2,
    ("get_mayor_elections", None): mayor_el,
    ("get_mayor_elections", 2023): mayor_el,
    ("get_mayor_elections", 2019): mayor_el,
    ("search_speeches", "築地"): lambda b: (b.get("speaker") != "区長"
                                           or (b["paging"]["total"] > 0 and all(i["speaker_person_id"] == MAYOR_ID for i in b["items"]))),
    ("search_bills", "区長"): lambda b: (b["paging"]["total"] in (171, 768) and all(i["submitter"] == "区長" for i in b["items"])),
    ("get_pledges", "E2023K"): lambda b: (b["paging"]["total"] == 9 and all(i["person_id"] == MAYOR_ID for i in b["items"])
                                          and all(w.get("text") for i in b["items"] for w in i["where"])),
    # 12/28 B41：現職 27 人の状況・区長の答弁・石川 正成（P0107）
    ("get_candidates", None): lambda b: (b.get("filter", {}).get("party") or (b["counts"]["candidates"] == 24 and len(b["member_status"]) == 27 and len(b["mayor_statements"]) == 1
                                         and all(i["person_id"] for i in b["items"]) and "P0107" in {i["person_id"] for i in b["items"]}
                                         and [m["seat_number"] for m in b["member_status"]] == sorted(m["seat_number"] for m in b["member_status"])
                                         and next(m for m in b["member_status"] if m["person_id"] == "P0011")["statement"][0]["intent"] == "立候補する"
                                         and next(m for m in b["member_status"] if m["person_id"] == "P0008")["statement"] == "見つかっていない" and "truncated" not in b)),
    ("get_candidates", "P0107"): lambda b: b["counts"]["candidates"] == 1 and b["items"][0]["endorsements"][0]["party"] == "日本保守党" and b["member_status"] == [],
    ("get_member", "P0101"): lambda b: (len(b["member"]["career"]) == 18 and len(b["member"]["media_accounts"]) == 4 and not b["member"]["is_incumbent"]
                                        and b["member"]["election_2027"]["announcements"][0]["party"] == "都民ファーストの会"),
    # 12/29 B45：渡部 博年
    ("get_member", "P0033"): lambda b: (past_ok(b) and not b["member"]["is_incumbent"] and b["member"]["has_served"] and [t["is_ongoing"] for t in b["member"]["terms"]] == [False]
                                        and b["member"]["current_faction"] is None and len(b["member"]["committees"]) == 12 and not any(c["is_ongoing"] for c in b["member"]["committees"])
                                        and {k: b["member"]["speech_summary"]["general_questions"][k] for k in ("total", "this_term", "before_this_term")} == {"total": 8, "this_term": None, "before_this_term": 8}
                                        and b["member"]["speech_summary"]["committee_speeches"]["total"] == 74 and b["member"]["speech_summary"]["committee_speeches"]["this_term"] is None
                                        and b["member"]["speech_summary"]["committee_speeches"]["by_kind"] == {"質疑": 70, "意見": 4}
                                        and [(a["term"], a["recorded_days"], a["absent_days"]) for a in b["member"]["counts"]["honkaigi_attendance"]] == [("前の任期", 89, 0)]
                                        and b["member"]["counts"]["meetings_attended"] == 218 and b["member"]["counts"]["expense_reports"] == 3),
    ("get_member_speeches", "P0033"): lambda b: (past_ok(b) and (b["paging"]["total"] == 0 if b["filter"]["period"] == "今の任期" else
                                                 b["paging"]["total"] == 8 and all("2019-05-01" <= i["held_on"] < "2023-05-01" and i["topics"] and i["minutes_status"] == "掲載" for i in b["items"]))),
    ("get_member_votes", "P0033"): lambda b: (past_ok(b) and b["paging"]["total"] == 394 and b["summary_by_display_text"] == {"賛成": 379, "賛成（会派は不確定）": 15}
                                              and all(i["basis"] == "導出" and i["decided_on"] < "2023-05-01" for i in b["items"]) and [a["term"] for a in b["honkaigi_attendance"]] == ["前の任期"]),
    ("get_expenses", "P0033"): lambda b: not b["by_faction"] and [(i["fiscal_year"], i["spent_total"], i["returned"]) for i in b["items"]] == [(2023, 115216, 14784), (2022, 1813061, 0), (2021, 1769246, 0)],
    ("get_meetings", "P0033"): lambda b: b["attendance_summary"]["出席"] == 218 and b["attendance_summary"]["欠席"] == 0 and any("立候補予定者 1 人" in n for n in b["notes"]),
    ("get_bill_votes", "B000161"): lambda b: ([v["person_id"] for d in b["decisions"] for v in d["member_votes"] if not v["is_incumbent"]] == ["P0033"]
                                              and any("当時の議員の全員ではありません" in n for n in b["notes"])),
    ("get_pledges", "P0033"): lambda b: b["paging"]["total"] == 17 and all(w.get("text") for i in b["items"] for w in i["where"]) and all(i["followups_status"] == "まだ調べていません" for i in b["items"]),
    ("get_pledges", "いま公開"): lambda b: (len(b["people"]) == 36 and b["paging"]["total"] == 38 and sum(1 for p in b["people"] if p["result"] == "公開あり") == 11
                                          and all(i["time_basis"] and i["source_id"] for i in b["items"])),
    ("get_pledges", "P0106"): lambda b: b["paging"]["total"] == 0 and b["people"][0]["result"] == "見つかっていない",
    ("search_members", "石川"): lambda b: "P0107" in {i["person_id"] for i in b["items"]},
    ("get_candidates", "区長選"): lambda b: (b["election"]["election_id"] == "E2027K" and b["member_status"] == [] and (b["filter"]["party"] or len(b["mayor_statements"]) == 1) and b["election"]["vote_date"] == "2027-04-25"
                                            and [e["election_id"] for e in b["elections"]] == ["E2027K"] and [v["held_on"] for v in b["elections"][0]["events"]] == ["2027-02-01"]),
    # 12/18 B15 の回帰：議員の数は r20261218rd と同じ（現職 27 人・区長は出ない・全会一致の導出 27 人・P0001 の賛否 791。12/29 B48 で 803）
    ("search_members", "current_only"): lambda b: (b["paging"]["total"] == 27 and MAYOR_ID not in {i["person_id"] for i in b["items"]}),
    ("search_members", "山本"): lambda b: (not {f"P{n:04d}" for n in range(89, 101)} & {i["person_id"] for i in b["items"]}
                                          and len(b["items"]) >= 1),
    ("get_bill_votes", "B000553"): lambda b: (len(b["decisions"][0]["member_votes"]) == 27 and all(v["is_incumbent"] for v in b["decisions"][0]["member_votes"])
                                              and not any("当時の議員の全員ではありません" in n for n in b["notes"])
                                              and MAYOR_ID not in {v["person_id"] for d in b["decisions"] for v in d["member_votes"]}),
    ("get_member_votes", "P0001"): lambda b: (b["paging"]["total"] == 803 if set(b["summary_by_display_text"]) != {"反対"}
                                              else sum(b["summary_by_display_text"].values()) == b["paging"]["total"]),
    # 12/18 B18：新しい道具（数はサイトと同じ：今の会派の人数の計 27・自民 10、共産の反対 70、企画総務の今の委員 7、P0001 の出欠 396・5 など）
    ("get_orgs", None): lambda b: (sum(len(i["current_members"]) for i in b["items"]) == 27
                                   and {i["org_id"]: len(i["current_members"]) for i in b["items"]}.get("O0024") == 10),
    ("get_orgs", "O0027"): lambda b: (b["paging"]["total"] == 75 and b["org"]["faction_vote_counts"].get("反対") == 75
                                      and len(b["org"]["stances"]) == 7 and len(b["org"]["members"]) == 2 and len(b["items"]) == 50),
    ("get_orgs", "O0005"): lambda b: [x["from_org_id"] for x in b["org"]["lineage"]] == ["O0004"],
    ("get_orgs", "自民"): lambda b: b["paging"]["total"] >= 3 and all(i["kind"] in ("会派", "政党") for i in b["items"]),
    ("get_committees", None): lambda b: b["paging"]["total"] == 35,
    ("get_committees", "CM0001"): lambda b: b["paging"]["total"] == 46 and sum(1 for i in b["items"] if i["is_ongoing"]) == 7,
    ("get_meetings", None): lambda b: b["paging"]["total"] == 947,
    ("get_meetings", "M0014"): lambda b: b["meeting"]["attendance_counts"] == {"出席": 9, "欠席": 0},
    ("get_meetings", "CM0001"): lambda b: all(i["committee_id"] == "CM0001" and i["held_on"] >= "2025-01-01" for i in b["items"]),
    ("get_sessions", None): lambda b: (b["items"][0]["number"] in (278, 4) and (
        # 会期の一覧：どの会期にも区議会だよりの号・第四回定例会は議決 12（結果のページは未公開）
        (b["paging"]["total"] == 44 and [i["name"] for i in b["items"] if not i["results_published"]] == ["令和8年第四回定例会"]
         and all(i["newsletter"]["number"] and i["newsletter"]["source_id"] for i in b["items"]) and b["items"][0]["newsletter"]["number"] == 278 and b["items"][0]["decisions"] == 12
         and any("区議会だよりの「議案の審議結果」の表から" in n for n in b["notes"]))
        if "newsletters" not in b["filter"] else
        (b["paging"]["total"] == 85 and b["items"][0]["published_on"] == "2027-01-01" and [s["name"] for s in next(i for i in b["items"] if i["number"] == 250)["sessions"]] == ["令和3年第一回臨時会", "令和3年第二回臨時会"]
         and not next(i for i in b["items"] if i["number"] == 239)["sessions"] and any(s["url"].endswith("/dayori/files/278kugikai.pdf") for s in b["sources"])))),
    ("get_sessions", 2027): lambda b: [i["number"] for i in b["items"]] == [278],
    # 12/29 B48：第四回定例会で割れた指定管理者の議案・日の幅・区議会だよりの注
    ("search_bills", "指定管理者"): lambda b: ([(i["title"], i["decided_on"]) for i in b["items"] if i["session"] == "令和8年第四回定例会"]
                                            == [("指定管理者の指定について（区立図書館）", "2026-12-02"), ("指定管理者の指定について（区立敬老館）", None), ("指定管理者の指定について（区立日本橋公会堂）", "2026-12-02")]
                                            and next(i for i in b["items"] if "敬老館" in i["title"])["decided_text"] == "2026年11月27日か12月2日の本会議"),
    # 12/30 B50
    ("get_bill_votes", "B000086"): lambda b: not any("不確定" in v["display_text"] for v in b["decisions"][0]["member_votes"]),
    ("get_bill_votes", "B000396"): lambda b: ({v["person_id"]: v["display_text"] for v in b["decisions"][0]["member_votes"] if v["person_id"] in ("P0013", "P0028")} == {"P0013": "賛成", "P0028": "賛成"}
                                              and not any("不確定" in v["display_text"] for v in b["decisions"][0]["member_votes"])),
    ("get_bill_votes", "B000184"): lambda b: [v["person_id"] for v in b["decisions"][0]["member_votes"] if v["display_text"].startswith("不明")] == ["P0005"],      # 一覧では決まらないので残した
    ("get_member", "P0028"): lambda b: ([(a["org_name"], "2021年10月16日〜2021年11月11日の間" in a["start"], "2021年10月16日〜2021年11月11日の間" in (a["end"] or "")) for a in b["member"]["affiliations"]
                                         if a["org_name"] in ("中央区議会区民の風", "中央区議会自由民主党議員団・新青会")] in ([("中央区議会区民の風", False, True), ("中央区議会自由民主党議員団・新青会", True, False)],
                                                                                                                 [("中央区議会自由民主党議員団・新青会", True, False), ("中央区議会区民の風", False, True)])),
    # 12/29 B49
    ("get_bill_votes", "B000091"): lambda b: ([(f["faction"], f["choice"]) for f in b["decisions"][0]["faction_votes"] if f["org_id"] == "O0049"] == [("無所属", "賛成")]
                                              and [v["display_text"] for v in b["decisions"][0]["member_votes"] if v["person_id"] == "P0004"] == ["賛成"]
                                              and [(x["locator"], x["note"]) for x in b["decisions"][0]["source_details"] if x["source_id"] == "S013816"] == [("6面", "会派ごとの賛否が同じ")]
                                              and any(s["url"].endswith("/dayori/files/241kugikai.pdf") for s in b["sources"])),
    ("get_bill_votes", "B000794"): lambda b: (b["decisions"][0]["result"] == "原案可決" and [f["choice"] for f in b["decisions"][0]["faction_votes"] if f["org_id"] == "O0037"] == ["賛成"]
                                              and [v["display_text"] for v in b["decisions"][0]["member_votes"] if v["person_id"] == "P0030"] == ["賛成"]
                                              and any("結果は「原案同意」と書かれている" in (x["note"] or "") for x in b["decisions"][0]["source_details"])),
    ("get_bill_votes", "B000223"): lambda b: b["bill"]["summary"] == "※「決算審査のあらまし」を参照",
    ("get_orgs", "O0049"): lambda b: (b["org"]["name"] == "無所属" and [m["person_id"] for m in b["org"]["members"]] == ["P0004"] and b["org"]["faction_vote_counts"] == {"賛成": 18}
                                      and len(b["org"]["stances"]) == 1 and b["org"]["stances"][0]["summary_is_paraphrase"] and any("会派に入っていない議員 1 人の書き方" in n for n in b["notes"])),
    ("get_orgs", "O0014"): lambda b: [(s["subject"], s["stance"], s.get("summary_is_paraphrase", False)) for s in b["org"]["stances"]] == [("平成30年度各会計決算", "賛成", True), ("令和5年度一般会計予算", "賛成", False)],
    ("get_orgs", "O0011"): lambda b: b["org"]["name"] == "中央区議会国民民主党" and [a["alias"] for a in b["org"]["aliases"]] == ["国民民主党"],
    ("get_member", "P0004"): lambda b: [(a["org_name"], [r["title"] for r in a["roles"]]) for a in b["member"]["affiliations"] if a["org_kind"] == "会派"][:1] == [("無所属", ["幹事長"])],
    ("get_bill_votes", "B000807"): lambda b: (sorted(f["faction"] for f in b["decisions"][0]["faction_votes"] if f["choice"] == "反対") == ["中央区議会改革の会", "日本共産党中央区議会議員団"]
                                              and len(b["decisions"][0]["faction_votes"]) == 10 and {v["person_id"] for v in b["decisions"][0]["member_votes"] if v["choice"] == "反対"} == {"P0008", "P0011", "P0030"}
                                              and len(b["decisions"][0]["member_votes"]) == 27 and b["bill"]["newsletter"]["number"] == 278 and any("要旨は短くまとめた文です" in n for n in b["notes"])),
    ("get_bill_votes", "B000810"): lambda b: (b["bill"]["submitter"] == "議員" and b["decisions"][0]["is_unanimous"] and not b["decisions"][0]["faction_votes"]
                                              and {v["display_text"] for v in b["decisions"][0]["member_votes"]} == {"全会一致（出席未確認）"}),
    ("get_orgs", "O0002"): lambda b: ({m["person_id"]: [r["title"] for r in m["roles"]] for m in b["org"]["members"]}
                                      == {"P0001": ["幹事長"], "P0002": ["政務調査会長"], "P0005": ["政調会長", "政務調査会長", "副幹事長"], "P0006": ["相談役", "副幹事長", "幹事長", "副幹事長"], "P0007": ["幹事長"],
                                          "P0012": ["副政調会長", "副幹事長", "幹事長"], "P0021": ["副政調会長"]}),
    ("get_orgs", "O0008"): lambda b: next(m for m in b["org"]["members"] if m["person_id"] == "P0043")["roles"][0]["title"] == "幹事長",
    ("get_member", "P0007"): lambda b: (not b["member"]["is_incumbent"] and [(a["org_name"], a["roles"][0]["title"], a["roles"][0]["end"]) for a in b["member"]["affiliations"] if a["org_kind"] == "会派"]
                                        == [("かがやき中央", "幹事長", "2025-02-26〜2025-04-30（2025年2月26日〜2025年4月30日の間）")] and b["member"]["counts"]["activities_counted"] == 141),
    ("get_member_votes", "P0007"): lambda b: b["paging"]["total"] == 0,
    ("get_member_votes", "P0030"): lambda b: b["items"][0]["title"] == "指定管理者の指定について（区立敬老館）" and b["items"][0]["decided_on"] is None and b["items"][0]["decided_text"],
    ("get_expenses", "P0001"): lambda b: b["paging"]["total"] == 6 and not b["by_faction"] and all(i["person_id"] == "P0001" for i in b["items"]),
    ("get_expenses", "P0008"): lambda b: b["by_faction"] and all(i["org_id"] == "O0027" for i in b["items"]),
    ("get_expenses", 2024): lambda b: b["fiscal_year"] == 2024 and all(i["fiscal_year"] == 2024 for i in b["items"]),
    ("get_elections", None): lambda b: [e["election_id"] for e in b["elections"]] == ["E2027", "E2023", "E2019", "E2015", "E2011"],
    ("get_elections", 2019): lambda b: (len(b["elections"]) == 1 and len(b["elections"][0]["candidates_list"]) == 44
                                        and len(b["elections"][0]["precincts"]) == 21 and len(b["elections"][0]["age_turnout"]) == 21
                                        and b["elections"][0]["winners"] == 30),
    ("get_elections", "E2023"): lambda b: (len(b["elections"][0]["candidates_list"]) == 41 and b["elections"][0]["turnout_pct"] == 42.16
                                           and sum(1 for x in b["elections"][0]["candidates_list"] if x["result"] == "当選") == 30),
    ("get_media_stats", "P0002"): lambda b: b["paging"]["total"] == 308 and len(b["accounts"]) == 9,
    ("get_rules", None): lambda b: len(b["topics"]) == 7,
    ("get_rules", "活動の数え方"): lambda b: ((b["rubric"]["id"] == RUBRIC_ID and b["rubric"]["verdict_counts"]["数える"] == 6686
                                          and "- 来訪・面会など：" in json.dumps(b, ensure_ascii=False) and "本人が参加・出席したとの記載がなくても数えます" in json.dumps(b, ensure_ascii=False))
                                         if b["rubric"]["is_current"] else
                                         ((b["rubric"]["id"], b["rubric"]["verdict_counts"]["数える"]) in {("RV0007", 5220), ("RV0008", 5243), ("RV0009", 5936)})),
    ("get_rules", "このサイトについて"): lambda b: (len(b["sections"]) == 15 and "2019年5月より後に区議会議員だった人は" in json.dumps(b["sections"], ensure_ascii=False) and any(s["heading"] == "公約と、議会で取り上げた記録" for s in b["sections"]) and b["sections"][0]["heading"] == "ご利用にあたって"
                                             and "活動の日付・種類・要約と、投稿へのリンクを掲載します" in json.dumps(b["sections"], ensure_ascii=False)),
    ("get_rules", "出典を確認できた範囲"): lambda b: b["paging"]["total"] == 27 and len(b["items"]) == 27,
    ("get_rules", "分類のタグ"): lambda b: b["paging"]["total"] == 114,
    ("get_rules", "訂正"): lambda b: b["paging"]["total"] == 11,
    ("get_member", "P0001"): lambda b: (len(b["member"]["sanctions"]) == 1 and b["member"]["counts"]["meetings_attended"] == 396
                                        and b["member"]["counts"]["meetings_absent"] == 5 and len(b["member"]["open_items"]) == 17
                                        and any(a.get("facts") for a in b["member"]["affiliations"])
                                        and all("election_context" in c for c in b["member"]["candidacies"])),
    ("get_bill_votes", "B000002"): lambda b: any(f.get("reasons") for d in b["decisions"] for f in d["faction_votes"]),
    ("search_speeches", None): lambda b: (b.get("speaker") != "区長"
                                          or (b["paging"]["total"] == 281 and all(i["speaker_person_id"] == MAYOR_ID for i in b["items"]))),
    ("get_member", "P0006"): lambda b: ([(i["election_id"], i["intent"], i["status"], i["source_id"], i["stated"],
                                          [o["source_id"] for o in i["other_sources"]]) for i in b["member"]["candidacy_intents"]]
                                        == [("E2027", "立候補しない", "表明", "S013112", "2026-12-19〜2026-12-20", ["S013113"])]
                                        and {"S013112", "S013113"} <= {s["source_id"] for s in b["sources"]}
                                        # 12/20 B22：生年月日は 1961-12-20 に確定（本人のブログ S013112 が根拠。前の推定の幅の根拠 S000026 は補足）
                                        and b["member"]["birth"].startswith("1961-12-20（") and "確定" in b["member"]["birth"]
                                        and [(x["source_id"], x["role"]) for x in b["member"]["birth_sources"]] == [("S013112", "根拠"), ("S000026", "補足")]),
    ("get_candidates", "P0006"): lambda b: (b["counts"]["candidates"] == 0
                                            and any("candidacy_intents" in n and "立候補しない" in n for n in b["notes"])),
    ("get_member_speeches", "P0016"): lambda b: (b["summary"]["general_questions"] == {"total": 8, "this_term": 4, "before_this_term": 4}
                                                 and b["paging"]["total"] == 8 and all(i["topics"] for i in b["items"])
                                                 and b["items"][0]["held_on"] == "2026-11-20" and b["items"][0]["opening"] is None
                                                 and b["items"][0]["newsletter"]["number"] == 278 and all(i["newsletter"] for i in b["items"]) and b["items"][0]["minutes_status"] == "未掲載（2026-12-28 時点）" and all(i["minutes_status"] == "掲載" for i in b["items"][1:])),
    ("get_member_votes", "P0024"): lambda b: ([(a["term"], a["recorded_days"], a["absent_days"], a["absent_votes"], a["walkout_days"]) for a in b["honkaigi_attendance"]]
                                              == [("今の任期", 78, 4, 42, 0), ("前の任期", 89, 14, 48, 0)] and b["paging"]["total"] == 90),
    ("get_member", "P0024"): lambda b: b["member"]["counts"]["honkaigi_attendance"][0]["absent_days"] == 4,
    # 12/28 B42：状態と記録が合う・範囲と語と期間・会議録のその箇所・幅と上限の印は返さない・全員同じ注
    ("get_pledges", "P0005"): lambda b: (len(b["items"]) == 12 and sum(len(i["followups"]) for i in b["items"]) == 28 and "truncated" not in b
                                         and all((i["review"]["status"] == "見つかった") == bool(i["followups"]) and i["followups_status"] == i["review"]["status"] for i in b["items"])
                                         and all(i["review"]["scope"] and i["review"]["keywords"] and i["review"]["searched_from"] == "2023-05-01" for i in b["items"])
                                         and all(f["speech_id"] and f["minutes_url"] for i in b["items"] for f in i["followups"])
                                         and not any({"breadth", "over_cap"} & set(i["review"]) for i in b["items"])
                                         and [p["person_id"] for p in b["review_people"]] == ["P0005"] and any("記録の数で議員を比べることはできません" in n for n in b["notes"])),
    ("get_pledges", "P0015"): lambda b: ([i["followups_status"] for i in b["items"]] == ["当てはめない", "当てはめない", "見つかった"] and "特定の施策や対象" in b["items"][0]["review"]["status_text"]
                                         and "scope" not in b["items"][0]["review"] and "福祉保健委員会" in b["review_people"][0]["public_note"]),
    ("get_pledges", "P0019"): lambda b: ("議会での活動" in b["review_people"][0]["public_note"] and all(i["review"] is None and not i["followups"] for i in b["items"])
                                         and {i["followups_status"] for i in b["items"]} == {"公約の項目ではありません（前文）", "前の選挙の公約のため、つないでいません"}),
    ("get_pledges", "P0006"): lambda b: b["people"][0]["declared_not_running"] is True and b["paging"]["total"] == 0,
    ("get_expenses", "P0021"): lambda b: b["paging"]["total"] == 3 and all(i.get("person_match") == "推定" for i in b["items"]) and any("推定" in n for n in b["notes"]),
    ("get_member", "P0016"): lambda b: (b["member"]["counts"]["activities_counted"] == 256
                                        and any(r.get("date_source_ids") for a in b["member"]["affiliations"] for r in a["roles"])
                                        and any(m.get("date_source_ids") for m in b["member"]["committees"])),
}


# 12/18 B18：表ごとに、MCP のどの道具で読めるか（data/staging/B18/COVERAGE.md の「MCP」の行と同じ）。
# 表の行が答えに出ることを 1 回ずつ確かめる（--coverage で COVERAGE.md を渡すと、表の一覧がここと同じかも確かめる）
def _any(xs, f=bool):
    return any(f(x) for x in xs)


TABLE_PROBES = {
    "_meta_build": ("get_rules", {}, lambda b: bool(b["data_version"]) and bool(b["data_built_at"])),   # 全部の答えの data_version・data_built_at
    "person": ("get_member", {"person_id": "P0001"}, lambda b: b["member"]["person_id"] == "P0001"),
    "person_name": ("get_member", {"person_id": "P0001"}, lambda b: len(b["member"]["names"]) >= 1),
    "term": ("get_member", {"person_id": "P0001"}, lambda b: len(b["member"]["terms"]) >= 1),
    "candidacy": ("get_elections", {"election_id": "E2023"}, lambda b: len(b["elections"][0]["candidates_list"]) == 41),
    "candidacy_status": ("get_elections", {"year": 2019}, lambda b: _any(b["elections"][0]["candidates_list"], lambda x: x.get("announcements"))),
    "candidacy_intent": ("get_member", {"person_id": "P0006"}, lambda b: len(b["member"]["candidacy_intents"]) == 1),   # 12/20 B21
    "election": ("get_elections", {}, lambda b: len(b["elections"]) == 5 and nittei(b)),
    "election_event": ("get_elections", {}, lambda b: [(e["election_id"], [(v["kind"], v["held_on"], v["start_time"]) for v in e["events"]]) for e in b["elections"] if "events" in e]
                       == [("E2027", [("立候補予定者説明会", "2027-02-01", "13:30")])]),   # 12/28 B43
    "election_precinct": ("get_elections", {"year": 2019}, lambda b: len(b["elections"][0]["precincts"]) == 21),
    "election_age_turnout": ("get_elections", {"year": 2019}, lambda b: len(b["elections"][0]["age_turnout"]) == 21),
    "endorsement": ("get_elections", {"election_id": "E2023"}, lambda b: _any(b["elections"][0]["candidates_list"], lambda x: x["endorsements"])),
    "org": ("get_orgs", {"limit": 50}, lambda b: b["paging"]["total"] == 49),
    "org_alias": ("get_orgs", {"org_id": "O0027", "limit": 1}, lambda b: len(b["org"]["aliases"]) >= 1),
    "org_lineage": ("get_orgs", {"org_id": "O0005", "limit": 1}, lambda b: len(b["org"]["lineage"]) >= 1),
    "org_role": ("get_member", {"person_id": "P0016"}, lambda b: _any(b["member"]["affiliations"], lambda a: a["roles"])),
    "affiliation": ("get_orgs", {"org_id": "O0024", "limit": 1}, lambda b: len(b["org"]["members"]) == 10),
    "fact_source": ("get_member", {"person_id": "P0001"}, lambda b: _any(b["member"]["affiliations"], lambda a: a.get("facts"))),
    "faction_vote": ("get_bill_votes", {"bill_id": "B000002"}, lambda b: _any(b["decisions"], lambda d: d["faction_votes"])),
    "faction_stance": ("get_orgs", {"org_id": "O0027", "limit": 1}, lambda b: len(b["org"]["stances"]) == 7),
    "person_vote": ("get_member_votes", {"person_id": "P0001", "divided_only": True, "limit": 50}, lambda b: _any(b["items"], lambda i: i["basis"] != "導出")),
    "decision": ("get_bill_votes", {"bill_id": "B000002"}, lambda b: len(b["decisions"]) >= 1),
    "bill": ("search_bills", {"limit": 1}, lambda b: b["paging"]["total"] == 810),
    "session": ("get_sessions", {}, lambda b: b["paging"]["total"] == 44),
    "newsletter": ("get_sessions", {"newsletters": True, "limit": 1}, lambda b: b["paging"]["total"] == 85),   # 12/29 B48
    "meeting": ("get_meetings", {"limit": 1}, lambda b: b["paging"]["total"] == 947),
    "meeting_attendance": ("get_meetings", {"meeting_id": "M0014"}, lambda b: len(b["meeting"]["attendance"]) == 9),
    "committee": ("get_committees", {}, lambda b: b["paging"]["total"] == 35),
    "committee_member": ("get_committees", {"committee_id": "CM0001", "limit": 1}, lambda b: b["paging"]["total"] == 46),
    "speech": ("get_member_speeches", {"person_id": "P0001", "limit": 1}, lambda b: b["paging"]["total"] >= 1),
    "speech_remark": ("get_speech", {"speech_id": "SP000001", "limit": 1}, lambda b: b["paging"]["total"] >= 1),
    "speech_topic": ("get_speech", {"speech_id": "SP000001", "limit": 1}, lambda b: len(b["speech"]["topics"]) >= 1),
    "petition": ("get_member_petitions", {"limit": 1}, lambda b: b["summary"]["petitions"] >= 1),
    "petition_introducer": ("get_member_petitions", {"person_id": "P0008", "limit": 1}, lambda b: b["count"] >= 1),
    "pledge_item": ("get_pledges", {"person_id": "P0001", "limit": 1}, lambda b: b["paging"]["total"] == 106),
    "pledge_source": ("get_pledges", {"person_id": "P0001", "limit": 1}, lambda b: len(b["items"][0]["where"]) >= 1),
    "pledge_text": ("get_pledges", {"person_id": "P0001", "limit": 1}, lambda b: bool(b["items"][0]["where"][0].get("text"))),
    "pledge_followup": ("get_pledges", {"person_id": "P0001", "limit": 50}, lambda b: _any(b["items"], lambda i: i["followups"])),
    "pledge_indicator": ("get_mayor", {}, lambda b: _any([i for g in b["pledges"] for i in g["items"]], lambda i: i["indicators"])),   # 12/28 B41
    "pledge_review": ("get_pledges", {"person_id": "P0001", "limit": 50}, lambda b: _any(b["items"], lambda i: i["review"])),   # 12/28 B42
    "pledge_review_person": ("get_pledges", {"person_id": "P0019", "limit": 1}, lambda b: bool(b["review_people"][0]["public_note"])),
    "published_policy": ("get_pledges", {"kind": "いま公開している政策", "limit": 1}, lambda b: b["paging"]["total"] == 38),
    "election_check": ("get_candidates", {}, lambda b: _any(b["member_status"], lambda m: m["searched"])),
    "pledge_tag": ("get_rules", {"topic": "分類のタグ", "limit": 1}, lambda b: b["paging"]["total"] == 114),
    "announced_candidate": ("get_candidates", {}, lambda b: b["counts"]["candidates"] >= 1),
    "announced_endorsement": ("get_candidates", {}, lambda b: _any(b["items"], lambda i: i["endorsements"])),
    "party_announcement": ("get_candidates", {}, lambda b: len(b["parties"]) >= 1),
    "activity": ("get_member_activities", {"person_id": "P0003", "limit": 1}, lambda b: b["paging"]["total"] == 1252),
    "activity_judgment": ("get_member_activities", {"person_id": "P0003", "limit": 1}, lambda b: b["items"][0]["verdict"] == "数える"),
    "activity_participant": ("get_member_activities", {"person_id": "P0003", "limit": 1}, lambda b: bool(b["items"][0].get("role"))),
    "activity_report": ("get_member_activities", {"person_id": "P0003", "verdict": "すべて", "limit": 50},
                        lambda b: _any(b["items"], lambda i: i["report_source_ids"])),
    "media_account": ("get_media_stats", {"person_id": "P0002", "limit": 1}, lambda b: len(b["accounts"]) == 9),
    "media_snapshot": ("get_media_stats", {"person_id": "P0001", "limit": 1}, lambda b: _any(b["accounts"], lambda a: a["snapshots"])),
    "media_monthly": ("get_media_stats", {"person_id": "P0002", "limit": 1}, lambda b: b["paging"]["total"] == 308),
    "media_collection": ("get_media_stats", {"person_id": "P0002", "limit": 1}, lambda b: _any(b["accounts"], lambda a: a["collections"])),
    "career": ("get_member", {"person_id": "P0001"}, lambda b: len(b["member"]["career"]) >= 1),
    "occupation_claim": ("get_member", {"person_id": "P0001"}, lambda b: len(b["member"]["occupation_claims"]) >= 1),
    "contact": ("get_member", {"person_id": "P0001"}, lambda b: len(b["member"]["contacts"]) >= 1),
    "external_id": ("get_member", {"person_id": "P0001"}, lambda b: len(b["member"]["external_ids"]) >= 1),
    "sanction": ("get_member", {"person_id": "P0001"}, lambda b: len(b["member"]["sanctions"]) == 1),
    "open_item": ("get_member", {"person_id": "P0001"}, lambda b: len(b["member"]["open_items"]) == 17),
    "expense_report": ("get_expenses", {"limit": 1}, lambda b: b["paging"]["total"] == 129),
    "expense_item": ("get_expenses", {"person_id": "P0001", "limit": 1}, lambda b: bool(b["items"][0]["items"])),
    "rubric": ("get_rules", {"topic": "活動の数え方"}, lambda b: b["rubric"]["name"] == "活動の数え方"),
    "rubric_version": ("get_rules", {"topic": "活動の数え方"}, lambda b: len(b["versions"]) >= 6),
    "metric": ("get_rules", {"topic": "発言の数え方"}, lambda b: len(b["metrics"]) >= 1),
    "column_license": ("get_rules", {"topic": "列のライセンス"}, lambda b: b["paging"]["total"] >= 1),
    "correction": ("get_rules", {"topic": "訂正"}, lambda b: "items" in b),
    "source": ("get_member", {"person_id": "P0001"}, lambda b: len(b["sources"]) >= 1),
    "id_redirect": ("get_member", {"person_id": "P0045"}, None),          # 断りの文に行き先（P0035）を添える
    "executive_statement": ("get_mayor", {}, lambda b: len(b["statements"]) == 8),
    "mayor_expense_summary": ("get_mayor", {}, lambda b: len(b["expenses"]) == 8),
    "mayor_trip": ("get_mayor", {}, lambda b: len(b["trips"]) == 1),
    "stat_field": ("get_ward_stats", {}, lambda b: len(b["fields"]) == 9),
    "stat_value": ("get_ward_stats", {"query": "人口", "area": "京橋 日本橋 月島", "latest_only": True, "limit": 6}, lambda b: len(b["items"]) >= 1),
    "chocho": ("get_ward_stats", {"field": "昼夜間人口", "query": "昼間人口", "area": "銀座", "limit": 8}, lambda b: len(b["items"]) >= 1),
    "stat_event": ("get_ward_stats", {"field": "交通", "catalog": True, "query": "BRT"}, lambda b: bool(b.get("events"))),
    "facility": ("get_ward_facilities", {"field": "施設", "limit": 1}, lambda b: b["paging"]["total"] >= 1),
}


def coverage_tables(path: str) -> set[str]:
    """COVERAGE.md の表の行のうち、状態が「MCP」の行の表の名前（1 列目の `名前`）"""
    out = set()
    with open(path, encoding="utf-8") as f:
        for line in f:
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            if len(cells) >= 4 and cells[0].startswith("`") and cells[-1].startswith("MCP"):
                out.add(cells[0].strip("`"))
    return out


async def check_coverage(client, cov_path: str | None, out: list) -> list:
    bad = []
    cache = {}
    for t, (name, args, pred) in TABLE_PROBES.items():
        k = (name, json.dumps(args, sort_keys=True, ensure_ascii=False))
        if k not in cache:
            r = await client.call_tool(name, args)
            body = r.structured_content if r.structured_content is not None else {}
            if isinstance(body, dict) and "result" in body and len(body) == 1:
                body = body["result"]
            cache[k] = (r, body)
        r, body = cache[k]
        if pred is None:      # 断りの文に行き先を添える
            ok = r.is_error and "P0035" in " ".join(c.text for c in r.content if hasattr(c, "text"))
        else:
            try:
                ok = not r.is_error and bool(pred(body))
            except (KeyError, TypeError, IndexError):
                ok = False
        if not ok:
            bad.append(("coverage", t, args))
    out.append(f"\n### 表ごとに MCP で読めるか（{len(TABLE_PROBES)} 表）\n\n{'NG ' + str(bad) if bad else 'OK'}\n")
    print(f"\n表ごとに MCP で読めるか: {len(TABLE_PROBES)} 表、{'NG ' + str(bad) if bad else 'OK'}")
    if cov_path:
        want = coverage_tables(cov_path)
        miss, extra = sorted(want - set(TABLE_PROBES)), sorted(set(TABLE_PROBES) - want)
        if miss or extra:
            bad.append(("coverage_md", "COVERAGE.md と TABLE_PROBES が違う", {"確かめが無い": miss, "COVERAGE.md に無い": extra}))
        print(f"COVERAGE.md の「MCP」の表 {len(want)}：{'一致' if not (miss or extra) else f'違う（確かめが無い {miss}・COVERAGE.md に無い {extra}）'}")
    return bad


def short(x, n=1500):
    s = json.dumps(x, ensure_ascii=False, indent=1)
    return s if len(s) <= n else s[:n] + "\n…（以下略）"


async def main(url: str, md: str | None, cov: str | None = None):
    out = []
    bad = []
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
            key = call_key(name, args)
            if r.is_error and [c.text for c in r.content if hasattr(c, "text")][0].strip() == f"Error executing tool {name}":
                head = "予期しない失敗 NG（道具の中の例外）"
                bad.append((name, key[1], args))
            if r.is_error and "秒を超えたため中止" in " ".join(c.text for c in r.content if hasattr(c, "text")):
                head = "時間切れ NG（断りではない）"
                bad.append((name, key[1], args))
            if key in MUST_REDIRECT:
                msg = " ".join(c.text for c in r.content if hasattr(c, "text"))
                okr = r.is_error and MUST_REDIRECT[key] in msg
                head += "、行き先の確かめ OK" if okr else "、行き先の確かめ NG（断っていない・行き先が無い）"
                if not okr:
                    bad.append((name, key[1], args))
            # 引数 5 つまで（12/17 B11 で 4 から 5 に。P0027 の 2025 年の offset つきの呼び出しが引数 5 つで、B10 で足した確かめが当たっていなかった）
            if r.is_error and key in MUST_OK:  # 12/18 B15：断ってはいけない呼び出し（区長の道具）
                head += "、断ってはいけない呼び出しが断られた NG"
                bad.append((name, key[1], args))
            chk = EXPECT.get(key) if not r.is_error and len(args) <= 5 else None
            if chk and key not in [b[:2] for b in bad]:
                try:
                    ok = bool(chk(body))
                except (KeyError, TypeError, IndexError):
                    ok = False
                head += "、数の確かめ OK" if ok else "、数の確かめ NG"
                if not ok:
                    bad.append((name, key[1], args))
            print(f"\n## {name} {json.dumps(args, ensure_ascii=False)[:120]}\n{head}")
            out.append(f"\n### `{name}` `{json.dumps(args, ensure_ascii=False)[:120]}`\n\n{head}\n")
            if not r.is_error:
                ex = dict(body)
                ex.pop("notice", None)
                for k in ("items", "sources", "decisions", "statistics", "kinds", "events"):
                    if isinstance(ex.get(k), list) and len(ex[k]) > 2:
                        ex[k] = ex[k][:2] + [f"…ほか {len(ex[k]) - 2} 件"]
                out.append("```json\n" + short(ex) + "\n```")
        bad += await check_coverage(client, cov, out)
    if md:
        with open(md, "a", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(out) + "\n")
    print(f"\n数の確かめ: {'NG ' + str(bad) if bad else 'OK'}")
    if bad:
        raise SystemExit(1)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("url")
    ap.add_argument("--md", default=None)
    ap.add_argument("--coverage", default=None, help="COVERAGE.md（表ごとの MCP の道具の一覧）。渡すと表の一覧が TABLE_PROBES と同じかも確かめる")
    a = ap.parse_args()
    asyncio.run(main(a.url, a.md, a.coverage))
