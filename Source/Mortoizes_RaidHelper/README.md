Mortoizes_RaidHelper 0.1.1-RC2 — 2026-12-03

Native profile background and text colors; searchable HU/EN help tree with a readable parent and all thirteen chapter readers.
RC2 package; native client verification is separate. Previous dated notes follow.

# Mortoize's Raid Helper 0.1.0-beta15

Original WotLK 3.3.5a / build 12340 / Interface 30300 / Lua 5.1; ElvUI required.

Native Calendar with MAIN-first signup offers, GRM Personal read-only character/build discovery and optional MRC Premade/public-comp bridge API v1. The native engine owns a single editor context, initializes its base month and defaults, waits for pending actions, submits each operation once, closes/reopens for independent full-field readback and retains uncertain results for explicit reconciliation. A missing list never automatically deletes an MRH raid.

SavedVariables schema 2 preserves a v1 snapshot and quarantines legacy uncertain/deleted records. No automatic native write replay on login. Guild synchronization uses protocol 2 / MRH2; upgrade MRH peers together. Independent signup/public generations and requested INDEX pages prevent unchanged-event catch-up gaps. Legacy native MRH1 tags remain readable; new tags avoid bracket-stripping calendar hooks.

`/mrh`, `/mrh calendar`, `/mrh signup`, `/mrh new`, `/mrh settings`, `/mrh help`, `/mrh sync`, `/mrh recovery`, `/mrh debug`, `/mrh perf`, `/mrh preview`.

Beta15: the member summary has attendance, a class-colored character/spec table, a guild-visible note and an Edit action beside the saved status. Pending delivery and native errors remain explicit. Event details use scrollable sections. The calendar adds weekdays, localized month names, selected/today/outside-month states and a separated event header.

Published comps and publication previews share a class-colored group grid, role/open-place totals, leader markers, own-player emphasis and class counts. `/mrh preview` opens an isolated sample with 10/20/25/40-player choices; the same action is available on the Published comp tab. Sample data lives only in that window, with no Calendar write, sync, MRC edit or real event. The beta14 performance changes and native/protocol boundaries are retained.

Beta14: organizing actions live in four gold framed sections with a compact event heading, responsive scrolling and pooled controls. Month counts use one event pass; reminder checks share a local identity context and skip unnecessary GRM build reads. Content-keyed SHA memoization is bounded to 256 entries / 4096 bytes each, memory only; every input is still encoded and checked, including in-place changes. Background callbacks have a 4 ms / 8 callback batch target. Outgoing sync indexes build in short cooperative steps and publish only completed snapshots. Schema/protocol and native verification remain unchanged.

Pair this release with GRM 2.5.1-RC2: its Personal Calendar reader no longer changes the native viewed month, removing a deferred Calendar notification feedback loop. `/mrh perf` explicitly samples MRH method CPU time and FPS for 10 seconds, restores all temporary instrumentation, and never enables scriptProfile or forces garbage collection. Offline timings are model comparisons, not measured in-game FPS improvements.

Recovery and diagnostics also live under Settings -> Sync. Checking is read-only. Restoring an existing raid uses an explicit update with a new binding epoch, not another Add. Local hiding is separate and reversible. Native title/description limits are reported before submit; no silent truncation. Private comp drafts never enter member caches or public messages. Officer Note edit administers MRH grants; per-event grants and native Calendar rights are separate.

This local beta requires the MRH-specific 12340/Warmane persistence and two-client gates before it can be described as live-verified. No live installation or SavedVariables/WTF cleanup is part of the build.

Beta12: new raids default to one event. Weekly series require an explicit editor choice. Closed Calendar selections are not editor ownership; visible or observed unclosed foreign editors remain protected. Uncertain creations are reconciled without another Add.

Beta13: native descriptions contain user text only, with no MRH marker or footer. Full text remains in MRH (1024 UTF-8 bytes); a visible preview explains a shorter native excerpt when needed. Calendar bindings use a separate nativeRecord fingerprint and authenticated MRH metadata. External edits can require explicit reconnecting in Calendar recovery; history/MRC IDs remain stable. The same panel can remove a legacy technical footer via a confirmed save. MRH-only edits and comp publication do not issue a fake Calendar update. New delegated connections need their native creator or a known prior coordinator to endorse them through MRH sync. Legacy marker reading, schema2/protocol2/MRC APIv1 remain; upgrade MRH peers together to beta13. GRM same-month reassertions are harmless, real month/editor changes still cancel prepared work. Silent warm cache can yield positive candidates only, each reopened independently; empty caches never prove deletion.
