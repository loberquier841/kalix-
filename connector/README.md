# kalix_gocardless_connector

Standalone **Dart (not Flutter)** connector for the GoCardless Bank Account Data
API (ASPSP / PSD2 account information). It exposes a small `dart:io` HTTP
server plus reusable client and normalizer libraries.

Official API base URL used by default:
`https://bankaccountdata.gocardless.com`.

## Commands

Run from this directory:

```sh
cd connector   # depuis la racine du dépôt
dart pub get
dart analyze
dart test
```

Run the server (configuration is **only** read from environment variables):

```sh
export GOCARDLESS_SECRET_ID='...'
export GOCARDLESS_SECRET_KEY='...'
export KALIX_REDIRECT_URL='https://app.example.com/gocardless/callback'
# Optional: override for local fake servers / sandbox testing.
# export GOCARDLESS_BASE_URL='http://127.0.0.1:9999'
# export PORT='8080'
dart run bin/server.dart
```

`KALIX_REDIRECT_URL` must be `https`, except for `localhost`, `127.0.0.1` or
`::1` URLs which may use `http` for local development.

`expiresAt` in the session response is a **local estimate** computed from the
agreement's `access_valid_for_days` (GoCardless does not return an absolute
requisition expiry in the create response).

## Endpoints

| Method | Path | Purpose |
| --- | --- | --- |
| `GET` | `/health` | Liveness, no configuration or secrets disclosed |
| `GET` | `/institutions?country=FR` | List ASPSPs for a country |
| `POST` | `/sessions` | Body `{"institutionId":"...","reference":"..."}`; creates an end-user agreement and requisition. Returns `sessionId`, `requisitionId`, `link`, `status`, `expiresAt` |
| `GET` | `/sessions/{id}` | Polls the requisition; returns `status` (lowercased local form), `accounts`, `rawStatus` (exact GoCardless code, e.g. `CR`, `LN`) |
| `DELETE` | `/sessions/{id}` | Deletes the requisition (revocation) and discards the in-memory session |
| `GET` | `/accounts/{id}/details` | Normalized account details |
| `GET` | `/accounts/{id}/balances` | Normalized balances (all balances plus selected current balance) |
| `GET` | `/accounts/{id}/transactions` | Normalized booked + pending transactions, deduplicated |

Flow: create a session, open the returned `link` in the holder's browser, let
the holder consent at the bank, then wait for the app redirect back to
`KALIX_REDIRECT_URL` and **poll `GET /sessions/{id}`** until the requisition has
linked accounts. There is no `exchangeCode()` step — GoCardless uses the
requisition link plus polling, not an authorization-code exchange.

For sandbox testing the institution id is `SANDBOXFINANCE_SFIN0000`. Sandbox
still requires a simulated holder-consent step; production use requires the
real account holder's explicit, informed consent for the requested
`balances`, `details` and `transactions` scopes. Do not use production
credentials in tests or logs.

## Security notes (important)

- Tokens and credentials are kept **only in memory** for the lifetime of the
  process. There is no token persistence, no cache file and no database.
- Restarting the server loses all sessions and tokens. A restart requires a new
  token pair and a new requisition / holder reconnection.
- Tokens and secrets are never logged and are scrubbed out of error messages.
  API errors are typed (`GoCardlessApiException`) and carry only status code,
  summary, detail and type.
- The server binds to `127.0.0.1` (loopback) only. **CORS headers are not
  emitted**, so browser cross-origin access is disabled by default.
- This connector is deliberately **not production-hardened**. Before any real
  deployment you must add authentication/authorization, TLS termination,
  rate limiting, request-size and abuse controls, audit redaction, and
  encrypted token storage if token persistence is ever introduced. GoCardless
  credentials must come from a secret manager, not source code.
- No secrets in source and no `String.fromEnvironment` usage for secrets.
- No real bank connection was exercised here. All tests use `package:http`
  `MockClient` fake responses only; `dart analyze` and `dart test` are the
  only verification performed in this package.

## Amounts, dates and deduplication

- Monetary amounts are parsed from decimal strings into **integer cents**
  without floating-point arithmetic. More than two decimal places is rejected
  rather than silently rounded.
- Dates are parsed with `DateTime.tryParse` and emitted as ISO-8601 strings;
  unparseable dates become `null`.
- Booked and pending transactions are merged with a `bookingStatus` field
  (`'booked'` or `'pending'`). Duplicates are removed by `transactionId`, then
  `internalTransactionId`, then a stable local fingerprint derived from
  date + amount + label. The fingerprint is a simple deterministic hash for
  **local dedupe only — it is not cryptographic and provides no security**.
- Requisition status codes (`CR`, `GC`, `UA`, `RJ`, `SA`, `GA`, `LN`, `EX`,
  `SU`) and account statuses (`DISCOVERED`, `ERROR`, `EXPIRED`, `PROCESSING`,
  `READY`, `SUSPENDED`) are passed through as returned by GoCardless; the
  connector does not invent meanings for them.
