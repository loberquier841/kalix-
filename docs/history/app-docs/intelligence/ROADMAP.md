# ROADMAP.md

## Short‑term (next 4 weeks)
- **Lot 1 – Stabilisation** (completed): bug fixes, Linux binary rename, desktop file, onboarding `setState` fixes.
- **Lot 2 – Design System & Dashboard**
  - Implement `lib/theme/kalix_theme.dart` with dark/light palette.
  - Create reusable UI components (KCard, KButton, KAppBar, etc.).
  - Build a real Dashboard screen showing total balance, month‑to‑date income/expense, line chart (fl_chart), recent transactions, budget progress.
  - Hook Dashboard refresh via `MainScaffold` instance callback.
- **Lot 3 – Transactions & Accounts**
  - Service layer for CRUD on transactions and accounts.
  - UI pages for list, add/edit, filters, search.
  - Transfer flow with separate history.
- **Lot 4 – Budgets & Savings Goals**
  - Budget creation, per‑category limits, progress cards.
  - Savings goal wizard, progress tracking.

## Mid‑term (1‑3 months)
- Full localisation (French primary, English secondary).
- CSV import/export wizard.
- Document attachment handling (photos, PDFs).
- Advanced analytics page (spending breakdown, forecasts).
- Desktop‑specific UI polish (navigation rail, window size handling).
- Automated tests to reach >80 % coverage.

## Long‑term (6+ months)
- Cloud sync optional (encrypted, end‑to‑end).
- Multi‑currency support.
- Shared expenses / group budgeting.
- AI‑assisted categorisation (local model).
- Widget extensions for Windows/macOS/Linux.

The roadmap is iterative: each **Lot** corresponds to a concrete, testable increment that can be shipped to users.
