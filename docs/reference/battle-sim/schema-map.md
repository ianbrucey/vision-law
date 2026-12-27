# Battle-Sim — the case data model, on one page

**What Ross stores about a case, and how Ross finds it again.**
Schema v0.1 (the battlefield) + v0.2 (the case around it), 2026-11-04.
Source files: `claims-schema-v0.1.sql`, `case-schema-v0.2.sql`. Design drafts — nothing has been run against a database.

**Vision Law** (product) → **the Brain** (agent layer) → **Battle-Sim** (claim-disposition simulation) → **Ross** (the agent). These tables are Ross's memory: not a chat thread, not a folder of files — a structured record of one case that can be queried in slices and audited end to end.

---

## The map

```mermaid
erDiagram
    matters ||--|| brain_cases : "Brain workspace attaches to"
    brain_cases ||--o{ parties : "who is in the case"
    brain_cases ||--o{ narratives : "the human telling, verbatim"
    brain_cases ||--o{ case_summaries : "versioned orientation brief"
    brain_cases ||--o{ brain_documents : "the record, classified"
    brain_cases ||--o{ workspaces : "one container per job"
    workspaces ||--o{ claims : "owns its battle's claims"
    workspaces ||--o{ arguments : "owns its battle's arguments"
    claims }o--o| claims : "lineage (same_as_claim_id)"
    workspaces ||--o{ outlines : "task output"
    workspaces ||--o{ drafts : "task output"
    workspaces ||--o{ workspace_outputs : "frozen snapshots"
    drafts }o--o{ arguments : "answers (draft_targets)"
    drafts }o--o{ claims : "advances (draft_targets)"
    brain_cases ||--o{ decision_points : "judge discretion"
    decision_points ||--o{ decision_branches : "rulings, with effects"
    brain_cases ||--o{ claims : "ours, theirs, gates"
    brain_cases ||--o{ arguments : "motion contentions"
    arguments ||--o{ elements : "premises (same machinery)"
    arguments ||--o{ characterizations : "scored with the OR rule"
    brain_cases ||--o{ facts : "atomic propositions"
    brain_cases ||--o{ gaps : "what is missing, priced"
    brain_cases ||--o{ checkpoints : "human decisions"
    brain_cases ||--o{ brain_events : "append-only log"
    brain_documents ||--o{ document_tags : "finding system"
    brain_documents ||--o{ document_chunks : "searchable text"
    brain_documents ||--o{ evidence_items : "offered as proof"
    evidence_items }o--o{ facts : "grounds (evidence_facts)"
    claims ||--o{ elements : "AND of predicates"
    elements }o--o{ authorities : "research (element_authorities)"
    authorities }o--o| legal_corpus : "promoted from cache"
    elements }o--o{ facts : "the map (element_facts)"
    elements ||--o{ assessments : "Layer 1 judgments"
    claims ||--o{ characterizations : "Layer 2 computed runs"
    gaps ||--o{ discovery_requests : "pursued via"
    discovery_sets ||--o{ discovery_requests : "served as a set"
    discovery_requests ||--o{ discovery_responses : "answered by"
    discovery_responses }o--o{ brain_documents : "the Bates map (response_documents)"
    discovery_responses ||--o{ discovery_objections : "objected in"
    discovery_objections ||--o{ privilege_log_entries : "withheld, logged"
    productions ||--o{ brain_documents : "produced (production_documents)"
    discovery_requests ||--o{ discovery_followups : "deficiency -> conferral -> motion"
    brain_documents ||--o{ opponent_assertions : "their filings, atomized"
    claims ||--o{ outlines : "argued as"
    outlines ||--o{ drafts : "written as"
    drafts ||--o{ verification_passes : "checked by 4 passes"
```

**39 tables in 8 groups:** the frame · task workspaces · the record · the law · the battlefield (claims *and* arguments) · the other side · the output · discovery.

**Governing decisions (Ian, 2026-11-04):** everything traceable — any conclusion can be walked backwards to its sources · each document is its own battle, and components live in their battle · credence is *shown* in plain-language bands, never raw numbers · the judge layer is real structure · Battle-Sim is **jurisdiction-agnostic** from day one — nothing in this schema is shaped by any one jurisdiction.

---

## A. The frame — where the case stands

