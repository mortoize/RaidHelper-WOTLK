## 0.1.8-RC1 - 2026-12-17

- Adapt EC navigation and topic pages to ElvUI 7; retain setting owners and operational controls.
- Reviewed core: 2026.12.17-Mortoize-RC4; capability-based fallback. Native acceptance pending.

## 0.1.7-RC1

ElvUI7 cohort adapters and compatibility documentation. Ingame acceptance pending.

## 0.1.5-RC2 - 2026-12-14

Adds mandatory Lua 5.1 and LuaJIT 2.1 compiler checks for installer Lua and inline XML scripts, with separate per-function constant budgets and required compiler backends. Existing gameplay behavior, data ownership and runtime compatibility contracts are preserved. This release carries the accepted compatibility task's build safeguards; no new native raid/server or quantitative performance acceptance is claimed.

## 0.1.5-RC1 - 2026-12-11

Builds request-local outbox protection/retention maps before serialization, preserving exact retained events, fences, cache estimates and login/logout behavior. RC release of the previously installed performance candidate PerformanceS24_20261211_1. The user reports a game test without errors. Quantitative native performance and full raid/combat/server acceptance are separate; no blanket FPS or CPU improvement is claimed.

## 0.1.4 - 2026-12-10

Stable Calendar and Premade integration release. The integration harness loads the actual current Premade modules and verifies subgroup, role and invite workflows. Its integration suite is an explicit mandatory CI command, alongside existing Calendar, boundary and interoperability gates. Original WoW 3.3.5a (12340), Lua 5.1. Offline regression evidence is separate from native raid/combat/render acceptance.

## 0.1.3 - 2026-12-09

Stable release of the latest maintained 0.1.2-RC12 candidate, with audited documentation and installer metadata. Original-WotLK APIs, storage ownership, protocols and optional capability contracts are preserved; addon release labels may differ. Required interoperability and product regressions are rerun for this release. Native server/raid/render acceptance is documented separately.

# 0.1.2-RC10 — 2026-12-08, local only

## 0.1.2-RC12 (local candidate)

Unified product display colors in configuration, runtime headings and addon labels; preserve original names, locales and profile fonts.

Validation: portable Lua 5.1 and product CI; native-client rendering remains separate.

## 0.1.2-RC11 — 2026-12-09 (local RC)

Hungarian terminology and help corrections; preserve English WoW terms and multilingual aliases. Bound addon-owned button captions without changing the profile font. Existing gameplay/data/protocol contracts remain unchanged. Offline checks and native-client acceptance are separate.

Unchanged guild/realm/faction metadata notifications queue the existing roster worker. Fresh readers and permissions flush dirty data before use. Real scope changes keep immediate native/draft/job cleanup. Intermediate same-scope UI notifications are coalesced. The previously rejected RC9 missing-row guard is absent. Native acceptance remains separate.

## 0.1.2-RC8 (local, unpublished)

- Preserve the new guild roster job if a notification arrives during the scope refresh and old jobs are then cancelled. Old scope tokens are still rejected.
- Includes the RC7 burst coalescing and fresh permission/UI reads.

## 0.1.2-RC7 (local, unpublished)

- Coalesce guild roster update bursts into one scheduled refresh without extending its first deadline.
- Refresh dirty membership/ranks before permission decisions and direct roster UI reads. Preserve rank editor state; retain changes during reads and discard old scope jobs. Failed reads stay invalid and can recover.
- No persistence/protocol or operation-grant changes. Native startup/FPS acceptance requires the next controlled capture.

## 0.1.2-RC6 - 2026-12-07 (local, unpublished)



Cold startup retains help chapter metadata; complete help bodies load on first read from an optional addon. All ten languages, saved choices, search and EC help remain supported. Message tables instantiate only on first access per locale. Keep all installer folders together.

## 0.1.2-RC3 — local locale display fix

## 0.1.2-RC5 — 2026-12-07

README and visual identity RC for original WoW 3.3.5a.

- Product-specific gold/blue logo and wordmark, with light/dark artwork and local PNG/SVG assets.
- Centered README header with live CI, prerelease version, client, language, issue and support badges.
- Short features and quick start, direct installer links, ten-language manual navigation and collapsible folder/developer details.
- Existing original screenshots, accepted emblems and upstream credits are retained. The complete logo assets accompany the installable documentation.

This is an RC prerelease. This revision changes documentation, artwork and release-version metadata; gameplay behavior, saved-data schemas and integration ownership are unchanged. Existing localization and searchable EC help are retained. No additional native-client acceptance or live installation is claimed.


## 0.1.2-RC4 — 2026-12-07

Documentation and localization RC for original WoW 3.3.5a.

