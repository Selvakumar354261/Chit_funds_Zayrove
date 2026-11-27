# Zayrove Chits — mobile app (Flutter)

Same features as the web app, talking to the same FastAPI backend:
dashboard, chit groups (create, members, add by ticket, ledger, close/reopen, delete),
members (search, add/edit with ID document + photo from camera/gallery/PDF, statement),
payments (collect, history, delete), reports (pending dues, collections), receipts,
dark/light mode, and Print / Share PDF for receipts, statements, ledgers and reports.

## Run

```bash
cd mobile
flutter pub get
flutter run            # pick the simulator / phone
```

The server address is fixed at build time: `--dart-define=API_URL=https://<your-domain>/api` (local: `http://localhost:8000/api`).

| Where the app runs   | Server address                                  |
|----------------------|-------------------------------------------------|
| iPhone simulator     | `http://localhost:8000` (default)               |
| Android emulator     | `http://10.0.2.2:8000` (default)                |
| Real phone, same Wi-Fi | `http://<your Mac's Wi-Fi IP>:8000`           |
| Hosted backend       | `https://your-domain.com`                       |

For a real phone, start the backend so it listens on the network, not just localhost:

```bash
cd backend && venv/bin/uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

## Build

```bash
flutter build apk --release        # Android → build/app/outputs/flutter-apk/app-release.apk
flutter build ipa                  # iOS (needs an Apple developer account for signing)
```

## Smoke test

Logs in, opens every tab and the main detail screens, and saves screenshots to
`build/screenshots`. Read-only — it never creates or deletes data. Needs the backend running.

```bash
flutter drive --driver test_driver/integration_test.dart \
  --target integration_test/app_test.dart -d <device> \
  --dart-define=USER=admin --dart-define=PASS=admin123
```
