// Accuracy test for the deployed scan-receipt Edge Function.
//
// Sends every photo in supabase/tests/receipt-photos/ (gitignored) through
// the real function, the way the app will: sign in as the test user, upload
// to receipts/{user id}/{uuid}.ext, call scan-receipt, delete the photo.
// Then prints a results table. Utility bill photos (task 32) go in
// receipt-photos/bills/ and get their own table.
//
// Run from the repo root:
//   node supabase/tests/scan_accuracy.mjs            (add --verbose for item names)
//
// Reads:
//   mobile/.env            SUPABASE_URL + SUPABASE_PUBLISHABLE_KEY (as the app)
//   PAYIM_TEST_EMAIL       env, default a@test.com
//   PAYIM_TEST_PASSWORD    env, required (never stored in the repo)
//   receipt-photos/expected.json   optional, typed from the paper receipts:
//     { "sok-1.jpg": { "total": "380,05", "items": 6 } }
//   receipt-photos/bills/expected.json   optional, typed from the paper bills:
//     { "ck-1.jpg": { "type": "elektrik", "amount": "412,30", "due": "2026-11-28" } }
//
// Every scan counts toward the test user's daily limit (30).
//
// No packages: Node 26 (fetch, crypto, and .ts imports with type stripping).

import { randomUUID } from "node:crypto";
import { existsSync, mkdirSync, readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { dirname, extname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { parseTurkishAmount } from "../functions/scan-receipt/amounts.ts";

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "..", "..");
const photosDir = join(here, "receipt-photos");
const billsDir = join(photosDir, "bills");
const verbose = process.argv.includes("--verbose");

const MIME_TYPES = { ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".png": "image/png", ".webp": "image/webp" };
const MAX_BYTES = 5 * 1024 * 1024;

// --- Settings ----------------------------------------------------------------

function fail(message) {
  console.error(`\n${message}\n`);
  process.exit(1);
}

function readEnvFile(path) {
  if (!existsSync(path)) fail(`${path} not found (the app's .env).`);
  const values = {};
  for (const line of readFileSync(path, "utf8").split(/\r?\n/)) {
    const match = line.match(/^\s*([A-Z_]+)\s*=\s*(.*?)\s*$/);
    if (match) values[match[1]] = match[2].replace(/^["']|["']$/g, "");
  }
  return values;
}

/** Same rule as the app: only a publishable / anon key, never a secret one. */
function isSecretKey(key) {
  if (key.startsWith("sb_secret_")) return true;
  const parts = key.split(".");
  if (parts.length !== 3) return false;
  try {
    const payload = JSON.parse(Buffer.from(parts[1], "base64url").toString());
    return payload.role === "service_role";
  } catch {
    return false;
  }
}

const env = readEnvFile(join(root, "mobile", ".env"));
const supabaseUrl = (env.SUPABASE_URL ?? "").replace(/\/+$/, "");
const apiKey = env.SUPABASE_PUBLISHABLE_KEY ?? "";
if (!supabaseUrl || !apiKey) fail("mobile/.env needs SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY.");
if (isSecretKey(apiKey)) fail("mobile/.env holds a secret/service-role key. Use the publishable key.");

const email = process.env.PAYIM_TEST_EMAIL || "a@test.com";
const password = process.env.PAYIM_TEST_PASSWORD;
if (!password) fail("Set PAYIM_TEST_PASSWORD first (see supabase/README.md).");

if (!existsSync(photosDir)) {
  mkdirSync(billsDir, { recursive: true });
  fail(`Created ${photosDir} (and bills/). Put the receipt / bill photos there and run again.`);
}
const photosIn = (dir) =>
  existsSync(dir)
    ? readdirSync(dir).filter((name) => MIME_TYPES[extname(name).toLowerCase()]).sort()
    : [];
const photos = photosIn(photosDir);
const billPhotos = photosIn(billsDir);
if (photos.length === 0 && billPhotos.length === 0) {
  fail(`No .jpg/.jpeg/.png/.webp photos in ${photosDir} or ${billsDir}.`);
}

const readExpected = (dir) => {
  const path = join(dir, "expected.json");
  return existsSync(path) ? JSON.parse(readFileSync(path, "utf8")) : {};
};
const expected = readExpected(photosDir);
const expectedBills = readExpected(billsDir);

// --- Supabase calls (plain HTTP, as the user) --------------------------------

async function signIn() {
  const response = await fetch(`${supabaseUrl}/auth/v1/token?grant_type=password`, {
    method: "POST",
    headers: { apikey: apiKey, "Content-Type": "application/json" },
    body: JSON.stringify({ email, password }),
  });
  if (!response.ok) fail(`Sign-in as ${email} failed (HTTP ${response.status}).`);
  const body = await response.json();
  return { token: body.access_token, userId: body.user.id };
}

function headers(token, extra = {}) {
  return { apikey: apiKey, Authorization: `Bearer ${token}`, ...extra };
}

async function upload(token, path, bytes, mimeType) {
  const response = await fetch(`${supabaseUrl}/storage/v1/object/receipts/${path}`, {
    method: "POST",
    headers: headers(token, { "Content-Type": mimeType }),
    body: bytes,
  });
  if (!response.ok) throw new Error(`upload failed (HTTP ${response.status})`);
}

async function remove(token, path) {
  await fetch(`${supabaseUrl}/storage/v1/object/receipts/${path}`, {
    method: "DELETE",
    headers: headers(token),
  }).catch(() => {});
}

async function scan(token, path) {
  const response = await fetch(`${supabaseUrl}/functions/v1/scan-receipt`, {
    method: "POST",
    headers: headers(token, { "Content-Type": "application/json" }),
    body: JSON.stringify({ image_path: path }),
  });
  const body = await response.json().catch(() => ({ error: `http_${response.status}` }));
  return { httpStatus: response.status, body };
}

// --- Formatting --------------------------------------------------------------

function tl(kurus) {
  if (kurus == null) return "-";
  const sign = kurus < 0 ? "-" : "";
  const abs = Math.abs(kurus);
  const lira = String(Math.floor(abs / 100)).replace(/\B(?=(\d{3})+(?!\d))/g, ".");
  return `${sign}₺${lira},${String(abs % 100).padStart(2, "0")}`;
}

function printTable(rows, columns) {
  const widths = columns.map((c) => Math.max(c.length, ...rows.map((r) => String(r[c]).length)));
  const line = (values) => values.map((v, i) => String(v).padEnd(widths[i])).join("  ");
  console.log(line(columns));
  console.log(line(widths.map((w) => "─".repeat(w))));
  for (const row of rows) console.log(line(columns.map((c) => row[c])));
}

// --- Run ---------------------------------------------------------------------

const { token, userId } = await signIn();
console.log(
  `Signed in as ${email}. Scanning ${photos.length} receipt and ${billPhotos.length} bill photo(s)...\n`,
);

/** Uploads [file], calls scan-receipt, deletes the photo again. */
async function scanFile(file, ext) {
  const path = `${userId}/${randomUUID()}${ext === ".jpeg" ? ".jpg" : ext}`;
  try {
    await upload(token, path, readFileSync(file), MIME_TYPES[ext]);
    const started = performance.now();
    const { httpStatus, body } = await scan(token, path);
    return { httpStatus, body, seconds: (performance.now() - started) / 1000 };
  } finally {
    await remove(token, path);
  }
}

const rows = [];
const results = [];

for (const photo of photos) {
  const ext = extname(photo).toLowerCase();
  const file = join(photosDir, photo);
  const row = { photo, status: "-", doc: "-", date: "-", items: "-", "sum−disc": "-", total: "-", match: "-", "vs paper": "-", warnings: "-", time: "-" };
  rows.push(row);

  if (statSync(file).size > MAX_BYTES) {
    row.status = "too large (>5 MB)";
    continue;
  }

  try {
    const { httpStatus, body, seconds } = await scanFile(file, ext);
    row.time = `${seconds.toFixed(1)} s`;
    results.push({ photo, httpStatus, seconds, body });

    if (httpStatus !== 200) {
      row.status = body.error ?? `http_${httpStatus}`;
      continue;
    }
    row.status = body.status;
    // A receipt must still be detected as a receipt (task 32).
    row.doc = body.document_type === "receipt" ? "✓" : `✗ ${body.document_type ?? "none"}`;
    row.docRight = body.document_type === "receipt";
    if (body.status !== "ok" || body.document_type === "bill") continue;

    const sum = body.items.reduce((s, item) => s + item.total_kurus, 0) - body.discount_kurus;
    row.date = body.purchased_at ? body.purchased_at.slice(0, 16).replace("T", " ") : "none";
    row.items = body.items.length;
    row["sum−disc"] = tl(sum);
    row.total = tl(body.total_kurus);
    row.match = sum === body.total_kurus ? "✓" : `✗ ${tl(sum - body.total_kurus)}`;
    row.warnings = body.warnings.length;
    row.ok = true;
    row.totalMatches = sum === body.total_kurus;

    const truth = expected[photo];
    if (truth) {
      const totalRight = parseTurkishAmount(String(truth.total)) === body.total_kurus;
      const itemsRight = truth.items == null || truth.items === body.items.length;
      row["vs paper"] = `${totalRight && itemsRight ? "✓" : "✗"} ${body.items.length}/${truth.items ?? "?"}`;
      row.paperRight = totalRight && itemsRight;
    }

    if (verbose) {
      console.log(`${photo}: ${body.merchant} (${body.badge ?? "-"}), ${body.purchased_at ?? "no date"}`);
      for (const item of body.items) {
        const warning = item.warning ? `  ⚠ ${item.warning}` : "";
        console.log(`  ${String(item.raw_name ?? "").padEnd(24)} → ${item.name.padEnd(24)} ${tl(item.total_kurus).padStart(10)}  ${item.category}${warning}`);
      }
      console.log("");
    }
  } catch (error) {
    row.status = `error: ${error.message}`;
  }
}

if (rows.length) {
  console.log("RECEIPTS");
  printTable(rows, ["photo", "status", "doc", "date", "items", "sum−disc", "total", "match", "vs paper", "warnings", "time"]);
}

// --- Bills (task 32) -----------------------------------------------------------

/** The only keys a bill answer may have (KVKK: no subscriber no, address...). */
const BILL_KEYS = ["amount_kurus", "bill_type", "company", "due_date", "period_month"];
const billRows = [];

for (const photo of billPhotos) {
  const ext = extname(photo).toLowerCase();
  const file = join(billsDir, photo);
  const row = { photo, status: "-", doc: "-", type: "-", company: "-", amount: "-", due: "-", period: "-", privacy: "-", warnings: "-", time: "-" };
  billRows.push(row);

  if (statSync(file).size > MAX_BYTES) {
    row.status = "too large (>5 MB)";
    continue;
  }

  try {
    const { httpStatus, body, seconds } = await scanFile(file, ext);
    row.time = `${seconds.toFixed(1)} s`;
    results.push({ photo: `bills/${photo}`, httpStatus, seconds, body });

    if (httpStatus !== 200) {
      row.status = body.error ?? `http_${httpStatus}`;
      continue;
    }
    row.status = body.status;
    row.scanned = true;
    row.docRight = body.document_type === "bill";
    row.doc = row.docRight ? "✓ bill" : `✗ ${body.document_type ?? "none"}`;
    if (!row.docRight) continue;

    const bill = body.bill;
    const extra = Object.keys(bill).filter((key) => !BILL_KEYS.includes(key));
    row.privacy = extra.length === 0 ? "✓" : `✗ ${extra.join(",")}`;
    row.company = bill.company ?? "-";
    row.period = bill.period_month ? bill.period_month.slice(0, 7) : "-";
    row.warnings = body.warnings.length ? body.warnings.join(",") : "0";

    const truth = expectedBills[photo];
    const mark = (right) => (right ? "✓" : "✗");
    row.type = bill.bill_type;
    row.amount = tl(bill.amount_kurus);
    row.due = bill.due_date ?? "none";
    if (truth) {
      if (truth.type) {
        row.typeRight = truth.type === bill.bill_type;
        row.type = `${mark(row.typeRight)} ${bill.bill_type}`;
      }
      if (truth.amount) {
        row.amountRight = parseTurkishAmount(String(truth.amount)) === bill.amount_kurus;
        row.amount = `${mark(row.amountRight)} ${tl(bill.amount_kurus)}`;
      }
      if (truth.due) {
        row.dueRight = truth.due === bill.due_date;
        row.due = `${mark(row.dueRight)} ${bill.due_date ?? "none"}`;
      }
    }
  } catch (error) {
    row.status = `error: ${error.message}`;
  }
}

if (billRows.length) {
  if (rows.length) console.log("");
  console.log("BILLS");
  printTable(billRows, ["photo", "status", "doc", "type", "company", "amount", "due", "period", "privacy", "warnings", "time"]);
}

// --- Summary -----------------------------------------------------------------

const scanned = rows.filter((r) => r.time !== "-");
const okRows = rows.filter((r) => r.ok);
const paperRows = rows.filter((r) => r.paperRight !== undefined);
const times = results.map((r) => r.seconds);
const percent = (part, whole) => (whole ? `${Math.round((part / whole) * 100)}%` : "-");
const share = (list, key) => {
  const judged = list.filter((r) => r[key] !== undefined);
  const right = judged.filter((r) => r[key]).length;
  return `${right}/${judged.length} (${percent(right, judged.length)})`;
};

console.log("");
if (rows.length) {
  console.log(`Receipts read as ok: ${okRows.length}/${scanned.length} (${percent(okRows.length, scanned.length)})`);
  console.log(`Detected as receipt: ${share(scanned, "docRight")}`);
  console.log(`Items add up:        ${okRows.filter((r) => r.totalMatches).length}/${okRows.length} (${percent(okRows.filter((r) => r.totalMatches).length, okRows.length)})`);
  if (paperRows.length) {
    const right = paperRows.filter((r) => r.paperRight).length;
    console.log(`Right vs paper:      ${right}/${paperRows.length} (${percent(right, paperRows.length)})`);
  }
}
if (billRows.length) {
  const billsScanned = billRows.filter((r) => r.scanned);
  console.log(`Bills detected:      ${share(billsScanned, "docRight")}`);
  console.log(`Bill type right:     ${share(billsScanned, "typeRight")}`);
  console.log(`Bill amount right:   ${share(billsScanned, "amountRight")}`);
  console.log(`Due date right:      ${share(billsScanned, "dueRight")}`);
}
if (times.length) {
  const average = times.reduce((a, b) => a + b, 0) / times.length;
  console.log(`Time:                average ${average.toFixed(1)} s, max ${Math.max(...times).toFixed(1)} s`);
}

const resultsDir = join(photosDir, "results");
mkdirSync(resultsDir, { recursive: true });
const resultsFile = join(resultsDir, `${new Date().toISOString().replace(/[:.]/g, "-")}.json`);
writeFileSync(resultsFile, JSON.stringify(results, null, 2));
console.log(`\nFull answers: ${resultsFile}`);
