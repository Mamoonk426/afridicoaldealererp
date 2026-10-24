# Coal Trading ERP — AI Coding Agent Handoff Pack

Version 1.0 | 23 October 2026

## Files and purpose
- docs/01_Product_Requirements_Document.md — Product scope and user-approved rules.
- docs/02_Technical_Architecture.md — Proposed Flutter architecture, local ledger, domain commands, Supabase sync, idempotency.
- docs/03_Security_and_Access_Control.md — Identity, PIN, RLS, encrypted storage and financial integrity.
- docs/04_Frontend_and_Integration_Specification.md — Design system, all 38 routes, forms and command contracts.
- docs/05_Feature_Ticket_List.md — Dependency-aware, testable backlog.
- docs/05_Feature_Tickets_Import.csv — Same backlog for an issue tracker.

## Source and precedence
1. Explicit v5 approvals by owner (Oct 23, 2026).
2. Coal Trading System Architecture & Business Rules v3 where v5 did not supersede.
3. Business Requirements 1–44.
4. Engineering recommendations labeled PROPOSED; NOT owner-approved until reviewed.

## Critical nonnegotiable rules
- UUID internal primary key plus unique, permanent per-installation device-prefixed human deal number.
- Purchase Only / Sale Only / Combined are PDF/print variants of ONE deal, never separate entry modes.
- Unreferenced party payment updates unified party and one owned bank/cash account, NOT deal status.
- Immediate sale-linked full/partial receipt sets Paid/Partial; no linked receipt remains Unpaid.
- One owned account per payment voucher; paying from two accounts = TWO separate vouchers.
- Owner Drawings are equity movements, not expenses or profit deductions.
- Draft unposted; posted corrections require audit-preserving reversal/current-period adjustment.
- Unsold coal remains virtual inventory, cost moves to COGS when finalized sale.
- No posted financial LWW and no duplicate sync operations.

## Suggested coding agent instruction
Implement ticket CT-### using the PRD, Architecture, Security, and Frontend specs as constraints. Identify approved vs PROPOSED decisions first. Work only in the ticket scope and its already implemented dependencies. Preserve all signed party, double-entry, inventory, date and idempotency rules. Add tests proving the acceptance criteria, and explain any remaining unapproved policy instead of inventing one. Do not fabricate bank balances, expenses, truck delivery, or payment records.

## IMPORTANT
The documents describe a complete IMPLEMENTATION PLAN, not a deployed application or existing API. Supabase RPC names, Flutter code structure and database schema names are engineering proposals pending technical implementation and verification. This pack does not grant approval for unresolved security or backup policies.


## Working with Markdown sources
- Keep `AGENTS.md` in your Flutter project root.
- Copy the `docs/` folder into that same project root.
- The source-derived Markdown files preserve the Word documents' headings, tables, text, and ticket acceptance criteria.
- Confirmed v5 decisions are included at `docs/requirements/Coal_Trading_ERP_Requirements_Architecture_v5_Confirmed_Decisions.md`.
- Do not silently promote material explicitly labeled Proposed or Open to Confirmed.
