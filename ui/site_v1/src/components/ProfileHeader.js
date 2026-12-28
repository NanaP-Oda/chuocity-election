import { esc, href, jaDate, join } from "./util.js";
import { Tip } from "./Tip.js";
import { SourceLink } from "./SourceLink.js";
import { Unknown } from "./DerivedBadge.js";
import { OccupationTip } from "./OccupationTable.js";

/**
 * 名前のカード。写真は site.v_person_photo にある人だけ（本人が公開している写真。手元に保存した画像をサイトに置く）。
 * 写真の下に出典の文（credit）を出す。無ければ写真の枠を出さない。
 * 区議会・本人と無関係・非推薦の一文は出さない（ヘッダーの「個人運営・非公式」と about で足りる。運営者 12/11 21:57）。
 * 札（ピル）にせず、素の文字の行。
 * 頭に出すのは 写真・名前・よみ・年齢・会派・任期・当選回数・議席・職業 だけ。本人の Web・SNS は基本情報へ、届出の党派は選挙歴へ。
 */
export function ProfileHeader(data) {
  const p = data.person;
  const S = (ids) => SourceLink(data.sources, ids);

  // 写真はサイトに置いた画像だけ（外の画像は読まない）。手元に無い時は、載っているページへのリンクだけ
  // 出典の文（データの credit）は「。」で区切って行に分け、句点は出さない（運営者 12/11 21:58。例：「…議員名簿より転載」／「写真は2023年5月時点」の2行）
  const creditLines = String(p.photo?.credit ?? "").split("。").map((x) => x.trim()).filter(Boolean);
  const credit = creditLines.map((x, i) => (i === 0 && p.photo?.page_url
    ? `<a href="${esc(p.photo.page_url)}" target="_blank" rel="noopener">${esc(x)}</a>` : esc(x))).join("<br>");
  const photo = p.photo?.file
    ? `<figure class="profile__photo"><img src="${href(p.photo.file)}" alt="${esc(p.name)}さんの写真" loading="lazy" width="120" height="150">
      <figcaption>${credit}</figcaption></figure>`
    : p.photo
      ? `<figure class="profile__photo profile__photo--none"><div class="profile__nophoto">写真は本人のページに掲載</div><figcaption>${credit}</figcaption></figure>`
      : `<figure class="profile__photo profile__photo--none"><div class="profile__nophoto">写真なし</div></figure>`;

  const [y, m, d] = (p.birth_date || "").split("-").map(Number);
  // 年齢は計算した値：式と材料をバルーンに（基準日は site.config.json の as_of ＝ meta.as_of）
  const asOf = jaDate(data.meta?.as_of ?? "");
  const ageTip = (how) => Tip("説明", `<span class="tip__title">計算した値</span>${esc(how)}`, { wide: true });
  const age = p.age != null
    ? `${p.age}歳 <span class="muted">（${y}年${m}月${d}日生）</span>${ageTip(`年齢＝基準日（${asOf}）時点の満年齢。生年月日（${y}年${m}月${d}日。${p.birth_basis ?? "出典の記載"}）から計算`)}${S(p.birth_source_ids.slice(0, 2))}`
    : p.age_range
      ? `${p.age_range.min === p.age_range.max ? p.age_range.min : `${p.age_range.min}〜${p.age_range.max}`}歳 <span class="muted">（${esc(p.age_range.birth_text ?? "")}生）</span>${ageTip(`年齢＝基準日（${asOf}）時点の満年齢。生年月日が日まで分からないため、${p.age_range.birth_text ?? "出典の記載"}のうち最も早い日と最も遅い日のそれぞれから計算した幅`)}${S(p.birth_source_ids.slice(0, 2))}`
      : Unknown();

  const tc = p.term_count;
  const terms = `当選${tc.official}回${S(tc.source_ids)}${tc.check !== "一致"
    ? `<div class="profile__note">区議会の名簿では${tc.official}回、本サイトの集計では当選${tc.counted}回（${esc(tc.check)}）</div>` : ""}`;

  const faction = p.faction
    ? `${esc(p.faction.name)}${p.faction.role ? `（${esc(p.faction.role)}）` : ""}${S(p.faction.source_ids)}`
    : Unknown();


  // 次の選挙への本人の表明（12/20 B21。政党の発表・立候補の届出ではない）。本文は要旨と月まで。日時の詳しい事情と出典はバルーンに
  const CHANNEL = { "本人ブログ": "本人のブログで、", "本人X": "本人の X で、", "本人HP": "本人のホームページで、" };
  const intents = join(p.intents, (it) => {
    const first = data.sources[it.source_ids[0]];
    const [y, m] = (it.stated_latest || it.stated_earliest || "").split("-").map(Number);
    const when = it.stated_text || (y ? `${y}年${m}月` : "");
    const rows = it.source_ids.filter((id) => data.sources[id]).map((id) =>
      `<span class="tip__row">${SourceLink(data.sources, [id])}<span class="cell-note">${esc(data.sources[id].title)}</span></span>`).join("");
    const tip = Tip("出典", `<span class="tip__title">出典（本人の表明。政党の発表ではありません）</span>` +
      (it.note ? `<span class="tip__row">${esc(it.note)}</span>` : "") + rows, { wide: true });
    return `<div class="profile__note">2027年の選挙：${esc(CHANNEL[first?.short] ?? "本人が、")}${esc(it.summary)}${when ? `（${esc(when)}）` : ""}${tip}</div>`;
  });

  // 2027年の選挙の1行（12/28 B41）：政党の発表・本人の表明。どちらも無ければ「見つかっていません」（立候補予定者のページの表へ）
  const announced = join(data.election2027.announced, (a) => `<div class="profile__note">2027年の選挙：${esc(a.party)}の${esc(a.kind)}${a.announced_on ? `（${esc(jaDate(a.announced_on))}発表）` : ""}${S(a.source_ids)}</div>`);
  const none = announced || intents ? "" : `<div class="profile__note">2027年の選挙：政党の発表・本人の表明は<a href="${href("senkyo2027.html#genshoku")}">見つかっていません</a></div>`;

  const term = `${esc(p.term.start)} から${S(p.term.source_ids)}${p.next_election
    ? `<div class="profile__note">次回の区議会議員選挙は ${esc(jaDate(p.next_election.vote_date))}投票（${esc(p.next_election.status)}）</div>` : ""}${announced}${intents}${none}`;

  const seat = p.seat.current != null
    ? `${esc(p.seat.current)}番 <a class="profile__more" href="#seat">変遷</a>`
    : Unknown();

  // 職業：カード用の行があればそれ。無ければ、いちばん新しい書かれ方を「（どこの記載）」つきで。書かれ方の一覧は「詳しく」のバルーン
  const occ = p.card_occupation;
  const lastClaim = data.occupations[data.occupations.length - 1];
  const occHtml = occ
    ? `${esc(occ.main)}${occ.side ? `（兼業：${esc(occ.side)}）` : ""}${S(occ.source_ids)}${OccupationTip(data)}`
    : lastClaim?.main
      ? `${esc(lastClaim.main)}${lastClaim.side ? `（兼業：${esc(lastClaim.side)}）` : ""} <span class="muted">（${esc(lastClaim.where ?? "")}の記載）</span>${OccupationTip(data)}`
      : Unknown();

  return `<article class="card profile">
  <div class="profile__top">
    ${photo}
    <div class="profile__id">
      <div class="profile__status">${esc(p.status ?? "")}　${esc(p.body)}</div>
      <h1>${esc(p.name)}</h1>
      <div class="profile__kana">${esc(p.name_kana)}</div>
    </div>
  </div>
  <dl class="profile__dl">
    <div><dt>年齢</dt><dd>${age}</dd></div>
    <div><dt>会派</dt><dd>${faction}</dd></div>
    <div><dt>任期</dt><dd>${term}</dd></div>
    <div><dt>当選回数</dt><dd>${terms}</dd></div>
    <div><dt>議席</dt><dd>${seat}</dd></div>
    <div><dt>職業</dt><dd>${occHtml}</dd></div>
  </dl>
</article>`;
}
