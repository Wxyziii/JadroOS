# CI

The [CI workflow](ci.yml) runs on pull requests and pushes to `main`. Each job
runs in an Arch container on a GitHub-hosted runner.

| Check | Commands |
|---|---|
| `repo` | `python3 scripts/check_repo.py` |
| `desktop` | `cmake -S . -B build -G Ninja`, `cmake --build build`, `bash scripts/lint_shell.sh` |
| `services` | `cargo test --locked --offline --manifest-path services/policy/Cargo.toml` |

In the Arch dev VM, run the same commands to reproduce the checks. Shell lint
uses the Quickshell smoke fixture until `desktop/shell/` has QML files.

The workflow uses a read-only token, full commit SHAs for actions, and ephemeral
runners. Checkout leaves no token in the repository configuration. CI and
release workflow changes require cross-review. The owner configures branch
protection once checks run reliably. See [testing.md](../../docs/engineering/testing.md).
