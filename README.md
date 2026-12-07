# FORM 19

A first-person psychological horror game set in an April 1890 telegraph office. The signal, what Elias hears, and what his hand writes are not always the same.

## Start here

1. [AGENTS.md](AGENTS.md) — commands and invariants for working on the project.
2. [Agent rules](docs/AGENT_RULES.md) — workflow, checkpoints, and acceptance criteria.
3. [Handover](docs/HANDOVER.md) — current state, known failures, and how to verify changes.
4. [Roadmap](docs/ROADMAP.md) — the only active development roadmap.

## Project map

| Path | What lives here |
| --- | --- |
| [`project.godot`](project.godot) | Open this in Godot 4.7.1 to edit the game. |
| [`scenes/`](scenes/) and [`scripts/`](scripts/) | Game scenes and code, grouped by feature: office, town, player, telegraph, UI. |
| [`data/`](data/) | Scenarios, dialogue, guidance, and other authored gameplay resources. |
| [`assets/`](assets/), [`audio/`](audio/), [`materials/`](materials/) | Art, sound, materials, and shaders. See [asset credits](docs/third_party_assets.md). |
| [`tests/`](tests/) and [`tools/`](tools/) | Regression suites, captures, asset tools, and packaging. |
| [`docs/`](docs/) | Active roadmap and handover at the top; supporting designs below. |
| [`docs/plans/`](docs/plans/) and [`docs/archive/`](docs/archive/) | Proposals to review and historical plans, respectively. Neither overrides the roadmap. |
| [`landing/`](landing/) | Standalone site, separate from the Godot game. |
| `models/` and `screenshots/` | Legacy source models and reference images; not runtime content. |

Generated files stay out of Git: captures in `.dream-loop/`, failure logs in `test_logs/`, and Windows playtest archives in `builds/windows-beta/`.

## Run from the repository root

```sh
godot --headless --path . --import
godot --path .
bash tools/run_all_tests.sh
```

On Windows without Git Bash, use `powershell -File tools/run_all_tests.ps1`. See [AGENTS.md](AGENTS.md#commands) for the console binary path and [Windows Beta](docs/beta/README_WINDOWS_BETA.md) for playtest packaging.
