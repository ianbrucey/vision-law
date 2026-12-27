# Brain Tool Catalog — v0.1 (DRAFT, 2026-11-04)

**The runtime-neutral manifests for every tool Ross can call.** Companion: `api-contract.md`. Each tool maps **1:1 to one API endpoint**; its handler validates inputs, calls the endpoint under the session's scoped token, and shapes the result. **No tool contains logic.** Enforcement lives in Laravel, so this catalog survives the runtime decision untouched: Agent SDK and Google ADK both consume the same manifests (over MCP — see Runtime notes).

**How to read an entry:** `tool_name` — what it does · → endpoint · **R**ead/**W**rite · Inputs: the fields that matter (full JSON Schema is generated from these at build time). Stage sets follow the protocols: Ross is *handed* only the set for the stage he is in — a drafting tool cannot be called during intake because it is not in his hands (enforcement by absence, backed by the API's stage gate).

**The sets:** Core (always) · Intake · Summary · Workspaces · Law · Battlefield · Assessment · Computation · Gaps & Discovery · Decision · Drafting · Dissection. ~60 tools total; no single protocol carries more than ~14.

---

## Core — in Ross's hands at every stage
- `brain_get_position` — load the case compass before anything else · → `GET /brain-cases/{id}/position` · R · Inputs: none (token carries the case) · *The position protocol: no session works without this first.*
- `brain_get_workspace_position` — load the current battle's compass · → `GET /workspaces/{id}/position` · R
- `brain_list_events` — read the append-only log (what changed, who changed it) · → `GET /brain-cases/{id}/events` · R · Inputs: type?, subject?, workspace_id?
- `brain_request_user_input` — ask the human, via a typed UI event (`checkpoint.v1`, `choice.v1`, `upload_request.v1`, `value_input.v1`, `confirm_write.v1`) · → `POST /brain-cases/{id}/checkpoints` · W (a checkpoint row; the human answers it in the app, never through Ross) · Inputs: type, prompt, payload, blocking

## Intake (Stage 1)
- `brain_list_documents` — slice the record: by type, tag, party, parse status · → `GET /brain-cases/{id}/documents` · R
- `brain_get_document_chunks` — read a document in page-anchored slices · → `GET /documents/{id}/chunks` · R · Inputs: document_id, pages?
- `brain_classify_document` — write a document's classification + arrival analysis (summary, key points, claims touched, conflicts) · → `PATCH /documents/{id}/analysis` · W
- `brain_tag_document` — add/remove tags (with tag_kind) · → `POST/DELETE /documents/{id}/tags` · W
- `brain_register_evidence` — register an item as evidence (kind, offered_by, label) · → `POST /brain-cases/{id}/evidence` · W
- `brain_set_admissibility` — move an item's admissibility state · → `PATCH /evidence/{id}` · W · *Exclusion cascades server-side.*
- `brain_record_narrative` — store the human's telling **verbatim** (append-only) · → `POST /brain-cases/{id}/narratives` · W
- `brain_list_narratives` · → `GET /brain-cases/{id}/narratives` · R

## Summary (Stage 2)
- `brain_get_summary` — the current orientation brief · → `GET /brain-cases/{id}/summary` · R
- `brain_upsert_summary` — write a new summary **version** (supersedes; holes written as holes; every section sourced) · → `POST /brain-cases/{id}/summaries` · W
- `brain_upsert_party` — add/update a person or org in the cast · → `POST/PATCH …/parties` · W
- `brain_list_parties` · → `GET /brain-cases/{id}/parties` · R

## Workspaces — battles are created here, at any stage
- `brain_create_workspace` — open a battle (kind, title, objective, trigger document) · → `POST /brain-cases/{id}/workspaces` · W · *Creation from an incoming document can be proposed by Ross; enrollment is the user's (checkpoint).*
- `brain_list_workspaces` · → `GET /brain-cases/{id}/workspaces` · R
- `brain_update_workspace` — status, active focus, task position · → `PATCH /workspaces/{id}` · W
- `brain_freeze_workspace_output` — freeze a consolidated snapshot (analysis / gap analysis / battle summary) · → `POST /workspaces/{id}/outputs` · W · *One-way: a frozen output never changes.*
- `brain_list_workspace_outputs` · → `GET /workspaces/{id}/outputs` · R

## Law (Stages 5 + 7)
- `brain_search_corpus` — search the cross-case authority cache before fetching anything new · → `GET /corpus/search` · R
- `brain_upsert_authority` — store a fetched authority · → `POST /brain-cases/{id}/authorities` · W · Inputs: kind, citation, source, operative_quotation, proposition, weight · *No source or no quotation → the API refuses (422). This tool is Article I's enforcement point.*
- `brain_list_authorities` — the case's working set, by claim/element · → `GET /brain-cases/{id}/authorities` · R
- `brain_link_element_authority` — attach research to an element with a stance (adverse included, same care) · → `POST /elements/{id}/authorities` · W

*Case-law **fetching** is deliberately not in this catalog: CourtListener arrives through its own MCP server. These tools store what research brought home.*

## Battlefield (Stages 4, 6, 8, 9 — claims, elements, arguments, facts)
- `brain_upsert_claim` — propose or update a claim/gate in a workspace (lineage via same_as_claim_id) · → `POST/PATCH …/claims` · W · *Enrollment is checkpoint-gated at the API.*
- `brain_list_claims` — a workspace's (or the case's) components · → `GET …/claims` · R
- `brain_upsert_element` — decompose: an element of a claim, or a premise of an argument · → `POST /claims/{id}/elements` / `POST /arguments/{id}/premises` · W · Inputs: name, definition, authority_id?, burden_party, burden_standard · *No authority → stored, flagged, pipeline-blocking (a gap, not an error).*
- `brain_upsert_argument` — a motion contention: standard, burden, necessity, relief sought, rebuttal link · → `POST/PATCH …/arguments` · W
- `brain_list_arguments` · → `GET …/arguments` · R
- `brain_upsert_fact` — create a fact atom · → `POST /brain-cases/{id}/facts` · W · Inputs: statement, state, credence, provenance, source_ref · *No provenance → 422.*
- `brain_search_facts` — slice facts by state/provenance/element/workspace · → `GET /brain-cases/{id}/facts` · R
- `brain_map_fact` — link a fact to an element with an effect (supports/undermines/context) · → `POST /elements/{id}/facts` · W
- `brain_unmap_fact` · → `DELETE /elements/{id}/facts/{fid}` · W
- `brain_search_case_text` — the finding aid over document chunks (fulltext/semantic/hybrid) · → `GET /brain-cases/{id}/search` · R · *Returns pointers. What it finds becomes case state only when pinned via the write tools above.*

## Assessment (Stage 10 — Layer 1)
- `brain_record_assessment` — record a judgment: subject (element/fact/gate/discovery response), question, call, credence, reasoning, evidence spans, authorities; adversary calls set `argues_against` · → `POST /brain-cases/{id}/assessments` · W · *The judgment layer. Nothing in this tool computes a verdict.*
- `brain_list_assessments` — by subject/assessor/workspace · → `GET …/assessments` · R

## Computation (Stages 11–12 — Layer 2, service-backed)
- `brain_run_characterization` — **request** a Battle-Sim run on a claim or an argument (posture, workspace, optional decision branch) · → `POST /claims/{id}/characterizations` / `POST /arguments/{id}/characterizations` · W (a run row, computed by the service) · *Ross supplies inputs and explains outputs; the service computes. A gray-zone result returns `review_required` and a checkpoint opens server-side.*
- `brain_get_characterization` · → `GET /characterizations/{id}` · R
- `brain_list_characterizations` — run history for a component · → `GET …/characterizations` · R

## Gaps & Discovery (cross-stage — wherever a gap is priced or pursued)
- `brain_upsert_gap` — open/price/resolve a gap (kind, element, resolution path, leverage) · → `POST/PATCH …/gaps` · W
- `brain_list_gaps` — open gaps by leverage — the sensitivity shopping list · → `GET …/gaps` · R
- `brain_create_discovery_set` — a served set, either direction · → `POST …/discovery-sets` · W
- `brain_upsert_discovery_request` — a verbatim request, targeted (gap/element/fact + purpose) · → `POST /discovery-sets/{id}/requests` · W
- `brain_record_discovery_response` — log the matched response: kind, verbatim, verified?, the fact it created · → `POST /discovery-requests/{id}/responses` · W
- `brain_record_objection` — general or specific objection, with its type · → `POST …/objections` · W
- `brain_record_production` — a production event + its document membership · → `POST …/productions` · W
- `brain_map_response_documents` — the Bates map: these documents answer this response · → `POST /discovery-responses/{id}/documents` · W
- `brain_record_privilege_entry` — a withheld document, logged · → `POST …/privilege-log` · W
- `brain_record_discovery_followup` — deficiency / conferral / motion / order, with outcome + new due date · → `POST …/discovery-followups` · W

## Decision (the judge layer)
- `brain_upsert_decision_point` — a discretion point + its question · → `POST …/decision-points` · W
- `brain_upsert_decision_branch` — a possible ruling, with structured effects · → `POST /decision-points/{id}/branches` · W
- `brain_propose_ruling` — record that the court ruled (branch + order ref) · → `POST /decision-points/{id}/decide` · W · *Checkpoint-gated: Ross proposes, the human confirms — an agent never decides that a judge decided.*

## Drafting (Stages 13–14)
- `brain_create_outline` — an outline whose sections reference components · → `POST /workspaces/{id}/outlines` · W
- `brain_create_draft` — a draft shell (kind, title, outline) · → `POST /workspaces/{id}/drafts` · W
- `brain_update_draft_blocks` — write/replace **blocks**, never whole-document round-trips · → `PATCH /drafts/{id}/blocks` · W
- `brain_set_draft_targets` — what this draft answers/advances (the traceability link) · → `POST /drafts/{id}/targets` · W
- `brain_record_verification_pass` — one of the four passes, in order, with findings · → `POST /drafts/{id}/verification-passes` · W · *A severe unresolved finding blocks `final` at the API.*
- `brain_set_draft_status` — drafting → in_review → verified → final · → `PATCH /drafts/{id}` · W

## Dissection (Stage 15 — standing, parallel)
- `brain_record_opponent_assertion` — atomize one of their assertions (span, target element, the fact it contests) · → `POST …/opponent-assertions` · W
- `brain_list_opponent_assertions` · → `GET …/opponent-assertions` · R

---

## Exemplar manifests (the pattern, in full)

```json
{ "name": "brain_upsert_authority",
  "description": "Store an authority fetched from a source. Refused without source + operative quotation.",
  "stages": ["law", "research"],
  "endpoint": "POST /api/brain/v1/brain-cases/{id}/authorities",
  "side_effects": "writes: authorities (+ brain_events entry)",
  "input_schema": { "type": "object",
    "required": ["kind", "citation", "source", "operative_quotation", "proposition"],
    "properties": {
      "kind": { "enum": ["constitution","statute","regulation","rule","case","secondary"] },
      "citation": { "type": "string" }, "title": { "type": "string" },
      "jurisdiction": { "type": "string" },
      "weight": { "enum": ["binding","persuasive"] },
      "source": { "type": "string", "description": "e.g. CourtListener + opinion id" },
      "operative_quotation": { "type": "string", "description": "byte-identical words relied on" },
      "proposition": { "type": "string" },
      "corpus_id": { "type": "integer", "description": "set when promoted from the corpus cache" } } } }
```

```json
{ "name": "brain_run_characterization",
  "description": "Request a deterministic Battle-Sim run. The service computes; you explain.",
  "stages": ["computation", "simulation"],
  "endpoint": "POST /api/brain/v1/claims/{id}/characterizations (or /arguments/{id}/…)",
  "side_effects": "writes: characterizations (+ checkpoint if gray zone)",
  "input_schema": { "type": "object", "required": ["posture"],
    "properties": {
      "posture": { "enum": ["pleading","summary_judgment","trial"] },
      "workspace_id": { "type": "integer" },
      "decision_branch_id": { "type": "integer",
        "description": "run the world where this branch was ruled" } } } }
```

## Runtime notes (why this catalog doesn't care about O-12-2)

- **Transport:** the catalog ships as an MCP server (small, stateless, Python — both runtimes are Python-first and both speak MCP; ADK via `McpToolset`, Agent SDK natively). The server is a translator: manifest in, API call out. It holds a token broker, never credentials for the database.
- **Context discipline:** ADK loads tool schemas up front, so Ross is registered per-protocol with only that stage's set (~14 max) — the stage sets above are the unit of registration on both runtimes. (Claude's deferred tool loading would also work; the sets are correct either way.)
- **Wording:** tool *descriptions* are prompt surface and will get a per-model tuning pass at wiring time. The contracts — names, schemas, endpoints, side effects — do not change when the wording does.
- **Deliberately not tools:** stage advancement is gated by checkpoints and gates, not by a tool Ross can call on himself; computation internals (the characterization math) are service code; rendering drafts to HTML is app code; filing/sending does not exist.

*Status: design draft v0.1 for Ian's review. No code written; the manifests are the contract the code will be built against.*
