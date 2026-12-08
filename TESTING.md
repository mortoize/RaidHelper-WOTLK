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
