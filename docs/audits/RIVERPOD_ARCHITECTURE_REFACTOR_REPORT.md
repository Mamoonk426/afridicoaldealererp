# Riverpod Architecture Refactor Report

Date: 2026-11-06  
Scope completed in this execution: repository-wide static inventory and the Parties feature command/form-state slice.

## A. Before/After Audit

The repository was scanned across every Dart file under `lib/`, including every screen, dialog, form, bottom sheet, and reusable widget matched by the existing `ui/` and widget paths. The scan found 70 UI files. Findings were then manually classified for the completed Parties slice and risk-ranked for the remaining features.

| Measure | Before | After this execution |
|---|---:|---:|
| UI files inventoried | 70 | 70 |
| `setState` calls | 294 | 286 |
| Files containing `setState` | 47 | 46 |
| `setState` calls migrated to Riverpod | 0 | 8 |
| Parties `setState` calls legitimately retained | 1 | 1 |
| Confirmed business/application-state violations fixed | 0 | 4 |
| Direct UI-to-service command/lookup accesses removed | 0 | 3 |
| Direct database reads still in UI | 1 | 1 |

The retained Parties call is `party_ledger_screen.dart` pagination (`_visibleRows`). It only controls how many already-loaded rows are rendered, is local to one widget, and has no persistence, financial, or cross-screen effect. It is valid presentation state.

### Parties before

- `PartyFormScreen` called `PartyService` directly for duplicate detection.
- `PartyFormScreen` called `PartyService` directly for create/update commands.
- Submission loading and error state lived in widget fields.
- Party roles lived as duplicated widget state used by the command.
- A widget-owned timer orchestrated asynchronous duplicate searches.
- `PartiesScreen` called `PartyService.deleteParty` directly.

### Parties after

- `PartyFormController` owns roles, duplicate results, debounce lifecycle, stale-request protection, submission state, errors, and create/update command orchestration.
- `PartyDeleteController` owns delete command loading, success, and error state.
- Widgets retain only controllers, the `FormState` key, navigation, confirmation dialogs, and toast presentation.
- `PartyService` remains the sole owner of validation, persistence, cascade protection, and sync queuing.
- Duplicate submissions are rejected while a command is running.

## B. Feature-by-Feature Summary

| Feature | UI Logic Moved | Riverpod Changes | Service Changes | Tests |
|---|---|---|---|---|
| Authentication | Audited; no changes in this slice | Existing form/notifier coverage identified | None | Existing tests not rerun in this slice |
| Dashboard | Audited; filter state remains | None | None | Not rerun |
| Parties | Duplicate lookup, role state, submit state, create/update/delete command orchestration | Added `PartyFormController`, `PartyFormState`, and `PartyDeleteController` inside existing provider file | Reused unchanged `PartyService` | New controller tests plus existing service/widget tests |
| Trucks and drivers | Audited; delete commands remain in UI | Pending | None | Not rerun |
| Coal deals | Audited; filters/pagination require classification | Pending | None | Not rerun |
| Purchases | Audited; high-priority form/command state remains in UI | Pending | None | Not rerun |
| Sales | Audited; validation/command state remains in UI | Pending | None | Not rerun |
| Dispatch and deliveries | Audited; delivery commands remain in UI | Pending | None | Not rerun |
| Weighbridge | Audited; command state remains in UI | Pending | None | Not rerun |
| Payments | Existing receive/make controllers found; transfer/drawings require work | Pending | None | Not rerun |
| Bank and Cash | Account mutation commands remain in UI | Pending | None | Not rerun |
| Expenses | Multiple form command states remain in UI | Pending | None | Not rerun |
| Opening balances | Wizard and adjustment command state remain in UI | Pending | None | Not rerun |
| Reports | Export preparation and report filters remain UI-owned in several screens | Pending | None | Not rerun |
| Receipts | PDF command state remains UI-owned | Pending | None | Not rerun |
| Settings | Reversal/profile command state requires migration | Pending | None | Not rerun |
| Backup and restore | One direct database read remains in UI | Pending | None | Not rerun |
| Synchronization UI | Mostly provider-backed; one local state occurrence requires final classification | Pending | None | Not rerun |
| Shared widgets and shell | Local animation, expansion, and navigation state identified | No migration where state is presentation-only | None | Not rerun |

## C. Remaining Issues

