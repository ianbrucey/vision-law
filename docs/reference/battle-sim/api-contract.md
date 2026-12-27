# Brain API Contract — v0.1 (DRAFT, 2026-11-04)

**The HTTP contract between Vision Law (Laravel) and anything that drives Ross** — the future runtime (Agent SDK or ADK), the thin Python MCP adapter, and the app's own UI. Companion: `tool-catalog.md` (the agent-facing manifests that map 1:1 onto these endpoints).

Design rules that govern everything below:

1. **Laravel owns the law.** Provenance, stage gates, permissions, and the supersede-never-edit discipline are enforced *here*, server-side. A caller — agent, adapter, or UI — cannot talk its way around them, because the endpoint refuses.
2. **No caller touches the database.** No SQL, no table names in requests. Callers ask for slices in domain terms (the facts mapped to this element; the open gaps above this leverage) and get domain-shaped JSON back.
3. **Computation is a service, not an agent action.** Characterization runs are endpoints that invoke deterministic code. Agents *request* runs and *read* results; the endpoint computes.
4. **Nothing leaves the building.** There are no endpoints that file, send, submit, or publish. Drafts end at `final`; the human takes them out by hand. (Article: the user acts.)

---

## Conventions

**Base path:** `/api/brain/v1` — internal API (not a public developer API). Versioned in the path; breaking changes get a new version, never a silent edit.

**Authentication — the scoped brain token.** Laravel issues a short-lived token per agent session. Claims:

```json
{ "sub": "<user id>", "matter_id": 123, "brain_case_id": 45,
  "workspace_id": 7,            // null = case-level session
  "stage": "mapping",           // the protocol the session is running
  "exp": "<short-lived>" }
```

Every request is checked against the claims: a token scoped to matter 45 cannot read matter 46; a token scoped to a workspace cannot write case-level canonical state outside what that workspace may touch; **stage claims gate the write endpoints** (see Enforcement). The runtime and the MCP adapter hold tokens, never database credentials. The app's UI uses the same API with the user's session auth instead of a brain token — one contract, two callers.

**Request/response shape.** JSON throughout. Single resource: the resource object. Collections: `{ "data": [...], "next_cursor": "..." }` (cursor pagination; page sizes server-capped). Errors, one envelope everywhere:

```json
{ "error": { "code": "provenance_required",
             "message": "An authority requires a source and an operative quotation.",
             "details": { "missing": ["operative_quotation"] } } }
```

Standard codes: `unauthorized_scope` (403), `stage_locked` (403 — the endpoint exists but not at this stage), `provenance_required` (422), `validation_failed` (422), `not_found` (404), `conflict_superseded` (409 — someone superseded the row you based that on), `gray_zone_review_required` (409 — a human checkpoint must clear first).