- Ten selectable UI/help languages: enUS, deDE, frFR, esES, esMX, ruRU, koKR, zhCN, zhTW and huHU; enGB uses enUS. New installations follow the client language and manual choices persist.
- Complete Markdown manuals and chapter-based help inside the native ElvUI /ec tree, with a language selector and cross-chapter search.
- Language names follow the selected UI language and include stable locale codes. This avoids foreign-script-only labels in the selector.
- Addon identities remain unchanged in every language. Hungarian retains English WoW names and established game terminology.
- Buy Me a Coffee support link in the documentation and generated in-game guide: https://buymeacoffee.com/mortoize.
- Existing character/guild data, native client locale, user font settings and integration ownership are preserved. No new automatic financial action is introduced.

This remains an RC prerelease. Additional language catalogs contain machine translation and welcome native-speaker review. Asian-language content requires appropriate font coverage; readable language labels alone do not provide CJK/Hangul glyphs. Native renderer/combat/server acceptance is separate from offline CI. Close WoW, back up your own SavedVariables, install every addon folder from the ZIP, and restart the entire client. Do not copy someone else's WTF files.


Language names follow the selected UI language and include ASCII locale IDs. Addon names and colored version headers retain their original English identity in every locale. No font/profile, GetLocale, protocol or SavedVariables change.

## 0.1.2-RC2 — local documentation packaging

Bundle all public root Markdown referenced by the manual. Repository source/license links remain usable from the installer. Previous unpublished candidate archives are retained. Runtime behavior is unchanged.

# Changelog

## 0.1.2-RC1 — local, unpublished

- Added all original WotLK client locales plus Hungarian, automatic client matching and manual selection.
- Added complete multilingual Markdown guides and EC chapter/search readers.
- Kept native data, player text, original dependencies and English WoW terminology in Hungarian.
- Offline verification and local packages only; no GitHub publication or live deployment.

## 0.1.1-RC3 — 2026-12-06

Publication packaging release: documented source, explicit installer manifest, component notices, portable regression checks and automatic prereleases. Existing gameplay behavior and saved-data ownership are preserved.

## 0.1.0-beta15 — 2026-12-02

## 0.1.1-RC2 — 2026-12-03

Native profile background and text colors; searchable HU/EN help tree with a readable parent and all thirteen chapter readers. Package: `Mortoizes_RaidHelper_v0.1.1-RC2.zip`. Validation and release proof: `_Knowledge/RC2Repairs_20261203/REPORT_HU.md` in the canonical collection. This RC2 package is not automatically deployed. Earlier dated reports below retain their original scope.

- Replace raw member-summary text with attendance, class-colored offers, visible note scope and a nearby Edit action. Preserve separate delivery/native errors.
- Clarify Calendar headings and weekday/day states; render long event details in scrollable sections.
- Share a class-colored group grid across published comps, publication previews and the new local `/mrh preview` sample. Add role/open-place totals, leader/own-player markers and class counts.
- Add isolated10/20/25/40-player sample choices; preserve real data and all native/network/MRC boundaries.307 Source +307 extracted tests and original ElvUI pointer checks; no deployment.

## 0.1.0-beta14 — 2026-12-02

- Group organizing actions and clarify the event heading; preserve ElvUI gold/blue skins and reachable, pooled controls.
- Remove repeated month/event scans and unnecessary GRM build reads. Bound content-keyed SHA memoization; pace background callbacks and outgoing sync index builds.
- Add optional 10-second `/mrh perf` sampling. Companion GRM 2.5.1-RC2 removes Calendar notification feedback through read-only relative offsets.
- 292 Source +292 extracted tests,18 new,47 ecosystem groups and original ElvUI pointer checks; no deployment.

## 0.1.0-beta13 — 2026-12-02

- Store native Calendar bindings in MRH, with no technical footer in the event description. Preserve full 1024-byte MRH text, disclose 255-byte native excerpt.
- Add confirmed legacy-footer cleanup and explicit reconnect after external edits; preserve event IDs/history/MRC links. Coordinator-authenticated comp sync and MRH-only edits need no fake Calendar update.
- Preserve GRM same-month reads and support positive silent warm-cache candidates. Keep real context-change, pending/delete, permissions and privacy guards.
- 274 Source and extracted-package tests each;47 ecosystem groups; original native ElvUI widgets. No deployment/WTF.

## 0.1.0-beta12 — 2026-12-02

- Default to one raid; weekly 4/8 series require an explicit choice; saved series drafts retain it.
- Replace selection-index busy detection with visible editor / observed Open-New-Close ownership. Preserve foreign edits and reconcile uncertain creations without another Add.
- Clarify uncertain save feedback; retain schema2/protocol2/MRC APIv1. Source and extracted-package validation: 225 tests each.

## 0.1.0-beta11 — 2026-12-02