### brain_cases — one Brain workspace per matter; the agent's compass
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| matter_id | FK → matters | The existing Vision Law matter (spec 006); unique |
| stage | enum | intake → … → dissection (15 stages, the-process) |
| posture | enum | Procedural posture: pleading / summary_judgment / trial |
| stance | enum | Case stance: unset / offensive / defensive / mixed |
| forum | jsonb | {court, jurisdiction, judge, case_no} |
| position | jsonb | The compact current state — counts, blockers, next action. **Loaded first, before any work, always** |
| position_summary | text | ≤ ~150-word human-readable face of the position |

### parties — everyone in the case, once
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| name | text | |
| party_type | enum | person / organization / court / agency |
| role | enum | client / opposing_party / opposing_counsel / witness / judge / expert / insurer / … |
| side | enum | ours / opponents / neutral / unknown |
| contact | jsonb | Email, phone, address — as the case needs |
| notes | text | |

### narratives — the human's own words
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| author_party_id | FK → parties | Who told it (nullable) |
| kind | text | client / attorney / witness / user |
| body | text | **Verbatim.** Never edited, never "improved" |
| recorded_via | text | typed / voice_transcript / interview |

### case_summaries — the orientation brief, versioned
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| version | int | A correction supersedes; it never edits |
| parties / chronology | jsonb | Structured, not prose-only |
| background / dispute / relief_sought | text | The case in short |
| source_refs | jsonb | Every section cites the documents/narrative it came from |
| is_current | boolean | Exactly one current version per case |

### checkpoints — every human decision, under a name
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| stage | enum | Where in the process Ross stopped to ask |
| kind | text | checkpoint / choice / confirm_write / value_input / gray_zone_review |
| prompt | text | The exact question asked |
| payload | jsonb | Options and context shown |
| decision | jsonb | The answer, once given — final |
| decided_by / decided_at | text / timestamptz | Who, when. An answered card collapses into this row |

### brain_events — the append-only log
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| event_type | text | fact_state_changed, checkpoint_decided, characterization_computed, … |
| subject | jsonb | {table, id} + before/after values |
| actor | text | User id, agent/skill, or service |
| created_at | timestamptz | Nothing in the log is ever updated or deleted |

---

## A2. Task workspaces — one container per job (v0.3)

*The case model is the war; a workspace is one battle. Added 2026-11-04, recovered from War Room v1 — where drafting lived in per-task workspaces (`WORKSPACE.json`: objective, active_focus, strategies, outlines, drafts) — and confirmed with Ian: the battle simulation for one motion gets its own container, because three weeks later a new motion needs a whole new simulation over the same case model. Task work carries a workspace stamp (a nullable `workspace_id` on assessments, characterizations, gaps, checkpoints, outlines, drafts, discovery_requests, brain_events); the canonical case record is what has no stamp.*

### workspaces
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| kind | enum | pleading / response_to_motion / own_motion / response_to_discovery / discovery_offensive / letter / hearing_prep / appeal / memo / other |
| title | text | "Opposition to Defendant's Motion to Compel" |
| objective | text | What done looks like, in the user's terms |
| trigger_document_id | FK → brain_documents | The incoming document that created the job (the motion itself); null for self-initiated work |
| status | enum | open / active / blocked / completed / closed / abandoned |
| active_focus | jsonb | v1's field: {type, id, workflow_state} |
| position | jsonb | The *task* compass — Ross loads it under the case compass |
| due_ref | text | Pointer to the calendaring deadline; spec 009 owns deadlines, the Brain never forks them |
| created_from | text | user / agent_proposed_user_confirmed / incoming_document |

### Component ownership (decided 2026-11-04 — supersedes the v0.3 arrangement)
**Claims and arguments are workspace-level items** — v1's arrangement, restored at Ian's direction. The first battle is the pleading, and its claims live in that workspace; a motion to dismiss is a new battle, and the arguments to defeat live in *its* workspace. The case level holds the shared record (facts, documents, law, parties, narrative) that every battle draws on. `claims.workspace_id` / `arguments.workspace_id` is the ownership column; `claims.same_as_claim_id` links a claim to its earlier instance in a previous battle, so a claim's history across the case is a traceable chain rather than one blurred row. (The v0.3 `workspace_components` link table is retired — ownership replaced engagement.)

