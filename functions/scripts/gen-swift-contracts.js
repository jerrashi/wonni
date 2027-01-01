#!/usr/bin/env node
/**
 * gen-swift-contracts.js
 *
 * Turns the zod contract registry (functions/contracts/) into:
 *   1. contracts/generated/backend-contracts.schema.json  — JSON Schema, always
 *   2. <ios>/Generated/BackendContracts.swift              — if quicktype is available
 *
 * Run from functions/:  node scripts/gen-swift-contracts.js
 * CI should run this and fail if the generated files are out of date.
 */

const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");
const { z } = require("zod");

const {
  ALL,
  SaleDocSchema,
  MercariScrapeItemSchema,
  MercariRowLooseSchema,
  MercariBatchResultSchema,
  MercariReviewRowSchema,
  ListingFieldsSchema,
  OptionSchema,
  VariantSchema,
  ProductDocSchema,
  WeverseOrderTaskWithIdSchema,
  CarrierSchema,
  SyncSalesPlatformErrorSchema,
  EbayListingVariantGroupSchema,
  PhotoCandidateSchema,
  PendingItemSchema,
  SourceProductSchema,
  DraftProposalSchema,
  CommitErrorSchema,
  PlatformOutcomeSchema,
  PhotoSwapSchema,
  BackgroundScopeSchema,
  PlatformOutcomeStateSchema,
} = require("../contracts");

const OUT_DIR = path.join(__dirname, "..", "contracts", "generated");
const SCHEMA_PATH = path.join(OUT_DIR, "backend-contracts.schema.json");
// Adjust once the repos are merged; for now the iOS tree lives here:
const SWIFT_OUT = path.join(
  __dirname, "..", "..", "wonni", "wonni", "Generated", "BackendContracts.swift"
);

function titleCase(s) {
  return s.charAt(0).toUpperCase() + s.slice(1);
}

