import { Breadcrumb } from "./SiteHeader.js";
import { esc } from "./util.js";
import { MethodLink } from "./MethodLink.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";
import { SourceLink } from "./SourceLink.js";
import { Unknown } from "./DerivedBadge.js";
import { ProfileHeader } from "./ProfileHeader.js";
import { PageNav } from "./PageNav.js";
import { StatTiles } from "./StatTiles.js";
import { Section, SubHead } from "./Section.js";
import { CareerTable } from "./CareerTable.js";
import { FactionTable, PartyTable } from "./FactionTable.js";
import { ContactTable } from "./ContactTable.js";
import { CommitteeList, SeatHistory } from "./CommitteeList.js";
import { QuestionList } from "./QuestionList.js";
import { CommitteeSpeechList } from "./CommitteeSpeechList.js";
import { PetitionList } from "./PetitionList.js";
import { VoteSummary } from "./VoteSummary.js";
import { ExpenseTable } from "./ExpenseTable.js";
import { SanctionList } from "./SanctionList.js";
import { ActivityTable } from "./ActivityTable.js";
import { PledgeList } from "./PledgeList.js";
import { MediaLinks } from "./MediaLinks.js";
import { PolicyList } from "./PolicyList.js";
import { ElectionHistory } from "./ElectionHistory.js";
import { OpenItems, SourceList, CorrectionList } from "./SourceList.js";

/**
 * 議員1人のページの本文（頭と足は Layout が付ける）。data（person_page/v1 の JSON）→ HTML 文字列。
 * DOM に触らない純粋な関数（Node でもブラウザでも動く）。
 */

/** 基本情報の先頭の項目（生年月日など）。出典はバルーンに */
function BasicFacts(data) {
  const p = data.person;
  const src = (ids) => (ids?.length ? Tip("出典", `<span class="tip__title">出典</span>${SourceLink(data.sources, ids)}`) : "");
  return DataTable({
    mode: "plain", cls: "t-kv",
    columns: [{ label: "項目", cls: "nw" }, { label: "内容" }],
    rows: [
      ["生年月日", p.birth_text ? `${esc(p.birth_text)}${src(p.birth_source_ids)}` : Unknown()],
    ],
  });
}

export function PersonPage(data) {
  // 議会での活動に「請願」（会議録で紹介議員として言及された請願。12/15）。節の並び：要点 → 基本情報 → 選挙歴 → 選挙公約 → 議会での活動 → 政務活動費 → その他の活動 → 未確認事項 → 出典 → 訂正。目次（PageNav）と要点のカードも同じ順
  const pledge = Section({ id: "pledge", title: "選挙公約", lead: "いま公開している政策と、これまでの選挙の公約（原文）を、分けて掲載しています。", body:
    SubHead("いま公開している政策", MethodLink("method-policy", "掲載の基準"), { id: "policy" }) + PolicyList(data) + PledgeList(data) });

  const council = Section({
    id: "council", title: "議会での活動", lead: "議員在職中の記録です（前の任期を含みます）。",
    body:
      SubHead("議案への賛否", "", { id: "votes" }) + VoteSummary(data) +
      SubHead("一般質問", MethodLink("method-speech"), { id: "questions", count: `${data.questions.count}回` }) + QuestionList(data) +
      SubHead("委員会での質疑", MethodLink("method-speech"), { id: "committee-speech", count: `${data.committee_speeches.count}件` }) + CommitteeSpeechList(data) +
      SubHead("請願", MethodLink("method-petition", "掲載の基準"), { id: "petitions", count: `${data.petitions?.count ?? 0}件` }) + PetitionList(data) +
      SubHead("委員会と役職") + CommitteeList(data) +
      SubHead("議席", "", { id: "seat" }) + SeatHistory(data) +
      SubHead("議会による処分") + SanctionList(data),
  });

  const expense = Section({
    id: "expense", title: "政務活動費",
    lead: data.expenses.by_faction ? "会派ごとの収支報告書の総括表によります。" : "議員ごとの収支報告書の総括表によります。",
    body: ExpenseTable(data),
  });
  const outside = Section({ id: "outside", title: "その他の活動", body: ActivityTable(data) });
  const election = Section({ id: "election", title: "選挙歴", body: ElectionHistory(data) });

  const who = Section({
    id: "who", title: "基本情報",
    body:
      BasicFacts(data) +
      SubHead("経歴", "本人の公式サイト・選挙公報等の記載によります（職歴・学歴・資格等）。") + CareerTable(data) +
      SubHead("本人の Web・SNS", "本人のアカウントと判断した根拠は、各アカウントの横の「根拠」に表示しています。", { id: "media" }) + MediaLinks(data) +
      SubHead("会派の変遷", "会派は議会内の議員のグループです。党籍（政党の党員であるかどうか）とは別に扱います。期間の終わりは、次の会派に移った日です。") + FactionTable(data) +
      SubHead("党籍", "資料の記載を、根拠・反証・補足に分けて掲載しています。選挙の届出の党派は「選挙歴」に掲載しています。", { id: "party" }) + PartyTable(data) +
      SubHead("連絡先", "公表されているもののみを掲載しています。所在地は町名までとしています。", { id: "contact" }) + ContactTable(data),
  });
  const unknown = Section({ id: "unknown", title: "未確認事項", body: OpenItems(data) });
  const sources = Section({ id: "sources", title: "出典", body: SourceList(data) });
  const corrections = Section({ id: "corrections", title: "訂正", body: CorrectionList(data) });

  return `<main class="wrap">
${Breadcrumb("中央区議会情報", ["議員の一覧", "index.html#members"], data.person.name)}
${ProfileHeader(data)}
${PageNav()}
${StatTiles(data)}
${who}${election}${pledge}${council}${expense}${outside}${unknown}${sources}${corrections}
</main>`;
}