---

## B. The record — documents and evidence

*The files themselves live in Vision Law's existing document store (spec 007: `documents` table + file storage + OCR). These tables are the Brain's layer over each file — what Ross actually reads.*

### brain_documents — every document, classified and analyzed at arrival
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| document_id | FK → documents | The spec 007 file record |
| title | text | "Order To Repossess" |
| description | text | What it is, in a line |
| doc_type | enum | pleading / motion / brief / letter / email / message_thread / contract / financial_record / photo / report / court_order / discovery_request / discovery_response / production / transcript / other |
| doc_date | date | The date *on* the document |
| author_party_id / recipient_party_id | FK → parties | Who wrote it, who got it |
| obtained_via | text | client upload / opponent production / court filing / … |
| bates_range | text | For opponent productions, e.g. SM-000087–000102 |
| page_count | int | |
| parse_status | enum | pending / extracted / failed — a failed page is flagged, never silently skipped |
| analysis | jsonb | Per-document analysis written at arrival: {summary, key_points, claims_touched, people_mentioned, dates_mentioned, conflicts_flagged} |

### document_tags — the finding system
| Column | Type | What it holds |
|---|---|---|
| brain_document_id | FK (PK) | |
| tag | text (PK) | |
| tag_kind | text (PK) | party / subject / claim / element / date / custom — so "the March motion" is a query, not a memory |
| created_by | text | agent or the user |

### document_chunks — the retrieval unit
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_document_id | FK | |
| seq | int | Chunk order within the document |
| page_from / page_to | int | Page anchor — every retrieved passage can be cited to a page |
| text | text | The chunk's extracted text |
| search_vector | tsvector (generated) | Full-text index (GIN) — exact words, names, citations |
| embedding | vector(1536) | Semantic index (HNSW, cosine) — meaning, not words |

### evidence_items — what is offered as proof
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| brain_document_id | FK | Nullable — testimony and physical items are evidence too |
| label | text | "Ex. C — Order To Repossess" |
| kind | text | document / testimony / physical / public_record |
| offered_by | enum | ours / opponents |
| admissibility | enum | untested / admitted / challenged / excluded |
| admissibility_note | text | Why challenged or excluded |

### evidence_facts — evidence ↔ facts link
| Column | Type | What it holds |
|---|---|---|
| evidence_id | FK (PK) | |
| fact_id | FK (PK) | The fact this item grounds. Exclude the item and the fact cascades toward UNKNOWN |

---

## C. The law — retrieved, never recalled

### legal_corpus — the cross-case authority cache
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| kind | enum | constitution / statute / regulation / rule / case / secondary |
| citation / title / jurisdiction | text | |
| source | text | e.g. CourtListener, + id/url in source_ref |
| operative_quotation | text | **The exact words relied on, byte-identical** |
| proposition | text | What the authority stands for, in our words |
| verified_at | timestamptz | Set by the citation-verification pass; verified once, reusable by every case |

### authorities — the case-local working set
Same shape as the corpus, plus: `brain_case_id` (FK), `corpus_id` (FK → legal_corpus, when promoted from the cache), and `weight` — **binding / persuasive, relative to this case's forum; stored, never assumed**. An authority row cannot exist without a source and an operative quotation — that constraint *is* Article I.

### element_authorities — research linkage
| Column | Type | What it holds |
|---|---|---|
| element_id | FK (PK) | |
| authority_id | FK (PK) | |
| stance | text (PK) | supports / adverse / distinguishes / background — adverse authority is recorded with the same care as favorable |
| note | text | |

---

## D. The battlefield — Battle-Sim itself