// quicktype's `--protocol equatable` has a known gap: it declares `Equatable`
// on a struct even when one of its stored properties is `JSONAny` (its own
// generated comment admits the compiler can't synthesize `==` for those —
// it just doesn't act on that when deciding what to declare). That struct
// then doesn't actually conform to the protocol it claims, which fails to
// compile — and it cascades: any other Equatable struct that embeds this one
// (directly, via `[T]`, or via `[String: T]`) breaks the same way, one level
// up. Fix this generically: find every struct that can't really be Equatable
// (starting from JSONAny, then propagating to fixpoint) and strip the
// conformance from all of them, so this self-corrects on every regen instead
// of needing a hand-edit.
function fixupEquatableCascade(swiftPath) {
  const src = fs.readFileSync(swiftPath, "utf8");
  const structRe = /^struct (\w+): ([^\n{]+)\{\n([\s\S]*?)\n\}\n/gm;
  const structs = [...src.matchAll(structRe)].map((m) => ({
    name: m[1],
    protocols: m[2].split(",").map((p) => p.trim()),
    body: m[3],
  }));
  const structNames = new Set(structs.map((s) => s.name));

  const notEquatable = new Set(
    structs.filter((s) => /\bJSONAny\b/.test(s.body)).map((s) => s.name)
  );
  let changed = true;
  while (changed) {
    changed = false;
    for (const s of structs) {
      if (!s.protocols.includes("Equatable") || notEquatable.has(s.name)) continue;
      // Field type references: `Type`, `Type?`, `[Type]`, `[Type]?`,
      // `[String: Type]`, `[String: Type]?` — collect the bare type name.
      const fieldTypes = [...s.body.matchAll(/^\s*let \w+: \[?(?:String\s*:\s*)?(\w+)[\]?]*/gm)]
        .map((m) => m[1]);
      if (fieldTypes.some((t) => structNames.has(t) && notEquatable.has(t))) {
        notEquatable.add(s.name);
        changed = true;
      }
    }
  }

  const fixed = src.replace(structRe, (block, name, protocolsRaw, body) => {
    if (!notEquatable.has(name)) return block;
    const fixedProtocols = protocolsRaw
      .split(",")
      .map((p) => p.trim())
      .filter((p) => p !== "Equatable")
      .join(", ");
    return `struct ${name}: ${fixedProtocols} {\n${body}\n}\n`;
  });
  fs.writeFileSync(swiftPath, fixed);
}

const definitions = {};
// `refs` names recurring nested schemas so quicktype emits a $ref'd type with
// that name, instead of inferring one from the enclosing property (e.g. an
// `items` array field would otherwise synthesize a class literally named
// "Item", colliding with the app's own SwiftData `Item` model).
function add(name, schema, refs) {
  // zod 4's native converter. Named nested schemas go in a registry so they
  // come out as `#/definitions/<Name>` $refs instead of being inlined.
  const reg = z.registry();
  for (const [refName, refSchema] of Object.entries(refs ?? {})) {
    reg.add(refSchema, { id: refName });
  }
  const js = z.toJSONSchema(schema, {
    target: "draft-7",
    // "input" keeps `.default()` fields optional, as zod-to-json-schema did.
    io: "input",
    unrepresentable: "any",
    metadata: reg,
  });
  const { definitions: defs, $schema, ...body } = js;
  definitions[name] = body;
  for (const refName of Object.keys(refs ?? {})) {
    if (defs?.[refName]) definitions[refName] = defs[refName];
  }
}

// Per-contract nested schemas that need an explicit name (see `add` above).
// Keyed by contract name; each entry names the request/response's recurring
// nested schema(s) so quicktype doesn't synthesize a type name from the
// enclosing property that happens to collide with a Swift/Foundation type
// (`Result`, `Task`) or an app type (`Carrier` in CrossPostWebView.swift).
const REQUEST_REFS = {
  recordSale: { SaleCarrier: CarrierSchema },
  markSaleShipped: { SaleCarrier: CarrierSchema },
  textToListings: { PendingItem: PendingItemSchema, SourceProduct: SourceProductSchema },
  bulkDraftsFromText: { PendingItem: PendingItemSchema, SourceProduct: SourceProductSchema },
  commitListingProposals: { DraftProposal: DraftProposalSchema, PhotoCandidate: PhotoCandidateSchema },
  recordMercariSalesBatch: { MercariBatchRow: MercariRowLooseSchema },
  removeProductBackgrounds: { BackgroundScope: BackgroundScopeSchema },
};
const RESPONSE_REFS = {
  recordMercariSalesBatch: { MercariBatchResult: MercariBatchResultSchema },
  // "rows" would otherwise synthesize a Swift struct named `Row`.
  reviewMercariSales: { MercariReviewRow: MercariReviewRowSchema },
  listWeverseOrderTasks: { WeverseOrderTaskWithId: WeverseOrderTaskWithIdSchema },
  syncSales: { SyncSalesPlatformError: SyncSalesPlatformErrorSchema },
  ebayGetListing: { EbayVariantGroup: EbayListingVariantGroupSchema },
  // The same candidate type rides on a proposal and on a chooser re-search;
  // a pending item appears in `remaining` and twice inside each decision.
  textToListings: { DraftProposal: DraftProposalSchema, PhotoCandidate: PhotoCandidateSchema, PendingItem: PendingItemSchema, SourceProduct: SourceProductSchema },
  bulkDraftsFromText: { DraftProposal: DraftProposalSchema, PhotoCandidate: PhotoCandidateSchema, PendingItem: PendingItemSchema, SourceProduct: SourceProductSchema },
  draftPhotoCandidates: { PhotoCandidate: PhotoCandidateSchema },
  // "errors" would otherwise synthesize a Swift struct named `Error`.
  commitListingProposals: { CommitError: CommitErrorSchema },
  // "platforms" / "state" would otherwise synthesize `PlatformClass` and `State`,
  // and a top-level `State` shadows SwiftUI's @State in every view.
  productUpdate: { PlatformOutcome: PlatformOutcomeSchema, PlatformOutcomeState: PlatformOutcomeStateSchema },
  removeProductBackgrounds: { PlatformOutcome: PlatformOutcomeSchema, PlatformOutcomeState: PlatformOutcomeStateSchema, PhotoSwap: PhotoSwapSchema },
};

for (const c of ALL) {
  add(`${titleCase(c.name)}Request`, c.request, REQUEST_REFS[c.name]);
  add(`${titleCase(c.name)}Response`, c.response, RESPONSE_REFS[c.name]);
}
add("SaleDoc", SaleDocSchema, { SaleCarrier: CarrierSchema });
add("MercariScrapeItem", MercariScrapeItemSchema);
add("ListingFields", ListingFieldsSchema);
add("Option", OptionSchema);
add("Variant", VariantSchema);
add("ProductDoc", ProductDocSchema);

const bundle = {
  $schema: "http://json-schema.org/draft-07/schema#",
  title: "WonniBackendContracts",
  description: "Generated from functions/contracts/. Do not edit by hand.",
  type: "object",
  properties: Object.fromEntries(
    Object.keys(definitions).map((k) => [k, { $ref: `#/definitions/${k}` }])
  ),
  definitions,
};

fs.mkdirSync(OUT_DIR, { recursive: true });
fs.writeFileSync(SCHEMA_PATH, JSON.stringify(bundle, null, 2) + "\n");
console.log(`✓ wrote ${path.relative(process.cwd(), SCHEMA_PATH)} (${ALL.length} functions, ${Object.keys(definitions).length} types)`);

// ── Swift, best-effort ─────────────────────────────────────────────────────
try {
  fs.mkdirSync(path.dirname(SWIFT_OUT), { recursive: true });
  execFileSync(
    "npx",
    [
      "--yes", "quicktype",
      "--src-lang", "schema",
      "--lang", "swift",
      "--acronym-style", "camel",
      "--sendable",
      "--protocol", "equatable",
      "-o", SWIFT_OUT,
      SCHEMA_PATH,
    ],
    { stdio: "inherit" }
  );
  fixupEquatableCascade(SWIFT_OUT);
  console.log(`✓ wrote ${path.relative(process.cwd(), SWIFT_OUT)}`);
} catch (err) {
  console.warn(
    `\n⚠ Swift not generated (${err.message}).\n` +
    `  Install quicktype and re-run, or generate manually:\n` +
    `  npx quicktype --src-lang schema --lang swift -o BackendContracts.swift ${path.relative(process.cwd(), SCHEMA_PATH)}\n`
  );
}
