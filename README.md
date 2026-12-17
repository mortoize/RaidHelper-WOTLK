> Current development candidate: `0.1.8-RC1`, reviewed with ElvUI `2026.12.17-Mortoize-RC4`. See [compatibility](COMPATIBILITY.md). Native acceptance is pending.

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

[Download](https://github.com/mortoize/RaidHelper-WOTLK/releases/download/v0.1.7-RC1/RaidHelper-WOTLK-0.1.6-RC1.zip) · [Documentation](docs/README.md) · [Report an issue](https://github.com/mortoize/RaidHelper-WOTLK/issues) · [Support development](https://buymeacoffee.com/mortoize)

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
**Download the installable RC ZIP:** [RaidHelper-WOTLK-0.1.6-RC1.zip](https://github.com/mortoize/RaidHelper-WOTLK/releases/download/v0.1.6-RC1/RaidHelper-WOTLK-0.1.6-RC1.zip)

Current candidate: **0.1.5-RC2** — RC prerelease. [Release notes and SHA256 checksums](https://github.com/mortoize/RaidHelper-WOTLK/releases/tag/v0.1.6-RC1). Use the installer ZIP; GitHub's automatic source archive is for development.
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

ElvUI7 feature candidate: see [required versions and upgrade/downgrade instructions](COMPATIBILITY.md). Native acceptance is pending.