### claims — claims, defenses, and gates as one kind of object
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| workspace_id | FK → workspaces | The battle that owns this claim (§A2) |
| same_as_claim_id | FK → claims | Its earlier instance in a previous battle, if any — the claim's traceable lineage |
| kind | enum | claim / counterclaim / affirmative_defense / **gate** (limitations, standing, pre-suit demand — evaluated *before* the merits; a false gate ends the claim) |
| side | enum | ours / opponents (theirs are enrolled as *expected* before they're ever filed) |
| status | enum | expected / proposed / enrolled / dismissed / withdrawn / resolved |
| seq / title | int / text | Count I, "Wrongful Repossession" |
| legal_basis | text | "O.C.G.A. §§ 11-9-609, 11-9-610" |
| theory | text | The claim in one paragraph |
| party_from_id / party_against_id | FK → parties | |
| burden_profile | jsonb | v1's burden.json, as a payload: per-element weights, sub-factors, negating factors |
| remedy_model | jsonb | The damages arithmetic: components as formulas over facts, caps, fee-shifting flags |
| decision_note / created_from | text | Why held or dropped, in the user's words; claims enter only on human confirmation |

### arguments — the motion shape: contentions, not claims (v0.3)
*A pleading decomposes into claims and elements; a motion decomposes into arguments and premises — v1's defensive-strategy protocol split a motion into ATTACKS (ATTACKS.json) and analyzed each one. Same engine, different conjunction: win a claim by satisfying **every** element (AND); defeat a motion by defeating **any** argument necessary to the relief (OR).*

| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| workspace_id | FK → workspaces | The job the argument arose in (nullable: standing arguments) |
| side | enum | ours / opponents |
| parent_argument_id | FK → arguments | Arguments nest (an evidentiary fight inside the main fight) |
| rebuts_argument_id | FK → arguments | Our answer to theirs — its premises are v1's *counter-requirements*: what we must establish to defeat the attack |
| seq / title | int / text | The contention as a heading: "The FDCPA claims fail as a matter of law" |
| statement | text | The argument in a paragraph |
| kind | text | merits / procedural / evidentiary / standard / jurisdictional |
| standard_authority_id | FK → authorities | The **governing standard** (summary-judgment standard, plausibility standard) — the motion-world analogue of a defining authority |
| burden_party | enum | On a motion the movant carries the burden — stored, not assumed |
| necessity | enum | necessary_to_relief / alternative / supporting |
| relief_sought | text | What the movant asks the court to do |
| status | enum | open / winning / losing / defeated / sustained / moot / withdrawn |

### elements — the predicates a claim (or an argument) stands or falls on
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| claim_id | FK | The parent claim — **or** argument_id below; exactly one parent, enforced by CHECK |
| argument_id | FK → arguments | Set when the predicate is a motion *premise*. Everything downstream (facts map, assessments, burdens, thresholds) serves motions unchanged |
| seq / name | int / text | Pleading order; the element's name |
| definition | text | The test, as the defining authority states it |
| authority_id | FK → authorities | The source that defines this element. NULL = unsourced = **the pipeline stops at that claim** |
| burden_party | enum | ours / opponents / shared — justification elements sit on the defense |
| burden_standard | enum | preponderance / clear_and_convincing / beyond_reasonable_doubt |
| threshold | numeric | The credence the burden holder must beat (0.50 / 0.75 / 0.90 — a modeling convention, stored as one) |
| or_group | text | Elements sharing a label are alternatives (OR); everything else is AND |
| status / status_reason | enum / text | satisfied / failed / open / not_applicable — materialized by the latest Layer 2 run |

### facts — atomic propositions with provenance and a truth state
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| statement | text | ONE atomic assertion — never a paragraph |
| fact_date | date | When it happened, if datable |
| state | enum | established / asserted / disputed / unknown / refuted |
| credence | numeric 0.00–1.00 | How strongly the *evidence*, not the hope, supports it |
| provenance | enum | document / narrative / admission / testimony / public_record / opponent_document |
| source_ref | jsonb | {document, page, paragraph} or {response: "RFA 14"} — provenance or it doesn't exist |
| reliability_note | text | A narrative-only fact caps lower and never silently graduates |

### element_facts — the map itself
| Column | Type | What it holds |
|---|---|---|
| element_id | FK (PK) | |
| fact_id | FK (PK) | |
| effect | enum | supports / undermines / context |
| note | text | |

### assessments — Layer 1: recorded judgment
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| subject_type | enum | element / fact / gate_question |
| element_id / fact_id | FK | The subject (one required) |
| question | text | The semantic question, verbatim |
| call | enum | satisfied / not_satisfied / indeterminate |
| credence | numeric | The assessor's confidence in the call |
| reasoning | text | In the open — never buried in a score |
| evidence_spans | jsonb | The facts/documents relied on |
| authority_refs | jsonb | Authorities consulted, incl. analogy law fetched on demand |
| assessor / assessor_ref | enum / text | agent / adversary_agent / human / code — and which one |
| argues_against | FK → assessments | The adversary's rows link to the rows they attack |
| supersedes_id | FK → assessments | Judgments are superseded, never edited |

### characterizations — Layer 2: computed runs (Battle-Sim's output)
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| claim_id | FK | The subject — **or** argument_id; exactly one, enforced by CHECK |
| argument_id | FK → arguments | Set when the run scores a motion argument (the OR rule applies) |
| workspace_id | FK → workspaces | The job the run belongs to (nullable: case-level runs) |
| version | int | Every run preserved |
| posture | enum | The procedural posture the run assumed |
| score | numeric 0–1 | Null when a gate killed the claim |
| band | text | strong / viable / **gray_zone (0.40–0.65 → routes to the human)** / weak / not_viable / gate_failed — **shown to users in plain language only** ("too close to call — needs your review"), never as raw numbers; numbers and credences are internal (decided 2026-11-04) |
| inputs / inputs_hash | jsonb / text | The exact map state scored — any run is reproducible forever |
| explanation | jsonb | Per-element contribution + every burden-rule application |
| remedy_result | jsonb | The remedy model, computed: value or range |
| computed_by | text | Service name/version. **Code computes; agents never grade their own work** |

### decision_points + decision_branches — the judge layer (v0.5, real structure per Ian's decision)
*Discretion is where computation honestly stops — so it is modeled as branches, never a probability. Each branch states its effects on named components as data, and a Battle-Sim run can be computed per branch and reported per branch (`characterizations.decision_branch_id`).*

| decision_points column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id / workspace_id | FK | |
| title / question | text | The discretionary call, stated plainly: "Whether the court finds a genuine dispute on default" |
| deciding_actor | text | Judge / the court / agency |
| context | text | The motion or hearing where it will be decided |
| status | enum | open / decided / moot |
| decided_branch_id | FK → decision_branches | Filled when the ruling lands |
| decision_ref | jsonb | The order itself, once it exists |

| decision_branches column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| decision_point_id | FK | |
| label | text | "Granted" / "Denied" / "Granted in part" |
| effects | jsonb | [{component, effect}] — what this ruling *does* to elements, claims, arguments, as data |

*The record-building moves that argue for a branch are `gaps` rows with `decision_branch_id` set — priced and tracked like every other gap.*

### gaps — what is missing, priced
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| element_id | FK | The element the gap starves (nullable) |
| kind | enum | missing_fact / missing_authority / missing_document / unanswered_question |
| description | text | |
| resolution_path | text | "Ask the client for X" / "Discovery: Rog 22" / … |
| leverage | numeric | Sensitivity output: the outcome swing if this gap resolves |
| status | enum | open / resolved / accepted_risk / waived |
| due_context | text | "needed before filing", "discovery", "before SJ" |

### discovery_requests — gaps, pursued in the real world
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| set_id | FK → discovery_sets | The served set it belongs to (§G) |
| gap_id / element_id / fact_id | FK | What it pursues — a gap, the element it serves, and the specific fact it hunts |
| purpose | text | prove_element / negate_element / identify_witness / identify_document / authenticate / impeach / damages / foundation |
| instrument | text | RFA / ROG / RFP / deposition / subpoena |
| set_label / request_no | text / int | "Plaintiff's First Set", No. 22 |
| verbatim_text | text | The request as served, word for word |
| served_on | date | |
| status | enum | The roll-up: draft / served / answered / answered_deficient / objected_only / produced / produced_partial / not_produced / withdrawn_from_dispute |
| response_summary | text | The one-line digest; the full record is `discovery_responses` (§G) |

---

## E. The other side — dissection

### opponent_assertions — their filings, atomized like ours
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| source_document_id | FK → brain_documents | The filing it came from |
| assertion | text | One assertion, atomic |
| span | jsonb | {page, paragraph, quote} |
| target_element_id | FK → elements | The element (ours or theirs) it bears on |
| fact_id | FK → facts | The fact it creates or contests |

*(Their claims and defenses themselves live in `claims` with side='opponents' — one model, both armies.)*

---

## F. The output — what Battle-Sim produces

### outlines
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id / claim_id | FK | |
| version | int | |
| structure | jsonb | Sections → the elements, facts, and authorities each section argues |
| status | text | draft / approved / superseded |

### drafts
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id / outline_id | FK | |
| kind | enum | letter / pleading / motion / response / memo / other |
| title | text | |
| blocks | jsonb | The document as typed JSON blocks — v1's converged format |
| render_ref | text | Pointer to the rendered HTML (freestyle letters) or the template render (pleadings) |
| status | text | drafting / in_review / verified / final / superseded |

### verification_passes — the four gates before anything is final
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| draft_id | FK | |
| pass | enum | **citation → fact → adversarial → prose**, in that order |
| status | text | pending / passed / failed / waived |
| findings | jsonb | [{severity, location, issue, resolution}] — a severe finding blocks until resolved or waived by the user, on the record |
| run_by / run_at | text / timestamptz | |

### draft_targets — why a draft says what it says (v0.5)
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | Surrogate (same nullable-component lesson as before) |
| draft_id | FK → drafts | |
| claim_id / argument_id | FK | Exactly one — the component this draft addresses |
| role | text | answers / advances / supports |

*The traceability chain, complete: draft → target → premises → facts → assessments → the run that priced them.*

### workspace_outputs — consolidated outputs, frozen (v0.5)
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| workspace_id | FK → workspaces | |
| kind | enum | consolidated_analysis / gap_analysis / battle_summary / custom |
| payload | jsonb | The frozen content — v1's consolidated summary + gap analysis, as a stored snapshot |
| inputs_hash | text | The model state it was frozen from — it never silently changes afterwards |
| generated_by | text | Agent/skill or service + version |

---

## G. Discovery — the evidence supply chain (v0.4)

*Modeled on the way it was worked by hand on SnatchMasters (2026-11-04): claim → elements → what each element needs → questions → what came back → matched answers → what is still missing prices the next fight. The chain is traversable in both directions, every hop a row: **gap → request → response → fact → element**.*

### discovery_sets — the served unit
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| workspace_id | FK → workspaces | Discovery usually runs as its own task workspace |
| direction | enum | served_by_us / served_on_us — the same tables run both directions |
| propounding_party_id / responding_party_id | FK → parties | |
| label | text | "Plaintiff's First Set of Written Discovery" |
| instruments | text | RFA, ROG, RFP… |
| served_on / served_via | date / text | |
| response_due | date | The operative deadline; calendaring owns the reminder, this is the record |
| status | text | draft / served / responses_due / responded / responded_deficient / supplemented / closed |

### discovery_responses — what came back, matched 1:1
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| request_id | FK → discovery_requests | The match: every response answers exactly one request |
| response_kind | enum | answer / admission / denial / cannot_admit_or_deny / objection_only / answer_with_objections / production_reference / no_response |
| verbatim_text | text | The response as served, word for word |
| responded_on | date | |
| verified | boolean | Interrogatory answers **under oath** — counsel's signature is not verification, and the difference is a weapon, so it's a column |
| verification_document_id | FK → brain_documents | The sworn verification, when one exists |
| is_current / supersedes_id | boolean / FK | Supplements supersede; the history stays |
| fact_id | FK → facts | The fact this response created (an admission) or killed — closes response → fact → element |

*Whether a response is **complete** is a judgment, not a status — evaluations are `assessments` with subject `discovery_response` (Layer 1, with reasoning a conferral letter can quote).*

### discovery_objections — objections are claims too
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| set_id / request_id / response_id | FK | General (whole set) or specific (one request/response) |
| objection_type | text | privilege / work_product / overbroad / unduly_burdensome / relevance / form / compound / vague / confidentiality / proportionality |
| verbatim_text | text | |
| asserted_by | enum | ours / opponents — entered, never defaulted |
| status | text | asserted / withdrawn / waived / sustained / overruled / pending_ruling — conferral and motion practice move it |
| privilege_log_required | boolean | With §privilege_log_entries, a required-but-empty log is a countable gap |

### productions — a production is an event
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| producing_party_id | FK → parties | |
| label | text | "Defendant's Second Production" |
| produced_on | date | |
| bates_from / bates_to | text | The production's range |
| page_count | int | |
| cover_document_id | FK → brain_documents | Cover letter / index, if any |

### production_documents + response_documents — the Bates map
| Table | What it holds |
|---|---|
| production_documents | production_id × brain_document_id — which documents were in this production |
| response_documents | response_id × brain_document_id — which documents answer this request. **"Has produced" with no rows here is an unproven assertion, and now it's queryable as one** |

### privilege_log_entries — the log as data
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id / objection_id / request_id | FK | |
| doc_date / author / recipients | date / text | As described in the log — the document itself is withheld |
| description | text | |
| privilege_asserted | text | attorney_client / work_product / other |

### discovery_followups — the dispute lifecycle
| Column | Type | What it holds |
|---|---|---|
| id | bigint PK | |
| brain_case_id | FK | |
| set_id / request_id | FK | Set-wide or one request |
| kind | enum | deficiency_notice / conferral / meet_and_confer_letter / motion_to_compel / order / supplementation / protective_order |
| occurred_on | date | |
| summary | text | |
| document_id | FK → brain_documents | The letter, the motion, the order |
| workspace_id | FK → workspaces | A motion to compel is its own task workspace |
| outcome / new_due_date | text / date | "Supplement by Nov 18, 2026" — and the clock it sets |

---

## Storage & retrieval — how Ross finds things

This is the part that makes the model work, and it's worth stating plainly because it's the opposite of how most "AI legal" tools are built:

1. **One store.** Everything above lives in PostgreSQL — Vision Law's existing database, which already runs pgvector. One store to back up, secure, and reason about. V1's Neo4j graph database is gone: graph relationships became ordinary link tables (`element_facts`, `element_authorities`, `evidence_facts`).

2. **Files are not case state.** The original file (PDF, photo, contract) lives in the document store from spec 007. Its extracted text becomes `document_chunks`. Everything Ross *reasons* over is rows in these tables. V1 kept case state in files and folders; every stage re-read piles of JSON and context bled between cases. Never again.

3. **Typed tables + JSONB payloads.** Things the system must query, join, and enforce rules on are columns and enums. Things that are genuinely document-shaped (a burden profile, a remedy model, a draft's blocks) are JSONB payloads *inside* typed rows — v1's proven JSON schemas, reborn where a database can guard them.

4. **Ross never "reads the case."** Retrieval is **structure-first**: Ross loads `brain_cases.position` (a few hundred tokens — where are we, what's blocked, what's next), then asks for precise slices through the internal `brain` tools — the facts mapped to *this* element, the authorities defining *that* claim, the open gaps priced above a threshold. The battlefield map *is* the index. An agent that has to read everything understands nothing. Inside a job, Ross additionally loads that workspace's `position` — the task compass under the case compass — and slices are stamped by workspace, so one motion's battle never bleeds into another's.

5. **Search is a finding aid, not the memory.** Two search mechanisms sit *under* the structure, for locating candidate material: **full-text search** (`search_vector`, tsvector + GIN) for exact words — names, citations, "the March motion" — and **semantic search** (pgvector embeddings on chunks, HNSW/cosine) for meaning — "find anything about the truck being picked up at night." Both return *pointers*. Whatever they find only becomes part of the case when it's pinned as a row — a fact with provenance, an authority with its operative quotation. Search results are never themselves the record. (This is the distinction from the usual design, where the vector database *is* the product and retrieval is vibes all the way down.)

6. **Provenance is a constraint, not a habit.** An authority without a source and a byte-identical operative quotation cannot be inserted. A fact without a `source_ref` is not a fact. The schema refuses, so the agent can't drift.

7. **Nothing is ever rewritten.** Summaries, assessments, and characterizations are versioned or superseding rows; every change lands in `brain_events`. The case's history — including Ross's own wrong turns and the human's corrections — is itself part of the record.

8. **Exclusion cascades.** Mark an evidence item `excluded` and the facts it grounds fall toward UNKNOWN — and the next characterization run prices that fall automatically. Admissibility is a state in the model, not a footnote.

**Deliberately NOT in this schema:** conversations and chat UI events (the chat schema is a separate concern — Ross's memory is these tables, not a thread), deadlines (calendaring, spec 009, already owns them; the Brain reads them, never forks them), and a dedicated simulations table (attack runs are `characterizations` over adversarial input sets until the run-logistics decisions lock — O-M4).
