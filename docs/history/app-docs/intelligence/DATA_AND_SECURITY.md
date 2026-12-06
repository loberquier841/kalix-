# DATA_AND_SECURITY.md

## Data storage

- **SQLite** is the local database used for all financial data.  
- **SQLCipher** will be enabled to encrypt the entire database file with a user‑derived key (passphrase stored securely in the platform key‑store).
- All monetary amounts are stored as **INTEGER** representing **cents** (e.g. 12345 = €123.45). No `double` or `float` is used for monetary values.
- Documents / receipts are saved as files under the platform‑specific **XDG data directory** (Linux) or the equivalent *Application Support* folder on macOS / Windows. Only the file path is stored in the SQLite table.

## Security considerations

- The encryption key never leaves the device and is never written to disk in plain text.
- Access to the key‑store is gated by device‑level authentication (biometrics, PIN, etc.) via the `local_auth` plugin.
- All I/O operations are performed on a background isolate to avoid UI jank.
- Input validation is performed in the service layer before persisting data.
- Back‑ups are encrypted using the same key and can be exported/imported by the user.
