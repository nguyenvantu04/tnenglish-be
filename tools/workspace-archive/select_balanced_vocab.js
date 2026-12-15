/*
 * Chọn chính xác N từ từ harvest S English, phân bổ gần đều theo collection.
 * Không gọi mạng và không chứa thông tin xác thực.
 *
 * Ví dụ:
 *   node tools/select_balanced_vocab.js \
 *     --in=tools/vocab_harvest/harvest_2026-11-03.json \
 *     --out=tools/vocab_harvest/harvest_2026-11-03_balanced_1000.json \
 *     --total=1000
 */
const fs = require("fs");
const path = require("path");

function arg(name, fallback = null) {
  const prefix = `--${name}=`;
  const value = process.argv.find((item) => item.startsWith(prefix));
  return value ? value.slice(prefix.length) : fallback;
}

const inputPath = arg("in");
const outputPath = arg("out");
const targetTotal = Number.parseInt(arg("total", "1000"), 10);
const slugPrefix = arg("slug-prefix", "").trim();

if (!inputPath || !outputPath || !Number.isSafeInteger(targetTotal) || targetTotal <= 0) {
  console.error("Cách dùng: node tools/select_balanced_vocab.js --in=<harvest.json> --out=<output.json> --total=1000");
  process.exit(2);
}

let source;
try {
  source = JSON.parse(fs.readFileSync(inputPath, "utf8"));
} catch (error) {
  console.error(`Không đọc được harvest JSON: ${error.message}`);
  process.exit(1);
}

const collections = (source.collections || []).filter((collection) =>
  Array.isArray(collection.sets) && collection.sets.some((set) => Array.isArray(set.words) && set.words.length > 0),
);

if (collections.length === 0) {
  throw new Error("Harvest không có collection chứa từ vựng.");
}

const baseQuota = Math.floor(targetTotal / collections.length);
let remainder = targetTotal % collections.length;
const outputCollections = [];
let selectedTotal = 0;

for (const collection of collections) {
  const quota = baseQuota + (remainder-- > 0 ? 1 : 0);
  const available = collection.sets.reduce((sum, set) => sum + (set.words || []).length, 0);
  if (available < quota) {
    throw new Error(`${collection.slug}: chỉ có ${available} từ, không đủ quota ${quota}.`);
  }

  let remaining = quota;
  const selectedSets = [];
  for (const set of collection.sets) {
    if (remaining === 0) break;
    const words = (set.words || []).slice(0, remaining);
    if (words.length > 0) {
      selectedSets.push({ ...set, words });
      remaining -= words.length;
    }
  }

  const selected = quota - remaining;
  selectedTotal += selected;
  outputCollections.push({
    ...collection,
    sourceSlug: collection.slug,
    slug: `${slugPrefix}${collection.slug}`,
    sets: selectedSets,
    takenWords: selected,
    selectionQuota: quota,
    sourceAvailableWords: available,
  });
}

if (selectedTotal !== targetTotal) {
  throw new Error(`Sai tổng: đã chọn ${selectedTotal}, yêu cầu ${targetTotal}.`);
}

const output = {
  harvestedAt: source.harvestedAt,
  selectedAt: new Date().toISOString(),
  selection: {
    strategy: "balanced-by-collection-in-source-order",
    targetTotal,
    collectionCount: outputCollections.length,
    maximumQuotaDifference: 1,
    sourceFile: path.basename(inputPath),
    slugPrefix,
  },
  collections: outputCollections,
};

fs.mkdirSync(path.dirname(outputPath), { recursive: true });
fs.writeFileSync(outputPath, JSON.stringify(output, null, 2), "utf8");
console.log(`Đã chọn ${selectedTotal} từ từ ${outputCollections.length} collection -> ${outputPath}`);
for (const collection of outputCollections) {
  console.log(`${collection.slug.padEnd(30)} ${String(collection.takenWords).padStart(4)} từ / ${collection.sets.length} sets`);
}
