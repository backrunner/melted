// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Explicit fixture mutations in the isolated acceptance schema; no HTTP backdoor.
import assert from "node:assert/strict";
import { connect } from "../../src/storage/postgres/connection.js";
import { PostgresRepository } from "../../src/storage/postgres/repository.js";
import {
  lockAccount,
  appendChange,
} from "../../src/storage/postgres/account.js";
import {
  fixtureSchema,
  type Fixture,
} from "../../src/modules/content/schemas.js";
import library from "../../../contracts/fixtures/development-library.json" with { type: "json" };
import media from "../../../contracts/fixtures/embedded-media.json" with { type: "json" };

assert.equal(process.env.MELTED_IOS_ACCEPTANCE, "1");
assert(process.env.MELTED_TEST_DATABASE_URL);
assert(process.env.MELTED_ACCEPTANCE_PASSWORD);
const action = process.argv[2] ?? "seed";
assert(["seed", "update", "delete"].includes(action));
const response = await fetch(
  "http://127.0.0.1:8423/v1/auth/password/sessions",
  {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      username: "reader",
      password: process.env.MELTED_ACCEPTANCE_PASSWORD,
    }),
  },
);
assert(response.ok);
const session = (await response.json()) as { account_id: string };
assert(session.account_id);
const url = new URL(process.env.MELTED_TEST_DATABASE_URL);
url.searchParams.set("options", "-csearch_path=melted_ios_acceptance");
const { database, pool } = connect(url.href);
try {
  if (action === "seed") {
    const base = fixtureSchema.parse(library).documents[0]!;
    const documents: Fixture["documents"] = Array.from(
      { length: 65 },
      (_, i) => ({
        ...base,
        id: `ios_page_${String(i + 1).padStart(2, "0")}`,
        title: `分页阅读 ${String(i + 1).padStart(2, "0")}：城市与日常`,
        updated_at: new Date(Date.UTC(2026, 8, 30 - i)).toISOString(),
      }),
    );
    documents.push({
      ...base,
      id: "ios_reading",
      title: "阅读验收：城市步行与资料整理",
      updated_at: "2026-10-20T00:00:00Z",
      evidence_status: "partial",
      markdown: [
        "## 阅读与记录",
        "周末走过一条街，把观察和推论分别记下。这份资料仅用于界面验收。",
        '```typescript\nconst walks = ["阅读", "散步"];\n\nfor (const walk of walks) {\n  console.log(walk);\n}\n```',
        "| 地点 | 观察 | 待确认 |\n| --- | --- | --- |\n| 图书馆 | 入口已有指示牌 | 周末开放时间尚待确认 |\n| 河岸步道 | 部分路段施工 | 绕行路线与重新开放日期待确认 |",
        "[长链接](https://example.org/reference/long-path-that-should-never-expand-the-phone-screen/reading-and-city-walks)",
        "![WebP 风景图片](https://www.gstatic.com/webp/gallery/1.webp)",
        ...Array.from(
          { length: 8 },
          (_, i) =>
            `## 观察 ${i + 1}\n\n回到熟悉的街道，记录新的细节。保留资料来源和不确定的部分，不把个人观察当成普遍结论。`,
        ),
      ].join("\n\n"),
      evidence: [
        {
          title: "步行记录来源",
          url: "https://example.org/reference",
          excerpt: "这是一份独立编写的验收样例；日期和现场情况仍需确认。",
        },
      ],
    });
    await new PostgresRepository(database).importDemo(
      session.account_id,
      fixtureSchema.parse({
        terms: library.terms,
        documents: [...documents, media],
      }),
    );
  } else {
    await database.transaction(async (c) => {
      await lockAccount(c, session.account_id);
      if (action === "delete") {
        await c.query("DELETE FROM briefings WHERE owner=$1 AND id=$2", [
          session.account_id,
          "ios_reading",
        ]);
        await appendChange(c, session.account_id, "ios_reading", "delete");
      } else {
        await c.query(
          `UPDATE briefings SET document=jsonb_set(jsonb_set(document,'{title}',$3::jsonb),'{revision}',to_jsonb((document->>'revision')::int+1)),
           title=$4 WHERE owner=$1 AND id=$2`,
          [
            session.account_id,
            "ios_reading",
            JSON.stringify("阅读验收：服务器内容已更新"),
            "阅读验收：服务器内容已更新",
          ],
        );
        await appendChange(c, session.account_id, "ios_reading", "upsert");
      }
    });
  }
  console.log(`Isolated reading fixture: ${action} completed`);
} finally {
  await pool.end();
}
