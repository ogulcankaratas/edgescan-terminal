import { DurableObject } from "cloudflare:workers";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, PUT, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
};

const TOKEN_TTL_SECONDS = 60 * 60 * 24 * 30; // 30 days
const textEncoder = new TextEncoder();
const textDecoder = new TextDecoder();

function jsonResponse(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      ...CORS_HEADERS,
    },
  });
}

function logInfo(message, extra = {}) {
  console.log(JSON.stringify({ level: "info", message, ...extra }));
}

function logError(message, error, extra = {}) {
  console.error(
    JSON.stringify({
      level: "error",
      message,
      error: error instanceof Error ? error.message : String(error),
      ...extra,
    }),
  );
}

function toBase64Url(bytes) {
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

function fromBase64Url(str) {
  const padded = str.replace(/-/g, "+").replace(/_/g, "/") +
    "=".repeat((4 - (str.length % 4)) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

async function importHmacKey(secret) {
  return crypto.subtle.importKey(
    "raw",
    textEncoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"],
  );
}

async function signToken(payload, secret) {
  const headerB64 = toBase64Url(textEncoder.encode(JSON.stringify({ alg: "HS256", typ: "JWT" })));
  const payloadB64 = toBase64Url(textEncoder.encode(JSON.stringify(payload)));
  const signingInput = `${headerB64}.${payloadB64}`;
  const key = await importHmacKey(secret);
  const sig = await crypto.subtle.sign("HMAC", key, textEncoder.encode(signingInput));
  return `${signingInput}.${toBase64Url(new Uint8Array(sig))}`;
}

async function verifyToken(token, secret) {
  if (!token || !secret) return null;
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  const [headerB64, payloadB64, sigB64] = parts;
  try {
    const key = await importHmacKey(secret);
    const valid = await crypto.subtle.verify(
      "HMAC",
      key,
      fromBase64Url(sigB64),
      textEncoder.encode(`${headerB64}.${payloadB64}`),
    );
    if (!valid) return null;
    const payload = JSON.parse(textDecoder.decode(fromBase64Url(payloadB64)));
    if (typeof payload.exp !== "number" || payload.exp < Math.floor(Date.now() / 1000)) {
      return null;
    }
    return payload;
  } catch {
    return null;
  }
}

async function timingSafeStringEqual(a, b) {
  const [hashA, hashB] = await Promise.all([
    crypto.subtle.digest("SHA-256", textEncoder.encode(String(a ?? ""))),
    crypto.subtle.digest("SHA-256", textEncoder.encode(String(b ?? ""))),
  ]);
  return crypto.subtle.timingSafeEqual(hashA, hashB);
}

function extractBearerToken(request, url) {
  const authHeader = request.headers.get("Authorization") || "";
  if (authHeader.startsWith("Bearer ")) {
    return authHeader.slice(7).trim();
  }
  return url.searchParams.get("token")?.trim() || null;
}

function formatGasTypeRow(row) {
  let defaultVolumes = [10, 40, 50];
  try {
    const parsed = JSON.parse(row.default_volumes || "[10,40,50]");
    if (Array.isArray(parsed) && parsed.length > 0) {
      defaultVolumes = parsed.map((n) => Number(n)).filter((n) => Number.isFinite(n) && n > 0);
    }
  } catch {
    // Keep fallback volumes
  }
  return {
    id: row.id,
    name: row.name,
    code: row.code,
    color_hex: row.color_hex,
    default_volumes: defaultVolumes,
    is_active: row.is_active !== 0,
    created_at: row.created_at,
  };
}

function formatProfileRow(row) {
  return {
    id: row.id,
    full_name: row.full_name,
    username: row.username,
    email: row.email ?? null,
    role: row.role,
    vehicle_plate: row.vehicle_plate ?? null,
    phone: row.phone ?? null,
    is_active: row.is_active !== 0,
  };
}

function formatCustomerRow(row) {
  return {
    ...row,
    is_active: row.is_active !== 0,
  };
}

// ============================================================================
// Durable Object: Hibernatable WebSocket Realtime Sync Hub
// ============================================================================
export class SyncHub extends DurableObject {
  async fetch(request) {
    if (request.headers.get("Upgrade") !== "websocket") {
      return new Response("Expected WebSocket upgrade", { status: 426 });
    }

    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);

    const userId = request.headers.get("X-User-Id") || "anonymous";
    this.ctx.acceptWebSocket(server, [userId]);

    try {
      server.send(
        JSON.stringify({
          type: "connected",
          connections: this.ctx.getWebSockets().length,
          timestamp: new Date().toISOString(),
        }),
      );
    } catch {
      // Ignore transient send failure on initial handshake
    }

    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws, message) {
    if (typeof message === "string" && (message === "ping" || message.includes('"ping"'))) {
      ws.send(JSON.stringify({ type: "pong", timestamp: new Date().toISOString() }));
    }
  }

  async webSocketClose(ws, code, reason) {
    try {
      if (code >= 1000 && code < 5000 && ![1004, 1005, 1006, 1015].includes(code)) {
        ws.close(code, reason);
      } else {
        ws.close();
      }
    } catch {
      // Already closed
    }
  }

  async webSocketError(ws, error) {
    logError("sync_hub_websocket_error", error);
  }

  async broadcastChange(event) {
    const payload = JSON.stringify({
      type: "sync_required",
      ...event,
      timestamp: event?.timestamp || new Date().toISOString(),
    });
    const sockets = this.ctx.getWebSockets();
    let delivered = 0;
    for (const ws of sockets) {
      try {
        if (ws.readyState === WebSocket.OPEN) {
          ws.send(payload);
          delivered++;
        }
      } catch {
        // Closed socket will be cleaned up automatically
      }
    }
    return delivered;
  }
}

// ============================================================================
// Main Worker Entrypoint
// ============================================================================
export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    const method = request.method.toUpperCase();

    if (method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    try {
      // Health Check (Public)
      if (method === "GET" && (url.pathname === "/" || url.pathname === "/api/health")) {
        const probe = await env.DB.prepare("SELECT COUNT(*) AS cylinders FROM cylinders").first();
        return jsonResponse({
          ok: true,
          service: "gaz-takip-api",
          platform: "cloudflare-workers-d1-durable-objects",
          cylinders: probe?.cylinders ?? 0,
          timestamp: new Date().toISOString(),
        });
      }

      // Login (Public - issues HMAC-SHA256 Bearer token)
      if (method === "POST" && url.pathname === "/api/auth/login") {
        const body = await request.json();
        const identifier = String(body?.identifier ?? "").trim().toLowerCase();
        const pin = String(body?.pin ?? "").trim();

        if (!identifier || !pin) {
          return jsonResponse(
            { error: "Kullanıcı adı/ad-soyad ve PIN zorunludur." },
            400,
          );
        }

        const profile = await env.DB.prepare(
          `SELECT * FROM profiles
           WHERE is_active = 1
             AND (lower(username) = ? OR lower(full_name) = ? OR lower(COALESCE(email, '')) = ?)
           LIMIT 1`,
        )
          .bind(identifier, identifier, identifier)
          .first();

        if (!profile) {
          return jsonResponse({ error: "Kullanıcı adı/ad-soyad veya PIN hatalı." }, 401);
        }

        const pinMatches = await timingSafeStringEqual(profile.pin_code, pin);
        if (!pinMatches) {
          return jsonResponse({ error: "Kullanıcı adı/ad-soyad veya PIN hatalı." }, 401);
        }

        const nowSec = Math.floor(Date.now() / 1000);
        const token = await signToken(
          {
            sub: profile.id,
            username: profile.username,
            name: profile.full_name,
            role: profile.role,
            iat: nowSec,
            exp: nowSec + TOKEN_TTL_SECONDS,
          },
          env.AUTH_SECRET,
        );

        logInfo("staff_login_success", { userId: profile.id, role: profile.role });
        return jsonResponse({
          token,
          user: formatProfileRow(profile),
        });
      }

      // All remaining /api/* routes require a valid Bearer token
      const token = extractBearerToken(request, url);
      const authUser = await verifyToken(token, env.AUTH_SECRET);
      if (!authUser) {
        return jsonResponse({ error: "Yetkisiz erişim. Lütfen tekrar giriş yapın." }, 401);
      }

      // WebSocket Realtime Upgrade -> Durable Object SyncHub
      if (method === "GET" && url.pathname === "/api/realtime") {
        const stub = env.SYNC_HUB.getByName("warehouse-global");
        const upgradeRequest = new Request(request, {
          headers: new Headers([
            ...request.headers.entries(),
            ["X-User-Id", String(authUser.sub)],
          ]),
        });
        return stub.fetch(upgradeRequest);
      }

      // Pull Full Snapshot (Batched D1 Read)
      if (method === "GET" && url.pathname === "/api/sync/pull") {
        const [usersRes, gasRes, custRes, cylRes, txRes] = await env.DB.batch([
          env.DB.prepare("SELECT * FROM profiles WHERE is_active = 1 ORDER BY full_name ASC"),
          env.DB.prepare("SELECT * FROM gas_types WHERE is_active = 1 ORDER BY name ASC"),
          env.DB.prepare("SELECT * FROM customers WHERE is_active = 1 ORDER BY name ASC"),
          env.DB.prepare("SELECT * FROM cylinders ORDER BY last_transaction_at DESC"),
          env.DB.prepare("SELECT * FROM transactions ORDER BY client_timestamp DESC LIMIT 500"),
        ]);

        return jsonResponse({
          users: (usersRes.results || []).map(formatProfileRow),
          gas_types: (gasRes.results || []).map(formatGasTypeRow),
          customers: (custRes.results || []).map(formatCustomerRow),
          cylinders: cylRes.results || [],
          transactions: txRes.results || [],
          server_time: new Date().toISOString(),
        });
      }

      // Push Offline Sync Queue Items to D1
      if (method === "POST" && url.pathname === "/api/sync/push") {
        const body = await request.json();
        const items = Array.isArray(body?.items) ? body.items : body ? [body] : [];
        if (items.length === 0) {
          return jsonResponse({ pushed: 0, synced_ids: [] });
        }

        const syncedIds = [];
        for (const item of items) {
          const entityType = String(item.entity_type || "");
          const payload = item.payload || {};
          await applySyncItem(env.DB, entityType, payload, authUser);
          if (item.id) syncedIds.push(item.id);
        }

        logInfo("sync_push_completed", {
          userId: authUser.sub,
          count: items.length,
        });

        // Notify all connected mobile devices in real-time via Durable Object RPC
        const stub = env.SYNC_HUB.getByName("warehouse-global");
        ctx.waitUntil(
          stub
            .broadcastChange({
              count: items.length,
              by: authUser.name,
            })
            .catch((err) => logError("sync_hub_broadcast_failed", err)),
        );

        return jsonResponse({
          pushed: items.length,
          synced_ids: syncedIds,
          server_time: new Date().toISOString(),
        });
      }

      // Quick Summary Endpoint for Admin/Monitoring
      if (method === "GET" && url.pathname === "/api/summary") {
        const [stockRes, dailyRes] = await env.DB.batch([
          env.DB.prepare("SELECT * FROM v_warehouse_stock_summary"),
          env.DB.prepare("SELECT * FROM v_daily_employee_stats LIMIT 50"),
        ]);
        return jsonResponse({
          warehouse_stock: stockRes.results || [],
          daily_employee_stats: dailyRes.results || [],
        });
      }

      return jsonResponse({ error: "Endpoint bulunamadı." }, 404);
    } catch (err) {
      logError("worker_request_failed", err, { method, path: url.pathname });
      return jsonResponse(
        {
          error: "Sunucu hatası oluştu.",
          detail: err instanceof Error ? err.message : String(err),
        },
        500,
      );
    }
  },
};

async function applySyncItem(db, entityType, p, authUser) {
  const nowIso = new Date().toISOString();

  switch (entityType) {
    case "gasType": {
      const volumesJson = JSON.stringify(
        Array.isArray(p.default_volumes) && p.default_volumes.length > 0
          ? p.default_volumes
          : [10, 40, 50],
      );
      await db
        .prepare(
          `INSERT INTO gas_types (id, name, code, color_hex, default_volumes, is_active)
           VALUES (?, ?, ?, ?, ?, ?)
           ON CONFLICT(name) DO UPDATE SET
             code = excluded.code,
             color_hex = excluded.color_hex,
             default_volumes = excluded.default_volumes,
             is_active = excluded.is_active`,
        )
        .bind(
          String(p.id),
          String(p.name),
          String(p.code),
          String(p.color_hex || "#1565C0"),
          volumesJson,
          p.is_active === false ? 0 : 1,
        )
        .run();
      return;
    }

    case "customer": {
      await db
        .prepare(
          `INSERT INTO customers (
             id, name, tax_number, contact_person, phone, address, city, notes, is_active, created_by, created_at, updated_at
           )
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT(id) DO UPDATE SET
             name = excluded.name,
             tax_number = excluded.tax_number,
             contact_person = excluded.contact_person,
             phone = excluded.phone,
             address = excluded.address,
             city = excluded.city,
             notes = excluded.notes,
             is_active = excluded.is_active,
             updated_at = excluded.updated_at`,
        )
        .bind(
          String(p.id),
          String(p.name),
          p.tax_number ?? null,
          p.contact_person ?? null,
          p.phone ?? null,
          p.address ?? null,
          p.city ?? null,
          p.notes ?? null,
          p.is_active === false ? 0 : 1,
          p.created_by ?? authUser.sub,
          String(p.created_at || nowIso),
          nowIso,
        )
        .run();
      return;
    }

    case "cylinder": {
      await db
        .prepare(
          `INSERT INTO cylinders (
             id, raw_qr_value, serial_number, gas_type, volume_liters,
             status, location_type, customer_id, holder_user_id,
             last_updated_by, last_updated_by_name, last_transaction_at,
             notes, created_at, updated_at
           )
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT(raw_qr_value) DO UPDATE SET
             serial_number = excluded.serial_number,
             gas_type = excluded.gas_type,
             volume_liters = excluded.volume_liters,
             status = excluded.status,
             location_type = excluded.location_type,
             customer_id = excluded.customer_id,
             holder_user_id = excluded.holder_user_id,
             last_updated_by = excluded.last_updated_by,
             last_updated_by_name = excluded.last_updated_by_name,
             last_transaction_at = excluded.last_transaction_at,
             notes = excluded.notes,
             updated_at = excluded.updated_at`,
        )
        .bind(
          String(p.id),
          String(p.raw_qr_value),
          p.serial_number ?? null,
          String(p.gas_type || "Oksijen"),
          Number(p.volume_liters || 50),
          String(p.status || "empty"),
          String(p.location_type || "warehouse"),
          p.customer_id ?? null,
          p.holder_user_id ?? null,
          p.last_updated_by ?? authUser.sub,
          p.last_updated_by_name ?? authUser.name,
          String(p.last_transaction_at || nowIso),
          p.notes ?? null,
          String(p.created_at || nowIso),
          nowIso,
        )
        .run();
      return;
    }

    case "transaction": {
      // Resolve canonical cylinder_id in case another device created the same raw_qr_value offline
      const existingCyl = await db
        .prepare("SELECT id FROM cylinders WHERE id = ? OR raw_qr_value = ? LIMIT 1")
        .bind(String(p.cylinder_id || ""), String(p.raw_qr_value || ""))
        .first();

      const resolvedCylinderId = existingCyl ? String(existingCyl.id) : String(p.cylinder_id);

      await db
        .prepare(
          `INSERT INTO transactions (
             id, cylinder_id, raw_qr_value, action_type,
             previous_status, new_status, previous_location, new_location,
             customer_id, customer_name, user_id, user_name,
             notes, batch_id, client_timestamp, synced_at
           )
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT(id) DO NOTHING`,
        )
        .bind(
          String(p.id),
          resolvedCylinderId,
          String(p.raw_qr_value),
          String(p.action_type),
          p.previous_status ?? null,
          String(p.new_status),
          p.previous_location ?? null,
          String(p.new_location),
          p.customer_id ?? null,
          p.customer_name ?? null,
          String(p.user_id || authUser.sub),
          String(p.user_name || authUser.name),
          p.notes ?? null,
          p.batch_id ?? null,
          String(p.client_timestamp || nowIso),
          nowIso,
        )
        .run();
      return;
    }

    default:
      throw new Error(`Desteklenmeyen senkronizasyon varlığı: ${entityType}`);
  }
}