This execution does **not** claim repository-wide compliance. The following items remain prioritized work:

1. `lib/features/purchases/ui/purchase_draft_screen.dart` — 22 `setState` calls and direct deal/calculation/flow service access. Submission and calculation orchestration need careful migration because purchase confirmation posts finance and inventory.
2. `lib/features/opening_balances/ui/go_live_wizard_screen.dart` and `opening_balance_adjustment_screen.dart` — 29 combined `setState` calls and direct command-service access. These require provider lifecycle and idempotency tests.
3. `lib/features/expenses/ui/pay_freight_screen.dart`, `add_direct_expense_screen.dart`, and `add_general_expense_screen.dart` — screen-owned asynchronous command state remains.
4. `lib/features/weighbridge/ui/record_weighment_screen.dart` — direct service command plus 14 local state changes require separation without changing confirmed shortage behavior.
5. `lib/features/sales/ui/finalize_sale_screen.dart` — validation/calculation/service orchestration remains UI-owned. Sale finalization must not be triggered by provider rebuilds.
6. `lib/features/payments/ui/transfer_funds_screen.dart` and `owner_drawing_screen.dart` — command state remains UI-owned. Existing receive/make payment controllers should be used as the pattern.
7. `lib/features/reports/ui/party_ledger_report_screen.dart` and the other report screens — screen-level filters, pagination, export loading, and direct report-service calls remain.
8. `lib/features/settings/ui/financial_reversal_screen.dart` — reversal command state remains in the widget and requires immutable-finance regression tests.
9. `lib/features/backup_restore/ui/backup_restore_screen.dart` — directly reads `appDatabaseProvider` and queries `dealerProfiles` while preparing restore impact. That read must move into the existing restore service/provider path.
10. `lib/features/banking/ui/banking_screen.dart` and `lib/features/trucks_drivers/ui/trucks_drivers_screen.dart` — mutation commands are invoked directly from UI.
11. `lib/features/authentication/ui/login_screen.dart` — reads PIN storage directly after login; the provider should expose the routing outcome. PIN recovery submission state in `pin_unlock_screen.dart` also needs consolidation.

The remaining 286 `setState` calls cannot be treated as 286 violations. Expansion panels, text visibility, animation, hover, temporary dialog selection, local pagination, and widget-controller synchronization are valid local state and must be retained where appropriate. Each file still needs manual classification during its feature slice.

## D. Regression Results

Commands executed for the completed slice:

```bash
flutter test test/unit/party_provider_controller_test.dart test/unit/party_service_test.dart test/widget/party_duplicate_warning_widget_test.dart test/widget/parties_screen_test.dart
flutter analyze
git diff --check
```

Results at the time of this report:

- Focused Parties regression command: 16 tests passed (3 controller, 8 service, and 5 widget tests).
- Existing Party service persistence and cascade-protection behavior remained unchanged.
- `flutter analyze`: no issues.
- `git diff --check`: clean.
- Full `flutter test` was not run in this execution. This is a verification gap and must be completed after additional feature slices or before release.
- Existing test infrastructure emits Drift multiple-database debug warnings in some combined widget runs; these warnings predate this slice and did not represent assertion failures.

## E. Architecture Compliance

### Completed Parties slice

The Parties form and delete command flow now follows:

```text
PartyService
    ↓
partyServiceProvider
    ↓
PartyFormController / PartyDeleteController
    ↓
PartyFormScreen / PartiesScreen
```

Representative UI dispatch:

```dart
final saved = await ref
    .read(partyFormControllerProvider.notifier)
    .submit(
      existingParty: widget.party,
      name: _nameController.text,
      phone: _phoneController.text,
      email: _emailController.text,
      address: _addressController.text,
      notes: _notesController.text,
    );
```

Representative provider-to-service command:

```dart
final service = ref.read(partyServiceProvider);
await service.createParty(
  name: name.trim(),
  phone: cleanPhone,
  isSupplier: state.isSupplier,
  isCustomer: state.isCustomer,
  isTransporter: state.isTransporter,
  isMiner: state.isMiner,
);
```

### Repository-wide status

The complete repository does **not yet** satisfy full `Services → Providers → UI` compliance. The Parties slice does. Remaining features are explicitly listed above and should be refactored incrementally with focused tests, especially financial commands where duplicate invocation or rebuild-triggered posting would be unacceptable.
