# Dreamcare

**Dreamcare** is a full-stack dermatology and skincare companion mobile application built with **Flutter** and **Django REST Framework**. It connects patients with verified dermatologists while providing daily skincare routine tracking, hydration monitoring, product ingredient scanning, and weekly photo progress check-ins.

---

## Key Features

### Patient Features
- **Authentication & 5-Step Skin Profile Onboarding:** Secure JWT-based registration and login, followed by a 5-step onboarding wizard (personal details & photo, skin type & optional self-assessment, Fitzpatrick skin tone, known conditions, concerns/habits, and BMI-based hydration goal).
- **Daily Hydration Tracker:** Interactive water intake tracking with customizable daily goals and local reminder notifications.
- **Skincare Routine & Product Scanner:** Morning/evening routine checklists and an ingredient analyzer (via camera or gallery photo + ingredient breakdown) that flags beneficial actives and potential irritants.
- **Progress Gallery & Weekly Check-ins:** Upload 3-angle weekly skin journal photos (**Front**, **Left side**, **Right side**) with notes.
- **Dermatologist Consultations & Video Calls:** Browse verified dermatologists, filter/search by specialty or hospital, book video or in-person appointments, and join consultation rooms.
- **Digital Prescriptions & Memberships:** View dermatologist-issued prescriptions and manage care plans.

### Doctor & Admin Features
- **Doctor Dashboard:** Admin-provisioned dermatologist accounts log in directly to a dedicated dashboard to view patient appointments, join video consultations, add 30-minute availability slots, and issue/publish prescriptions.
- **Admin Panel (`/admin/`):** Full Django admin interface for managing users, verifying dermatologists, plans, and clinical records.

---

## Tech Stack

- **Frontend:** Flutter (Dart), Riverpod, GoRouter, Dio, `image_picker`, `flutter_local_notifications`
- **Backend:** Python, Django 6, Django REST Framework, SimpleJWT, `drf-spectacular` (OpenAPI/Swagger), SQLite (dev) / PostgreSQL-ready (`psycopg`)

---

## Project Structure

```text
DreamCare/
├── Backend/                 # Django REST API (accounts, profiles, consultations, prescriptions, routines, etc.)
├── Frontend/                # Flutter mobile application
├── run_backend.bat          # Windows script to migrate, seed demo data, and start Django server
├── run_frontend.bat         # Windows script to launch Flutter app on a connected Android device
├── run_all.bat              # Launches both backend and frontend scripts
└── README.md
```

---

## Setup & Running Locally

### Prerequisites (Windows + Android)
- Windows PowerShell and Python 3.12 or newer.
- Flutter SDK with Dart 3.13.4 or newer; add `flutter` and `dart` to `PATH`.
- Android Studio with Android SDK Platform 37, Android SDK Platform-Tools (`adb`), and Java/JDK 17.
- Either an Android phone with Developer options and USB debugging enabled (authorize this PC when prompted), or an Android emulator.
- Internet access for installing dependencies and reaching the backend.

Check the Android toolchain before setup:
```powershell
flutter doctor -v
flutter doctor --android-licenses
adb devices
```

The app can open without a working backend, but registration, login, and server-backed features require the Django API. The real authentication flow does not provide offline account creation or login.

### 1. Backend Setup
```powershell
cd Backend
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\pip.exe install -r requirements.txt

# Optional: create local development settings. SQLite is the default.
Copy-Item .env.example .env
cd ..
```

Start the backend from the repository root:
```powershell
.\run_backend.bat
```
The script applies database migrations, seeds the demo accounts, and starts Django on port `8000`. Keep this terminal open. The default development database is SQLite; PostgreSQL, Redis, MinIO, and Cloudinary are not required for a basic local run. The `.env.example` values are for development only; never use its insecure secret or debug settings in production, and do not commit your real `.env`.

Confirm that the API is ready before launching the app:
```powershell
curl.exe http://127.0.0.1:8000/api/v1/health/
```

### Optional Cloudinary photo storage

Uploaded photos use private local storage by default, so Cloudinary is not needed to run locally. To store new uploads in Cloudinary, add the Cloudinary API environment variable from your Cloudinary Console to `Backend/.env`:

```dotenv
CLOUDINARY_URL=cloudinary://<API_KEY>:<API_SECRET>@<CLOUD_NAME>
```

Keep this credential private and never commit it. The backend uploads photos as
**authenticated** Cloudinary assets; clients continue to receive only DreamCare's
audited, short-lived photo URLs. Existing local photos stay in local storage and are
not migrated automatically. Restart the backend after adding or changing the value.

### 2. Frontend Setup
After the backend health check succeeds, open a second PowerShell window at the repository root, connect and authorize your Android device, then run:
```powershell
.\run_frontend.bat
```
The script runs `flutter pub get`, lists connected devices, and asks for a device ID (press **Enter** to auto-select). For a USB-connected device it sets up `adb reverse` for port `8000` and passes the local API URL to Flutter. Keep both backend and frontend terminals open.

If you launch Flutter manually over USB, set up reverse forwarding and use the matching API URL:
```powershell
adb -s <device-id> reverse tcp:8000 tcp:8000
cd Frontend
flutter pub get
flutter run -d <device-id> --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

> **Wireless / ngrok:** Keep Django running, start `ngrok http 8000`, then run Flutter with `--dart-define=API_BASE_URL=https://<current-ngrok-domain>/api/v1`. Use the current HTTPS forwarding domain shown by ngrok; its address can change between sessions. Do not put an ngrok authtoken or other credentials in source code. For Wi-Fi without ngrok, use the computer's LAN IP instead of `127.0.0.1` and allow port `8000` through the computer's firewall.

`run_frontend.bat` checks whether the local backend is available. If that check fails, the script can still launch Flutter, but it does not configure a local API connection; the app falls back to the default URL in `Frontend/lib/core/utils/constants.dart`, which may not be reachable. Start the backend first or provide a reachable URL with `--dart-define=API_BASE_URL=...`.

Grant the app microphone, photo/media, and notification permissions when prompted if you use voice chat, photo uploads, or hydration reminders. Live video consultations also require valid Agora credentials in `Backend/.env`; the development placeholders are not production credentials. `run_all.bat` is a convenience launcher, but starting the backend first and waiting for its health check is the more reliable sequence.

---

## Demo Accounts (Seeded by `seed_nepal_demo`)

| Role | Email / Phone | Password |
| :--- | :--- | :--- |
| **Admin** | `admin@dermacare.np` | `AdminPassword123!` |
| **Patient** | `sujana@dermacare.np` (`9801234567`) | `SujanaPassword123!` |
| **Doctor** | `dr.anjali@dermacare.np` (`9841234567`) | `DoctorPassword123!` |

### Useful Backend URLs
- **API Health Check:** `http://127.0.0.1:8000/api/v1/health/`
- **Interactive API Docs (Swagger):** `http://127.0.0.1:8000/api/docs/`
- **Django Admin:** `http://127.0.0.1:8000/admin/`

---

## Running Tests

### Backend Tests
```powershell
cd Backend
.\.venv\Scripts\python.exe -m pytest -q
```

### Frontend Tests
```powershell
cd Frontend
flutter test
```
