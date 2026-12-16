## Login/logout cache pruning

`python -X utf8 -B Development/test_prune_cache.py` runs actual PruneCache, codec/projections and saved-state initialization. It checks request-local outbox protection, strict server-minute/180day boundaries, pending/private/journal/quarantine protection, count/actual-byte caps, conservative codec fallback, failed read/rollback, repeated calls and restart. Outside-retention removal is selected before serialization, then committed after required retained estimates. `MRH_SOURCE` selects extracted installer bytes. Native StabilityMonitor login/logout CPU/heap/latency remains separate.

## Paced paging transfer and queue fairness

`python -X utf8 -B Development/test_paging_transport.py` executes two independent actual TOCs and native-paced wire delivery through the actual Sync signup producer/validator/atomic apply. It covers two-sided300valid INDEX messages, whole-message fairness with a shared FIFO for ready business mutations and page responses, first/final native-send ownership, queue/response deadlines, absence/error/reentry, ACL/membership/scope/sync/combat and failed-admission cleanup, timeout/retry and old token isolation. `MRH_SOURCE` selects installer bytes; `MRH_PAGING_LEFT_SOURCE` and `MRH_PAGING_RIGHT_SOURCE` select explicit mixed peers. Existing wire/protocol2 framing and message payloads are preserved. Large OWN_ACK/OWN_REJECT replies now use the same paging path with current-coordinator/WHISPER checks; legacy receivers retain their prior unsupported-large-reply limitation. The proposal counterexample loads the actual MRC preview API and asserts no automatic plan import. Legacy peers with their own long FIFO still have their original timeout limitation; idle mixed peers and explicit retry after their backlog drains are separate checks. Native CPU/heap/raid/combat/ACK acceptance remains separate.

## Transport FIFO regression

`python -X utf8 -B Development/test_transport_fifo.py` executes the actual TOC, native-paced sender and wire receiver. It checks ordered delivery, reusable 1024-packet capacity, immediate reference release, private-page ACL, independent throttles, scope cleanup, launcher/scheduler resume, diagnostics and original native-error semantics. `MRH_SOURCE` selects extracted installer bytes. Control priority/fairness and transfer deadlines remain the next B07 change; native StabilityMonitor acceptance is separate.

## Unchanged-scope metadata bursts

`python -X utf8 -B Development/test_player_guild_context.py` proves same-scope147x559 coalescing, fresh permission/rank readers, real guild/realm/faction changes, immediate draft/native cleanup, stale jobs, mixed/reentrant notifications and error identity/recovery. MRH_SOURCE selects exact extracted installer bytes.

## Roster burst regression

`python -X utf8 -B Development/test_roster_coalescing.py -v` checks zero/one/1855-event bursts, stable deadline, fresh membership/rank/policy/UI reads, stale scope tokens, reentrant invalidation and error recovery. MRH_SOURCE can select an extracted immutable installer. The pre-fix runtime performed1855 immediate scans; native freeze reduction still requires a cold capture.

# Testing

Python 3.13 and the Lupa Lua 5.1 backend are used for portable checks.

```text
python -m pip install -r requirements-ci.txt
python Development/publication.py dependencies
python Development/publication.py ci
```

CI checks explicit publication inputs, installer roots, original-client TOCs, XML closure, Lua 5.1 syntax, deterministic/immutable archives and the behavioral commands declared in release-manifest.json. Cross-addon inputs are pinned by commit. Dependencies are checked out beside this repository under their canonical addon names.

Historical/native suites may additionally need the original WotLK ElvUI/FrameXML, old archives or private external data; these inputs are not bundled. Native UI cursor/render, protected combat behavior, cold login and raid/FPS acceptance remain separate checks. The publication workflow does not claim these from mocks.

The public suite pins the original ElvUI registry dependency. Two optional external-reference tests (original FrameXML Calendar and GroupCalendar) require locally supplied fixtures and report explicit skips when absent. Widget/API model checks do not prove native rendering or taint safety.

Local performance RC: `python -B -m unittest discover -s Development -p test_lazy_documentation.py` proves cold metadata-only help, ten-language content and package failure/combat states. Additional behavior suites are listed in release-manifest.json. No native render/FPS/taint/server acceptance is inferred.

## Required interoperability regressions and independent releases

`python Development/regression.py` runs affected installer-to-installer contracts first, then this product's declared regressions. `publication.py ci` uses the same runner before packaging. `--integration-only` runs only the affected integration baseline. Missing/failed/skipped/empty checks block; successful evidence is bound to the exact candidate addon/ZIP, selected peers and architecture. The publisher validates it before release-service access.

Compatibility depends on API/capability/data contracts, never equality of addon release labels. `integration-lock.json` hashes are reproducible test inputs, not runtime version requirements. Each release tests its own affected routes against the reviewed peer installers; unrelated addons are not fetched or required to pass their separate product regressions. Producers and consumers can be developed/released independently while incompatible protocol/schema changes still fail. The candidate's own root/dependency/SavedVariables scopes must match `integration-architecture.json`; historical peer TOCs need not equal a newer architecture snapshot.

`python Development/release_integration.py --all-contracts` audits the complete16-product reference cohort. `--cohort map.json` audits16 explicit local candidate ZIPs. Complete audits do not certify a single-addon release. External Cell changes are tested with the actual scoped source in their repair report; unrelated own releases do not depend on Cell release labels.

All16 own products and their internal modules/storage/communication/absence decisions are documented in the maintained `D:/WotLK/Addons/_Knowledge/ADDON_ARCHITECTURE.md` and the checked-in machine architecture. Changed contracts require updates to the affected product's contract snapshot, the canonical architecture and actual producer/consumer, partner absence and recovery tests. Explicit RUIS presentation adapters and MRC private paladin hand-back remain the only documented task takeovers; no implicit foreign SavedVariables writes.

Shared InspectData snapshots/metrics reach GRM without a second inspect or foreign native talent read. Fresh GUID/class/snapshot identity, complete/reliable active talents, inactive tuple preservation, stable gear, combat/native permissions/opt-in/note ACK still apply. Ready Check's response window is mandatory even with legacy settings. RaidFails packs use payload ABI1 plus full catalog validation, not matching RC numbers. Native raid/UI/font/caret/combat/taint/server ACK/FPS/Swatter acceptance remains separate from offline PASS.

## Raid Loot / Premade release regressions (2026-12-10)

`python Development/publication.py ci` runs these required checks, alongside all existing product and pinned-peer integration gates. Empty, skipped or failed mandatory checks block release.

- `python -m unittest discover -s Development -p test_integration.py`

Required compiler compatibility: the exact installer payload and inline XML scripts are checked by both pinned Lupa Lua 5.1 and LuaJIT 2.1 backends. Missing backends fail validation. Every LuaJIT function has a separate GC/numeric constant budget of 32768. Run `python -B -m unittest discover -s Development -p test_lua_compat.py` for the focused publisher regression. Native acceptance on both game clients remains separate.


0.1.6-RC1: `python -B Development/test_digest_kernel.py` compares the actual installer kernel with the frozen previous implementation on real Lua 5.1 and LuaJIT 2.1. Kernel timing is a host microbenchmark, not a raid/FPS claim.
