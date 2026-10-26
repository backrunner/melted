// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Explicit, isolated native-client acceptance. Uses the production auth/API implementation.
import assert from "node:assert/strict";
import { serve } from "@hono/node-server";
import { connect } from "../../src/storage/postgres/connection.js";
import { migrate } from "../../src/storage/postgres/migrations.js";
import { PostgresRepository } from "../../src/storage/postgres/repository.js";
import { createApp } from "../../src/http/app.js";
import { configSchema } from "../../src/config/schema.js";
import { hash } from "../../src/shared/crypto.js";
import { hashPassword } from "../../src/modules/identity/password.js";
import { fixtureSchema } from "../../src/modules/content/schemas.js";
import library from "../../../contracts/fixtures/development-library.json" with { type: "json" };

assert.equal(process.env.MELTED_IOS_ACCEPTANCE, "1");
assert(process.env.MELTED_TEST_DATABASE_URL);
assert(process.env.MELTED_ACCEPTANCE_PASSWORD);
assert(process.env.MELTED_ACCEPTANCE_API_KEY);
const admin = connect(process.env.MELTED_TEST_DATABASE_URL);
await admin.database.query("CREATE SCHEMA IF NOT EXISTS melted_ios_acceptance");
await admin.pool.end();
const url = new URL(process.env.MELTED_TEST_DATABASE_URL);
url.searchParams.set("options", "-csearch_path=melted_ios_acceptance");
const { database, pool } = connect(url.href);
await migrate(database);
const repository = new PostgresRepository(database);
const config = configSchema.parse({
  serverID: "melted-ios-acceptance",
  publicOrigin: "http://127.0.0.1:8423",
  operator: "Melted 手机认证验收",
  registration: "key",
  authentication: {
    methods: ["password", "api_key", "key"],
    preferred: "password",
    accounts: [
      {
        subject: "ios-acceptance-reader",
        username: "reader",
        password_hash: await hashPassword(
          process.env.MELTED_ACCEPTANCE_PASSWORD,
        ),
        api_key_hashes: [await hash(process.env.MELTED_ACCEPTANCE_API_KEY)],
      },
    ],
  },
});
const app = createApp(),
  seeded = new Set<string>();
const server = serve(
  {
    hostname: "0.0.0.0",
    port: 8423,
    fetch: async (request) => {
      const response = await app.fetch(request, {
        repository,
        config,
        remoteIP: "ios-acceptance",
      });
      if (response.ok && new URL(request.url).pathname.endsWith("/sessions")) {
        const session = (await response.clone().json()) as {
          account_id?: string;
        };
        if (session.account_id && !seeded.has(session.account_id)) {
          await repository.importDemo(
            session.account_id,
            fixtureSchema.parse(library),
          );
          seeded.add(session.account_id);
        }
      }
      return response;
    },
  },
  () => console.log("Isolated iOS acceptance API ready"),
);
for (const signal of ["SIGINT", "SIGTERM"] as const)
  process.on(signal, () => {
    server.close(() => {
      void pool.end();
    });
  });
