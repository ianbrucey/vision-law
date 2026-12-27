# Vision document parsing and storage: what Ian and Zuri already worked out

Space: 05 Vision Systems
Owner: Justice (build), Zuri (this brief)
Status: living
Last updated: 2026-12-22 by Zuri, at Ian's direction, for Ian and Justice to discuss ingestion/storage strategy, especially large-volume, large-page-count documents.
Sources: Ian voice note Dec 2, 2026 (E 53rd St 49, transcript filed with TASK-2026-12-02-02 in For Justice); platform outline and Vision Law audit Nov 13-14, 2026; Ian voice note Dec 18, 2026.

## The goal (Ian, Dec 2, 2026)
Document processing is the most important build in Vision Systems. The goal is a case of any type "completely queryable, auditable, traceable, and as deterministic as possible." Legal sentences do not reduce to boolean values, "but that doesn't mean we can't get close": reduce every part of the case to its smallest units, every party, fact, piece of evidence, and exhibit a queryable record, especially documents. Sequence: organize the information before the agent interacts with it, "garbage in, garbage out." The disposition-computation moat comes after; nothing computes on slop.
Dec 18 restatement: upload, parsing, granular organized storage, then lookup plus aggregate answers.

## The flow (Nov 14, 2026 outline)
Upload/Import, then OCR + Clean, then Page-Anchored Store, then Corpus Index, then grounded Agent, then Generated Draft, then Human Review, then Audit Log.
Governing principle: retrieval, never recall. The agent cites the source it actually read, pinpointed document to page to passage, or flags the fact missing. It never papers over a gap.

## Granularity: the open question and the proposed answer
Ian's open question (Dec 2): "I'm not quite sure how granular we should get with the processing of the document." His candidate structure: schema per document type (pleadings, motions, affidavits, letters, orders, discovery), each type with sections (intro, parties, jurisdiction, statement of facts, causes of action; motions: intro, background, arguments), sections with numbered paragraphs or bullet points, possibly flexible parent-child.
Zuri's sharpening, filed for Justice to test, not adopt:
- Schema-per-type up front is a tar pit. Thin generic spine first: document, then section, then paragraph/item, each carrying page and span provenance back to the source image. Type-specific overlays only where a computation needs them. Discovery responses are the first overlay because response-to-request matching is concrete and testable.
- Default unit: paragraph/item level. Sentence level only for facts and allegations feeding disposition computation. Finer buys cost without determinism.
- Determinism lives in provenance, not extraction perfection. Extractions versioned; human corrections stored as overlays on the OCR, never overwriting it. Every computed fact traces to a page image, an extraction version, and a correction if one exists.

## What already exists (audit, Nov 13-14, 2026)
Two codebases hold complementary halves; the platform store should fuse them.
- Vision Law (KEEP): chunked uploads 8 MiB / 5 GiB cap, MIME allowlist, ClamAV quarantine, local Tesseract behind an OcrProvider interface, per-page and per-word OCR confidence with 0.70 flagging, LibreOffice to PDF. Page-anchored store: document_text_pages per page per immutable version, text plus ocr_confidence plus ocr_words plus tsvector/GIN, ranked per-page search. Anchoring stops at page level: no paragraph or bounding-box in shipped code. Kept confidence, dropped geometry.
- GovServices Connect (best retrieval shape Ian owns): documents to sections (page range, heading level, search_text, embedding) to blocks (page, block_type, preserved HTML, stripped text, bounding box, tsvector, optional VECTOR(1024)) to block_headings to citations. Mistral mistral-embed 1024-dim at section level, sha256 cache. Agent tools: search_blocks, semantic_search, search_hybrid, search_sections. OCR via Datalab cloud (Marker family): document bytes leave the box, a compliance question for government documents. Stores no confidence at all. Kept geometry, dropped confidence.
- Platform conclusion: keep both confidence and geometry. Retrieval semantic half is designed-only in Vision Law (keyword full-text real; no embeddings, corpus table, or citation enforcement in code; agent has no document tool). Grounding is the biggest build.

## Scale (Ian, Dec 2)
30 to 50 pages is not difficult; hundreds and thousands of pages get tricky, especially processing down to the page and parceling information within each page. Current state Ian named: documents to S3, Datalab OCR, parsing from there.
Zuri's scale strategy to test: process page-parallel, store per-page extraction artifacts, so a 1,000-page production is 1,000 small resumable jobs, not one fragile pipeline run. Name the failure mode for a page that OCRs badly mid-production. GovServices Connect already models strong failure handling: terminal-vs-retry classification, stalled-OCR event, failed re-ingests never destroy prior good state.

## Human involvement (Ian, Dec 2; sharpening added)
Ian: deduplication; page surgery interface like Mac Preview (thumbnails, delete and drag pages); side-by-side actual page against extracted text with real-time corrections (his example: a misspelling on page 2).
Zuri: confidence-gated review queue, not total review. Sort by extraction confidence and downstream importance (items feeding computation first), side-by-side view, dedup and page surgery as first-class operations with audit trail.

## Discovery first (Ian, Dec 2)
Lawyers call discovery the hardest part; Ian is in it himself. Requests as structured records (form, or agent fills during conversation), produced document generated from the dataset. Processing responses back is the tricky part: extract each item, number correctly, match each response to its request, some responses are images or non-text. Sharpening: Ian is his own test case with real documents (SnatchMasters, Capital One); a vertical slice, intake a real response set, extract, match, correct in UI, proves spine, overlay, review queue, and scale behavior in one build. Locked principle (Nov 5): every discovery request carries a link to the claim/defense it serves plus element, link role, and free-text rationale from intake; fields nullable, link_status established/inferred/unknown; rationale never invented.

## The four pre-code decisions (Ian, Dec 2, still the agenda)
"Before we code anything, we need to understand what schema types we're gonna be starting out with, how granular we want to get with document processing, our strategy for how we're gonna process the document granularly, and then how much is the human gonna be involved in post-processing the document and for what types, and what that whole user experience is gonna be like."
Justice owns the strategy brief answering these (TASK-2026-12-02-02, filed Dec 2, no code before Ian approves the brief; no result on record as of Dec 22). Ian and Justice discuss strategy from this brief; where either disagrees with the sharpening above, steelman it plainly.
