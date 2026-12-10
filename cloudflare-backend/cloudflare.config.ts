import { bindings, defineConfig, exports } from "cf/config";

export default defineConfig({
  name: "gaz-takip-api",
  main: "./src/worker.mjs",
  compatibilityDate: "2026-12-08",
  compatibilityFlags: ["nodejs_compat"],
  observability: {
    enabled: true,
    logs: {
      enabled: true,
      invocationLogs: true,
      headSamplingRate: 1,
    },
    traces: {
      enabled: true,
      headSamplingRate: 0.1,
    },
  },
  exports: {
    SyncHub: exports.durableObject({ storage: "sqlite" }),
  },
  bindings: {
    DB: bindings.d1({
      databaseId: "54b8f08c-b5aa-432b-ad36-33dd105b1146",
      databaseName: "gaz-takip-terminal-db",
    }),
    SYNC_HUB: bindings.durableObject({
      worker: "gaz-takip-api",
      exportName: "SyncHub",
    }),
    AUTH_SECRET: bindings.secret(),
  },
});
