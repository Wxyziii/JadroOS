# Spotlight Search1 contract

The Spotlight UI uses the user session bus. The well-known bus name and interface are both `org.jadroos.Search1`. The object path is `/org/jadroos/Search1`. The introspection XML defines the wire format. The JSON Schema and fixtures describe the equivalent data for the UI mock and contract tests.

| Method | Input signature | Output signature | Behavior |
|---|---|---|---|
| Search | `suu` | `ua(ssssss)` | Returns a generation and ordered results in a single asynchronous reply. |
| Cancel | `u` | `b` | Cancels a pending search from the same sender. |
| Activate | `ss` | empty | Performs the local action identified by an opaque token. |
| GetCapabilities | empty | `b` | Reports whether opt-in file searching is enabled. |

## Requests and results

Send the UTF-8 query, a nonzero unsigned 32-bit generation, and a limit from 1 to 50. A query can contain up to 256 Unicode code points. D-Bus strings exclude NUL. A whitespace-only query returns an empty list. Invalid inputs return `InvalidQuery` before changing search state. The response echoes the generation and contains at most the requested number of results.

Each result is a six-string tuple in this order.

| Field | Meaning |
|---|---|
| id | Stable, opaque ID with kind-specific scope. The UI can use it to retain selection. |
| kind | `application`, `setting`, or `file`. |
| title | Localized display name or basename. |
| subtitle | Optional secondary display text, or empty. |
| icon | Theme icon name, or empty to use the UI fallback. |
| actionToken | Opaque URL-safe token scoped to the D-Bus sender and the returned generation. |

Applications come from the local desktop entries visible to the user. Settings are entries in an allowlisted local settings catalog. Files are filenames from explicitly indexed roots. Display strings are plain text. IDs and titles are capped at 512 code points, subtitles at 1024, and icon names at 128. The service sends an empty icon for values outside the schema, such as a path from a desktop entry’s `Icon=` field. Search1 sends no highlight offsets. Omit unknown result kinds from the UI. The UI never interprets display strings or IDs as command lines, HTML, file paths, or URLs.

Normalize query and searchable titles with Unicode NFKC, full case folding, and collapsed Unicode whitespace before matching. Rank by the first applicable tier in this order.

1. Exact application title.
2. Other exact title.
3. Title prefix.
4. Contiguous title substring.
5. Ordered title subsequence.

Break ties by kind (application, setting, file), normalized title, then stable ID. Use UTF-8 byte order for both string comparisons. Deduplicate by kind and ID before applying the limit. This version ranks titles only. Launch history and recency are outside Search1 ranking.

## Cancellation and availability

The service tracks generation per unique sender and releases state on disconnect. Clients number requests in increasing order within a bus connection, starting at 1, and reconnect before overflow. A syntactically valid request with a generation less than or equal to the last accepted value returns `StaleGeneration`. Accepting a new generation supersedes older work still pending and completes its method reply with `StaleGeneration`. Cancel returns true exactly once if it wins the race with completion or supersession. The pending Search reply then fails with `Cancelled`. Unknown, completed, or already cancelled generations return false.

Results already sent can arrive after the UI has started a newer search. The UI renders only replies for its newest generation that it has not cancelled and that belong to its current service owner and search view. Close clears that view and cancels pending work. When the bus name loses its owner, clear results and tokens and show the unavailable state. When a new owner appears, refresh capabilities and retry the visible query with a fresh generation. GetCapabilities reports the current file-index state. Search1 emits no capability-change signal. The UI queries capabilities when opening Spotlight and when a new service owner appears. The backend may be D-Bus activated. Use a two-second UI deadline for Search, accounting for service activation. Mark the generation unusable and attempt to cancel it if the deadline expires. Ignore any later reply for that generation even if Cancel returns false. Missing service, loss of the bus, and activation or call timeouts use the same UI unavailable state. Empty results are a successful response.

Service error names use the prefix `org.jadroos.Search1.Error.`. Clients branch on the name. Diagnostic messages omit query text, file locations, and tokens.

| Suffix | Meaning |
|---|---|
| InvalidQuery | Query, limit, or generation is outside its valid range. |
| NotAvailable | The local service cannot answer now. |
| Cancelled | Explicit cancellation won. |
| StaleGeneration | The generation was superseded, reused, or older than the last accepted generation. |
| InvalidToken | Activation token is unknown, revoked, used, or outside its allowed scope. |
| TargetGone | The identified local target has disappeared. |
| AccessDenied | The target falls outside current access or indexing permissions. |
| Internal | Unexpected local failure. |

## Local action and privacy

Activate takes an unpredictable action token issued by the service to that sender for its latest accepted generation, then an optional Wayland activation token (empty when unavailable). Unused tokens have no time-based expiry. They are discarded on supersession by a newer accepted search, sender disconnect, or service restart. Once the service accepts a token in scope, it consumes it atomically before resolving or opening the target. Failed activations, including `TargetGone` and `AccessDenied`, consume the accepted token as well. An out-of-scope request cannot consume another sender’s token. Resolve tokens to typed app, settings, or file actions and revalidate the local target and access before activation. Search1 performs no shell evaluation. On success the desktop accepted the open request. The UI can dismiss Spotlight. On failure it keeps the query and displays the error. On `InvalidToken`, refresh the current query and require a new user action before opening a refreshed result. Pass a Wayland activation token obtained for that user gesture through the desktop launch API or activated application’s launch context. Treat it as opaque, with a maximum of 4096 code points. It is separate from action authorization and can only be used for that launch. The compositor decides whether to grant focus.

Searching, building indexes, and resolving results use local resources. They never make network requests, including DNS, telemetry, and provider calls. Files are off by default. Index only explicitly authorized local directories and filename metadata. Skip files with invalid UTF-8 in any path component under an indexed root. Skip hidden entries, known secret and cache locations, symlink escapes, remote mounts, and automount traversal. Revalidate containment and access for files at activation. Disabling indexing removes indexed file entries and invalidates their tokens. Keep raw queries, results, file paths, and action tokens out of logs. Remote providers and handoff have separate interfaces and never receive Search1 queries automatically.

## Performance and verification

On the reference Arch development VM, the target is p95 under 100 ms from opening Spotlight to first paint and p95 under 150 ms from sending a local query to displaying the results. Measure at least 100 warm local queries across application, settings, file-enabled, and no-match cases. Report cold runs separately, including service activation and index state. Report hardware, fixture size, and failures. Search1 has no runtime benchmark yet.

The fixtures cover ordering, opt-in, empty queries, validation, unavailability, supersession, cancellation, late replies, restart, deadline expiry, and activation. Run `python3 -m unittest discover -s protocols/search1/tests` with Arch's `python-jsonschema` installed. CI also runs `python3 -m unittest discover -s protocols/search1/wire-tests` with Arch's `dbus` and `python-gobject`. This suite loads the contract XML into a mock responder on a disposable bus and checks unsigned generations, result tuples, typed errors, and caller-scoped cancellation and activation. Service activation, indexing, focus handover, and latency checks belong to the backend and end-to-end tickets.