- Final CalendarRepair build: initialize a cold native month safely even when the initial getter throws or returns an invalid month.
- Preserve an unowned hidden native event selection; require explicit release before acquiring the editor.
- Retain the intermediate beta10 archive and its offline proof. No deployment of either archive occurred.

## 0.1.0-beta10 — 2026-12-02

- Replace the combined native adapter with one owned API/session/operation/index/recovery engine; initialize month/defaults, handle pending/close and reject changed contexts.
- Read a fresh list and reopen after Add/Update; compare the complete native projection. Never acknowledge only the edited buffer or blindly replay an uncertain write.
- Keep missing events for reconciliation; require explicit delete intent and native pending evidence before deletion fences. Preserve history and MRC plans.
- Migrate SavedVariables to schema 2 with original v1 snapshot/quarantine. Add explicit existing-event restoration and bounded diagnostics under Sync and `/mrh recovery` / `/mrh debug`.
- Use MRH protocol 2, bracket-free MRH2 native binding, independent signup/public generations and requested immutable INDEX pages. MRC bridge API v1 remains unchanged. Update MRH peers together.
- Separate the offline server, cache and editor models, including silent rejects, stale/optimistic cache, context loss and projection catch-up. Live Warmane validation remains separate.

## 0.1.0-beta9 — 2026-12-01

Reproduced beta8 false organizer denial with native Officer Note edit still true: transient rank flags changed the saved permission fingerprint, and Refresh was inaccessible. Stabilized rank identity by index/name with legacy grant validation, retained private work across temporary reads, and split MRH/coordinator/Officer Note errors. Added owned-header Refresh in Calendar/signup/editor and Sync settings; bounded full-range lookup handles moved/renamed events and refuses absence on timeout/incomplete/conflicting results. Authorized coordinator refresh closes a natively deleted MRH event and clears its uncertain journal while retaining history/plans. Recovery no longer treats an unchanged failed cancel as applied. Evidence: Development/Revision9; live retest pending.

## 0.1.0-beta8 — 2026-12-01

Reproduced all three beta7 client symptoms against its immutable ZIP using a persisted event and cold native cache. Decoupled signup intent/automatic transport ACK from native RSVP verification and later comp selection; local coordinator saves immediately under current event/policy/epoch checks. Failed RSVP cannot block MRC candidates. Added native list refresh before lookups, detail-open callback/index barriers, refreshed discovery and cancellation preparation after relog with visible failures and fresh write guards. Preserved pending offers on reopen, correct legacy timestamp ordering, and replay accepted signup payloads after duplicate requests. MRC runtime unchanged. Evidence: Development/Revision8; live retest pending.

## 0.1.0-beta7 — 2026-12-01

Simplified signup to one owned-character row with actual known GRM builds, read-only talent/presentation resolution, explicit manual offer override, conditional arrival picker and multiline note. Fixed current-status repaint, local-coordinator acknowledgment after authority refresh, Original3.3.5 RSVP constants, semantic Accepted/Confirmed handling, accepted ACK projection, saved revision updates and explicit terminal/identity/late states. Unlinked alt offers enter organizer verification. Clarified event Premade entry; actual MRC integration verifies only accepted event offers are selectable/exported. Added native raid deletion with hardware confirmation, fingerprint/permission checks, list readback, preserved local history/plans, deletion fences and peer sync; uncertain deletion never retries the native remove automatically. Evidence: Development/Revision7. No live deployment.

## 0.1.0-beta6 — 2026-12-01

Reproduced immutable beta5 in a hardware-gated recorder: delayed CalendarAddEvent blocked, zero created events, uncertain timeout; header drag overlaps Drafts and the modal editor has no draft shortcut. First create now runs synchronously from the click; queued/background writes, native updates and later weekly events require a real save-button action. Four-value native raid/size texture selection and CalendarCanAddEvent preflight precede the native save; both create acknowledgments start readback. Human waits have no network timeout. Added editor Drafts navigation with save/discard protection and disjoint header drag areas. Uncertain draft recovery requests a fresh Calendar list before recovery or explicit retry. Error code, stage and visible message area replace generic-only failure. Corrected SetLocked/ClearLocked behavior. Evidence: Development/Revision6.

## 0.1.0-beta5 — 2026-12-01

Replaced runtime checkboxes with owned ElvUI-skinned AceGUI CheckBox widgets and multiline inputs with scrolling native MultiLineEditBox controls. Description has a140px minimum height and preserves newlines. Added Calendar header Drafts (n): guild-scoped saved-draft list, reopen, scroll, confirmed local deletion, raw-field and recurrence recovery. Invalid date order and native failures now show explicit dialogs and a fixed editor status area; empty end selection starts at event start+3h. Successful native acknowledgment selects the event and updates the editing revision. Source and extracted-package regressions include the reported12:00 end before19:30 start, subsequent correction, waitlist mouse scripts/check texture, multiline text/focus and draft reload. No native-calendar bypass or schema/protocol change. Evidence: Development/Revision5.