**Writes are explicit verbs on resources.** Creation returns the full row. "Edits" to versioned things (summaries, assessments, responses) are **new rows that supersede** — `POST` with `supersedes_id`; the API has no `PATCH` for them. Mutable working state (a claim's status, a workspace's position, a fact's state) uses `PATCH` and always appends a `brain_events` entry server-side; callers never write the event log directly.

**Idempotency.** Creation endpoints accept a caller-supplied `client_ref` (unique per brain_case); a retried call returns the original row instead of a duplicate. Agent sessions are interruptible; the API assumes retries happen.

---

## Endpoint catalog

### Position & frame
| Endpoint | Purpose |
|---|---|
| `GET /brain-cases/{id}/position` | The compass. Always the first call of any session. Returns position JSONB + stage + posture + stance + counts. |
| `PATCH /brain-cases/{id}/position` | Service/UI only — position is recomputed at stage transitions, never hand-edited by an agent. Agents advance stages via `POST /brain-cases/{id}/advance-stage` (below). |
| `POST /brain-cases/{id}/advance-stage` | Request a stage transition. Server checks the stage's gate (e.g., posture confirmed before law) and refuses with `stage_locked` + the unmet gate named. |
| `GET /brain-cases/{id}/events` | The append-only log, sliced by type/subject/workspace. Read-only. |
| `GET /brain-cases/{id}/parties` · `POST …/parties` · `PATCH …/parties/{pid}` | The cast of the case. |

### Intake — documents, evidence, narrative
| Endpoint | Purpose |
|---|---|
| `GET /brain-cases/{id}/documents` | Slice by type, tag, party, parse status. Returns brain_documents rows (not file blobs). |
| `GET /documents/{id}` | One document: metadata + analysis + tags + chunk map. |
| `GET /documents/{id}/chunks` | Page-anchored text slices (for reading in pieces, never whole-file dumps by default). |
| `PATCH /documents/{id}/analysis` | The intake agent writes classification + per-document analysis at arrival. |
| `POST /documents/{id}/tags` · `DELETE /documents/{id}/tags/{tag}` | Tagging (tag + tag_kind). |
| `POST /brain-cases/{id}/evidence` · `PATCH /evidence/{id}` | Register evidence; set admissibility (a change to `excluded` triggers the fact cascade server-side). |
| `POST /brain-cases/{id}/narratives` · `GET …/narratives` | The verbatim telling. POST is append-only; there is no edit endpoint, by design. |
| `GET /brain-cases/{id}/summary` · `POST …/summaries` | Current orientation brief; new versions supersede. |

### Workspaces — the battles
| Endpoint | Purpose |
|---|---|
| `GET /brain-cases/{id}/workspaces` · `POST …/workspaces` | List/create task workspaces (kind, objective, trigger document). |
| `GET /workspaces/{id}` · `PATCH /workspaces/{id}` | Workspace detail; status and position updates. |
| `GET /workspaces/{id}/position` | The task compass (loaded under the case compass). |
| `POST /workspaces/{id}/outputs` · `GET …/outputs` | Freeze a consolidated snapshot (v0.5 D2); list frozen outputs. Freezing is one-way. |

### Law — authorities & corpus
| Endpoint | Purpose |
|---|---|
| `GET /corpus/search` | Search the cross-case legal corpus (citation, kind, jurisdiction). |
| `GET /brain-cases/{id}/authorities` · `POST …/authorities` | Case working set. **POST enforces Article I:** no `source` or no `operative_quotation` → `422 provenance_required`. Promote-from-corpus via `corpus_id`. |
| `POST /elements/{id}/authorities` | Link research to an element with a stance (supports/adverse/distinguishes/background). |

*External research (CourtListener) is NOT part of this API — it arrives via its own MCP server. This API stores what research brought home; it does not fetch.*

### The battlefield — claims, elements, arguments, facts
| Endpoint | Purpose |
|---|---|
| `GET /workspaces/{id}/claims` · `POST …/claims` · `PATCH /claims/{id}` | Claims (incl. gates) owned by a battle; lineage via `same_as_claim_id`. Enrollment of a proposed claim is a checkpoint-gated write (see Checkpoints). |
| `GET /claims/{id}/elements` · `POST /claims/{id}/elements` · `PATCH /elements/{id}` | Element decomposition; an element POST without a defining authority succeeds but flags the claim pipeline-blocked (the gap is a row, not an error). |
| `GET /workspaces/{id}/arguments` · `POST …/arguments` · `PATCH /arguments/{id}` | Motion contentions; premises are elements parented to the argument (`POST /arguments/{id}/premises`). |
| `GET /brain-cases/{id}/facts` | The fact slice engine: filter by state, provenance, element, workspace discovered-in, text query. |
| `POST /brain-cases/{id}/facts` · `PATCH /facts/{id}` | Create fact atoms (provenance + source_ref required → 422 otherwise); state changes are PATCH + event. |
| `POST /elements/{id}/facts` · `DELETE /elements/{id}/facts/{fid}` | The map: link/unlink a fact with an effect (supports/undermines/context). |
| `GET /brain-cases/{id}/search` | Hybrid finding aid over chunks: `mode=fulltext|semantic|hybrid`, returns **pointers** (document + pages + snippet), never case state. |

### Layer 1 — assessments
| Endpoint | Purpose |
|---|---|
| `POST /brain-cases/{id}/assessments` | Record a judgment (element/fact/gate/discovery-response subject). Adversary calls carry `argues_against`. Supersedes via `supersedes_id`. |
| `GET /brain-cases/{id}/assessments` | Slice by subject, assessor, workspace. |

### Layer 2 — computation (service endpoints)
| Endpoint | Purpose |
|---|---|
| `POST /claims/{id}/characterizations` | Run Battle-Sim on a claim. Body: `{posture, workspace_id?, decision_branch_id?}`. **Deterministic:** same inputs → same run, inputs stored + hashed. Returns the run incl. band + per-element explanation + remedy result. If the band lands in the gray zone, the response carries `review_required: true` and the server opens a `gray_zone_review` checkpoint. |
| `POST /arguments/{id}/characterizations` | The same run over an argument (the OR rule). |
| `GET /characterizations/{id}` · `GET /claims/{id}/characterizations` | Read runs (history preserved). |

### Gaps & discovery
| Endpoint | Purpose |
|---|---|
| `GET /brain-cases/{id}/gaps` · `POST …/gaps` · `PATCH /gaps/{id}` | Open/resolved gaps, sliced by element, workspace, leverage. |
| `GET /brain-cases/{id}/discovery-sets` · `POST …/discovery-sets` | Sets, both directions. |
| `POST /discovery-sets/{id}/requests` · `PATCH /discovery-requests/{id}` | Verbatim requests with gap/element/fact targeting + purpose. |
| `POST /discovery-requests/{id}/responses` | Log a matched response (kind, verbatim, verified flag, fact it created). Superseding supplements supported. |
| `POST /discovery-responses/{id}/objections` · `POST /discovery-sets/{id}/objections` | Specific and general objections; status moves via PATCH. |
| `POST /brain-cases/{id}/productions` · `POST /productions/{id}/documents` | Production events and their document membership. |
| `POST /discovery-responses/{id}/documents` | **The Bates map:** which documents answer this response. |
| `POST /brain-cases/{id}/privilege-log` · `GET …/privilege-log` | Log entries as rows. |
| `POST /brain-cases/{id}/discovery-followups` | Deficiency → conferral → motion → order chain. |

### Decision points (the judge layer)
| Endpoint | Purpose |
|---|---|
| `GET /brain-cases/{id}/decision-points` · `POST …/decision-points` | Discretion points and their branches (`POST …/{id}/branches`). |
| `POST /decision-points/{id}/decide` | Record the actual ruling (branch + order ref). **Checkpoint-gated:** a human confirms; agents propose. |

### Drafting — outlines, drafts, verification
| Endpoint | Purpose |
|---|---|
| `POST /workspaces/{id}/outlines` · `GET /outlines/{id}` | Outlines whose sections reference components. |
| `POST /workspaces/{id}/drafts` · `PATCH /drafts/{id}/blocks` | Drafts as structured JSON blocks; block-level writes only (no whole-document round-trips). |
| `POST /drafts/{id}/targets` | draft_targets rows (answers/advances/supports). |
| `POST /drafts/{id}/verification-passes` | Record a pass run (citation/fact/adversarial/prose) with findings. A `failed` severe finding blocks `status → final` until findings resolve or a checkpoint records the user's waiver. |
| `PATCH /drafts/{id}` | Status moves (drafting → in_review → verified → final). |

### Checkpoints & user input
| Endpoint | Purpose |
|---|---|
| `POST /brain-cases/{id}/checkpoints` | Ross asks; a row is created and a typed UI event (per the UI-event standard: `checkpoint.v1`, `choice.v1`, `upload_request.v1`, `matter_route.v1`…) is relayed to the app's stream. The agent session blocks or continues per the event's `blocking` flag. |
| `GET /brain-cases/{id}/checkpoints?status=pending` | What's waiting on the human. |
| *(decision submission)* | The **app** records decisions (`PATCH /checkpoints/{id}` with the decision, under the user's own auth) — agents never answer their own checkpoints. |

### Dissection (standing track)
| Endpoint | Purpose |
|---|---|
| `POST /brain-cases/{id}/opponent-assertions` · `GET …/opponent-assertions` | Their filings, atomized; linked to arguments/facts they bear on. |

---

## Enforcement summary (what the API refuses, so agents can't drift)

| Rule | Enforcement |
|---|---|
| Law is retrieved, never recalled | Authority/fact writes without source + quotation/provenance → 422 |
| Stage gates (O-12-3, proposed locus: here) | Write endpoints check the token's stage claim → 403 `stage_locked` outside the protocol's tool set |
| Claims enter only on human confirmation | Claim enrollment + decision-point rulings + severe-finding waivers require a decided checkpoint → 409 `gray_zone_review_required`-style block otherwise |
| Gray zone goes to the human | Characterization responses flag it; server opens the checkpoint |
| Supersede, never edit | Versioned resources have no PATCH; corrections are new rows |
| Admissibility cascades | Setting evidence `excluded` recomputes affected fact states server-side and logs events |
| Nothing leaves the building | No endpoint files, sends, or publishes — by absence, not by policy text |

## Exemplars

**Position (the first call of every session):**
```json
GET /api/brain/v1/brain-cases/45/position
→ { "stage": "mapping", "posture": "summary_judgment", "stance": "offensive",
    "counts": { "documents": 14, "facts": 34, "claims": 3, "elements_open": 2,
                "open_gaps": 3, "pending_checkpoints": 1 },
    "next_action": "Map facts to the two open elements of Claim 1.",
    "blocked_on": null }
```

**Authority upsert, refused (Article I doing its job):**
```json
POST /api/brain/v1/brain-cases/45/authorities
{ "kind": "case", "citation": "255 Ga. App. 819", "proposition": "Peaceful entry at any hour is permitted." }
→ 422 { "error": { "code": "provenance_required",
      "message": "An authority requires a source and an operative quotation.",
      "details": { "missing": ["source", "operative_quotation"] } } }
```

**A Battle-Sim run:**
```json
POST /api/brain/v1/claims/9/characterizations
{ "posture": "summary_judgment", "workspace_id": 7 }
→ { "id": 31, "version": 4, "band": "gray_zone", "review_required": true,
    "explanation": { "center_of_gravity": "element I-3 (justification)",
                     "burden_rule_applied": ["I-5 notice — unknown at decision time resolves against burden holder"] },
    "remedy_result": { "range": [1948.47, 15257.47], "statutory_floor": "pending contract figures" },
    "inputs_hash": "…" }
```

*Status: design draft v0.1 — conventions and catalog for Ian's review. Full OpenAPI + JSON Schema generation happens at build time from these definitions and the tool manifests; nothing here is implemented yet.*
