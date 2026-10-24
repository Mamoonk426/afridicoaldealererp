# Coal Trading ERP — Agent Operating Instructions

## Authoritative context
Before implementation, read the five numbered Markdown documents in `docs/` and the project owner's v5 requirements in `docs/requirements/Coal_Trading_ERP_Requirements_Architecture_v5_Confirmed_Decisions.md`. **Confirmed** owner decisions take precedence. **Proposed** engineering or security defaults are *not* owner approvals; identify them before implementation. A ticket's acceptance criteria must not override confirmed requirements.

## Hard business rules
- One dealer, Windows and Android, offline-first.
- Internally immutable UUIDs; permanent per-installation-prefix deal reference `D-<prefix>-<sequence>`.
- Each normal deal contains one recorded purchase, and later at most one active finalized sale with one customer.
- **Purchase Only / Sale Only / Combined** are **print/PDF receipt variants**, not transaction entry modes.
- Drafts post nothing; posted finance is immutable. Corrections use linked reversals and current-period adjustments when closed.
- Dealer view uses one **signed** unified party balance: sale +, purchase −, receipt −, payment made +.
- A payment uses **one** owned bank/cash account. Two paying accounts require two separate vouchers.
- Optional deal reference: **unreferenced payment updates party and account only, never an individual deal status**.
- At-sale full/partial receipt gives sale Paid/Partial; no linked receipt leaves it Unpaid.
- Owner Drawings reduce equity and owned funds; they are not general operating expenses.
- Unsold coal remains virtual inventory; associated COGS is recognized when sale is finalized.
- No duplicate expense, money movement, journal posting or sync operation.
- Dealer bears confirmed weighbridge shortage, but automated valuation/adjustment rules remain **proposed** until approved.
- Bank values, payment records, deliveries and weighment values must never be fabricated.

## Technical boundaries (engineering proposals)
- Flutter feature-first layered modules; Riverpod app state and Drift/SQLite local DB are recommended, not independently approved.
- Supabase/PostgreSQL remote storage with server-side RLS, atomic financial command validation, and authenticated device sync.
- Local transaction and outbox event are written atomically. Cloud retries are idempotent by operation UUID.
- Never apply last-write-wins to posted financial operations or sync absolute balance totals.
- Treat report/receipt printing as a **pure read** with zero financial side effects.

## Ticket workflow
1. Select ONE `CT-###` from `docs/05_Feature_Ticket_List.md` or `docs/05_Feature_Tickets_Import.csv`.
2. Check all prerequisite ticket IDs and the status (**Confirmed / Source baseline / Proposed / Open**).
3. Read matching sections in PRD, Architecture, Security and Frontend docs.
4. Plan schema + domain invariant + repository/use case + Flutter UI + tests.
5. Implement the smallest verifiable slice. No direct UI mutation of ledgers.
6. Add unit, integration and/or widget tests for acceptance criteria; test retry/reversal and offline behavior for financial changes.
7. Report changed files, tests, unresolved approvals, risks and the next ready ticket.

## Never do
Do not invent unapproved financial or security policy; ship `service_role` keys in clients; directly edit posted journal rows; assume sold=delivered=purchased weight; silently resolve posted finance conflicts using timestamps; mark an unreferenced party receipt as a paid deal; treat Owner Drawings as overhead; or generate sale transactions from receipt print views.