## 0.1.0-beta4 — 2026-12-01

Replaced the still-inert runtime dropdown path with owned, native ElvUI-skinned AceGUI Dropdown widgets and their actual cover/pullout/item callbacks. Added a reusable server-calendar date/time popup with42days, Monday-first navigation, hour/minute selectors, explicit Apply/Cancel and optional end clearing. Moving the start preserves invite/deadline/end offsets. Reflowed the form using the active profile font size and padded section boundaries. The previous beta3 client failure is recorded; actual native widget scripts and owned-pointer routing are now exercised offline, with C rendering still separate. User-authorized UI amendment: Planning/2026-11-30/AMENDMENT_2026-12-01_HU.md.

## 0.1.0-beta3 — 2026-12-01

Moved the month/week empty message below the date grid and hid event tabs until an event is selected. Kept the original ElvUI mover anchor instead of replacing its centre with TOPLEFT; default editors centre on the main window and explicitly saved positions remain respected. Native dropdown text/arrow levels, profile font and selection refresh are explicit inside ScrollChildren. Added empty/small-calendar geometry, saved/default mover and actual native dropdown helper/skin tests, plus a complete permission-save -> selection -> preview -> native-create flow. Rights, SavedVariables, approved art, MRC and wire contracts are unchanged. Proof: Development/Revision3.

## 0.1.0-beta2 — 2026-11-30

Fixed the reported nil FontString on empty native buttons and the resulting incomplete Calendar refresh. Button text regions are explicitly created and bound before styling. WotLK AceConfig rejects dialogControl on groups: named sections now retain the native InlineGroup and use a legal description decorator with pooled border restoration. Added strict blank-button and original ElvUI registry regressions; both root defects were reproduced from the immutable beta1 ZIP. No data/protocol/MRC or approved-design change. Current proof: Development/Revision2.

## 0.1.0-beta1 — 2026-11-30

Implemented the accepted native Calendar / MAIN-first signup / private MRC bridge / explicit publication plan and owned ElvUI UI. Separate native/extra acknowledgments, bounded typed MRH1 transport, requested pages, SHA256 native public anchors, journal recovery, HU/EN EC/help, approved alpha-TGA launcher, own movers and input focus. Offline evidence is in Development/Implementation. No live deployment or new license grant.

# Change log

## 2026-11-30 — planning preparation

- Named the separate calendar/signup addon Mortoize's Raid Helper, repository Mortoizes_RaidHelper.
- Confirmed native Calendar plus addon extensions as the selected foundation.
- Preserved 20 inherited design files, with SHA-256 provenance, without changing the original MRC or RaidCalendar planning copies.
- Added detailed behavior, identity/permissions, data/transport, UI/minimap/help, MRC integration, validation and decision documents.
- Prepared local GitHub structure and planning validation. No runtime addon, release ZIP, live deployment or real guild event created.

## 2026-11-30 — UI review follow-up

- Expanded the visible prototype to eight main screens, all eleven EC pages, thirteen HU/EN help chapters with a chapter picker, a three-way conflict view, nine error states, and grouped publication places.
- Added an original calendar/check SVG emblem design with 32/128px PNG previews; no game TGA or addon runtime built.
- Recorded three explicitly open product reviews: organizer permissions, free-text note visibility, and guest/late-signup policy. The earlier proposed defaults are not treated as user-confirmed decisions.
- Copied the self-contained preview to the chat's visualization directory and opened a local browser preview for review.

## 2026-11-30 — planning accepted

- Recorded explicit acceptance of the screen layouts, window sizes and original minimap emblem.
- Closed the remaining known design points; native Calendar feasibility checks remain pending.
- Saved approved artifact hashes in ACCEPTANCE.json. No runtime implementation or live test started.

## Additional release context moved from the README

## Local 0.1.2-RC10 guild-context performance (unpublished)

Unchanged guild/realm/faction metadata notifications queue the existing roster worker. Fresh readers and permissions flush dirty data before use. Real scope changes keep immediate native/draft/job cleanup. Intermediate same-scope UI notifications are coalesced. The previously rejected RC9 missing-row guard is absent. Native acceptance remains separate.

> Local unpublished candidate **0.1.2-RC8**: guild roster bursts coalesce; permission decisions still read fresh roster/rank data. Published download links below remain the last public release.


## 0.1.6-RC1 (development candidate)

Uses available native rotate/shift/bit functions for SHA-256, with arithmetic fallbacks and a per-call reusable schedule. Digest/wire bytes and SavedVariables stay compatible. Native client acceptance pending.
