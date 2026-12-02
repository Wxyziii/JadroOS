# Task board

What is being worked on right now, and what each person picks up next. Ticket details (deliverable, dependencies) are in the [roadmap](roadmap.md); this page only tracks status.

**How to update this page:** the PR that starts or finishes a ticket also changes its row here. The owner corrects it when merging if needed. GitHub PRs are the source of truth if this page and a PR disagree.

Statuses: `todo` · `in progress` · `in review` · `done` · `blocked (reason)`

## Current work: Phases 1 and 2

### Up next
| Who | Next ticket(s) | Notes |
|---|---|---|
| Owner | Issue #45 real session controls | Menu-origin confirmation, same-run config comparison, lock, PolicyKit and approved power checks |
| Codex | T2.4 production window motion and T3.1 | Issue #48 alignment and Spotlight contract |
| Claude | System menu and animations | Coordinate the combined deployment |

## Status

### Phase 0: Foundation
| Ticket | Owner | Status | PR |
|---|---|---|---|
| T0.1 Merge foundation | Owner | done | PR #1 |
| T0.2 License | Owner | done | PR #27 |
| T0.3 Dev VM + agents | Owner | done | PR #2 |
| T0.4 `dev-nested.sh` + screenshot script | Codex | done | PR #3 |
| T0.5 Spike: window list under KWin | Codex | done | PR #8 |
| T0.6 CI | Codex | done | PRs #5, #18 and #28 |
| T0.7 Design tokens | Claude | done | PR #4 |
| T0.8 Shell skeleton | Claude | done | PR #6 |

### Phase 1: Desktop core
| Ticket | Owner | Status | PR |
|---|---|---|---|
| T1.1 Wallpaper | Claude | done | PR #9 |
| T1.2 Menu bar v1 | Claude | done | PR #17 |
| T1.3 Dock v1 | Claude | done | PR #21 |
| T1.4 Window decoration | Claude | done | PR #11 |
| T1.4 CI integration follow-up | Codex | done | PRs #12 and #14 |
| T1.5 JadroOS session | Codex | done | PR #10 |
| T1.5 Nested smoke cleanup isolation | Codex | in review | Issue #49 |
| T1.5 Display-manager login repair | Codex | done | PR #43 |
| T1.6 Session defaults | Codex | done | PR #16 |
| System menu and session controls (UI, mock and session adapters) | Claude | done | PR #44 |
| Production colors and deploy tooling | Codex | done | PR #46 (issue #42) |
| Production session controls | Codex | blocked (owner session-control checks) | PR #46 (issue #45) |

### Phase 2: Window management
| Ticket | Owner | Status | PR |
|---|---|---|---|
| T2.1 Alt+Tab switcher | Claude | done | PR #23 (session integration in #25) |
| T2.2 Snap KWin script | Codex | done | PR #19 |
| T2.3 Snap layout popup | Claude | done | PR #24 |
| T2.4 Minimize-to-Dock | Claude | done | PRs #31 and #47 |
| T2.4 production window motion defaults | Codex | in review | PR #50, issue #48 |
| T2.5 Mission Control | Claude | done | PR #36 |
| T2.5 Production session and CI | Codex | done | PR #38 (issue #35) |
| T2.6 Workspace defaults + regression checklist | Codex | done | PR #20 |

### Phase 3: Spotlight + AI handoff
| Ticket | Owner | Status | PR |
|---|---|---|---|
| T3.1 Search contract | Codex | in review | PR #52, Search1 D-Bus contract and Spotlight mock fixtures |
| T3.2 Search service (Rust) | Codex | todo | |
| T3.3 Spotlight UI | Claude | blocked (T3.1; [design proposal](../design/spotlight-ui.md) in review) | |
| T3.4 Provider handoff adapter | Codex | todo | |
| T3.5 AI tabs UI | Claude | todo | |
| T3.6 Calculator / units | Claude | todo | |
| T3.7 Search integration | Codex | todo | |

### Phase 4 work started early
| Ticket | Owner | Status | PR |
|---|---|---|---|
| T4.6 Glass: shell surfaces (blur, tint, rim), requested by the owner 2026-12-02 | Claude | in review | |

### Phases 4–9
Not started. Rows are added here when the phase before them passes its exit gate. Until then, the ticket list lives only in the [roadmap](roadmap.md).

## Workload balance
Claude has more tickets in Phases 1–2 (visual work); Codex has more in Phases 3, 5 and 7. When one agent is idle waiting on a dependency, the owner can give it a ticket from the next phase whose dependencies are met, or have it cross-review the other agent's open PR.
