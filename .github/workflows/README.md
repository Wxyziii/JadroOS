# CI

The [CI workflow](ci.yml) runs on pull requests and pushes to `main`. Each job
runs in an Arch container on a GitHub-hosted runner.

| Check | Commands |
|---|---|
| `repo` | `python3 scripts/check_repo.py`, `python3 desktop/design-system/generate_tokens.py --check`, `python3 -m unittest discover -s desktop/design-system/tests`, `python3 -m unittest discover -s protocols/search1/tests`, `python3 -m unittest discover -s protocols/search1/wire-tests` |
| `desktop` | `cmake -S . -B build -G Ninja`, `cmake --build build`, `bash scripts/lint_shell.sh` |
| `decoration` | `cmake -S desktop/compositor/decoration -B build/decoration -G Ninja`, `cmake --build build/decoration`, `QT_QPA_PLATFORM=offscreen ctest --test-dir build/decoration --output-on-failure --no-tests=error` |
| `services` | `cargo test --locked --offline --manifest-path services/policy/Cargo.toml` |

In the Arch dev VM, run the same commands to reproduce the checks. Shell lint
uses the Quickshell smoke fixture until `desktop/shell/` has QML files.

The workflow uses a read-only token, full commit SHAs for actions, and ephemeral
runners. Checkout leaves no token in the repository configuration. CI and
release workflow changes require cross-review. The owner configures branch
protection once checks run reliably. See [testing.md](../../docs/engineering/testing.md).

The desktop job also runs the switcher and outline Qt Quick suites and lints
their standalone views. The KWin-hosted entry points are exercised in the
nested dev VM.
