<div align="center">

# Mortoize's Raid Helper

[![CI](https://github.com/mortoize/RaidHelper-WOTLK/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/mortoize/RaidHelper-WOTLK/actions/workflows/ci.yml) [![RC release](https://img.shields.io/github/v/release/mortoize/RaidHelper-WOTLK?include_prereleases&sort=semver&label=release&style=flat)](https://github.com/mortoize/RaidHelper-WOTLK/releases) [![Original WoW 3.3.5a](https://img.shields.io/badge/WoW-3.3.5a-d7b56d?style=flat)](#install-and-update) [![Ten languages](https://img.shields.io/badge/languages-10-76b8e7?style=flat)](#documentation-and-languages)

[![GitHub issues](https://img.shields.io/github/issues/mortoize/RaidHelper-WOTLK?style=flat)](https://github.com/mortoize/RaidHelper-WOTLK/issues) [![Buy Me a Coffee](https://img.shields.io/badge/Buy_Me_a_Coffee-support-ffdd00?style=flat&logo=buymeacoffee&logoColor=000)](https://buymeacoffee.com/mortoize)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/logo-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/logo-light.png">
  <img src="docs/branding/logo-light.png" alt="Mortoize&#x27;s Raid Helper logo" width="720">
</picture>

**Coordinate raid events, character offers and organizer decisions around the native WotLK Calendar.**

[Download](https://github.com/mortoize/RaidHelper-WOTLK/releases/download/v0.1.5-RC1/RaidHelper-WOTLK-0.1.5-RC1.zip) · [Documentation](docs/README.md) · [Report an issue](https://github.com/mortoize/RaidHelper-WOTLK/issues) · [Support development](https://buymeacoffee.com/mortoize)

[Features](#features) · [Quick start](#quick-start) · [Install](#install-and-update) · [Languages](#documentation-and-languages) · [Help](#help-and-support)

</div>

## Features

- Work with native Calendar events and server-time context.
- Offer your own characters and supported multiple-spec choices.
- Keep private drafts separate from published compositions.
- Handle late arrivals, withdrawals and offline observations.
- Connect approved event information to the MRC Premade workflow.

## Quick start

1. Open `/mrh` and select a native Calendar event.
2. Review your character/spec offers or the available organizer view.
3. Publish or save only after checking the event's native permissions.

## Install and update

**Original World of Warcraft 3.3.5a · build 12340 · Interface 30300 · Lua 5.1.**

<!-- installer-download:start -->
**Download the installable RC ZIP:** [RaidHelper-WOTLK-0.1.5-RC1.zip](https://github.com/mortoize/RaidHelper-WOTLK/releases/download/v0.1.5-RC1/RaidHelper-WOTLK-0.1.5-RC1.zip)

Current candidate: **0.1.5-RC1** — RC prerelease. [Release notes and SHA256 checksums](https://github.com/mortoize/RaidHelper-WOTLK/releases/tag/v0.1.5-RC1). GitHub's automatic **Source code (zip)** archive is the development checkout.
<!-- installer-download:end -->

Close WoW completely, extract every addon folder from the ZIP directly into `Interface/AddOns`, enable the addon and its dependencies, then restart the entire client. Keep your own WTF/SavedVariables when updating.

Required dependencies: **ElvUI**. Install their matching original-WotLK versions separately.

<details>
<summary>Included addon folders</summary>

- `Mortoizes_RaidHelper`
- `Mortoizes_RaidHelper_Documentation`

</details>

## Documentation and languages

[English](docs/enUS/README.md) · [Magyar](docs/huHU/README.md) · [Deutsch](docs/deDE/README.md) · [Français](docs/frFR/README.md) · [Español (España)](docs/esES/README.md) · [Español (Latinoamérica)](docs/esMX/README.md) · [Русский](docs/ruRU/README.md) · [한국어](docs/koKR/README.md) · [简体中文](docs/zhCN/README.md) · [繁體中文](docs/zhTW/README.md)

Read the [complete manual index](docs/README.md) for settings, examples and troubleshooting. Fresh installations follow the original client language; enGB uses enUS. A manual selection is saved. Hungarian keeps English WoW names and terminology. Additional language catalogs include machine translation; native-speaker review is welcome. CJK/Hangul content requires suitable in-game font coverage.

Open `/ec` → this addon → **Help** for the menu-based guide, language selector and search. The guide stays inside the native ElvUI configuration tree.

## Integrations

Required: ElvUI. Optional MRC, GRM, InspectData and GearLens bridges provide supported context. MRC owns Premade/invitation templates; publishing a composition does not automatically start invitations.

## Help and support

[Report a reproducible issue](https://github.com/mortoize/RaidHelper-WOTLK/issues) with the addon version, steps and a focused Lua error. See [SUPPORT.md](SUPPORT.md) and [CONTRIBUTING.md](CONTRIBUTING.md) for reporting and translation contributions.

If the addons help you, [Buy Me a Coffee](https://buymeacoffee.com/mortoize) supports their development. Donations are optional.

<details>
<summary>For developers: source layout and validation</summary>

Runtime sources are in `Source/`; portable test/build helpers are in `Development/`. See [TESTING.md](TESTING.md), [CHANGELOG.md](CHANGELOG.md) and [the visual identity assets](docs/branding/README.md).

CI checks original Lua 5.1, the explicit TOC/XML/asset manifest and selected behavioral regressions. Its badge shows workflow status; native rendering, combat/taint and server/raid acceptance are separate checks.

</details>

## Credits and licenses

Original Mortoize code, publication tooling and new artwork use MIT. Inherited code, data, fonts, media and bundled libraries retain their own terms. See [LICENSE](LICENSE) and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

<details>
<summary>Historical source documentation (earlier releases)</summary>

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

</details>
