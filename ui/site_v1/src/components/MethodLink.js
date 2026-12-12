import { href } from "./util.js";

/** 「このサイトについて」の「各種データの算出方法」の該当箇所へのリンク（各ページには説明を置かず、これだけ置く） */
export const MethodLink = (anchor, label = "算出方法") =>
  `<a class="method-link" href="${href(`about.html#${anchor}`)}">${label}</a>`;
