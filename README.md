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

### Prerequisites
- Python 3.12+
- Flutter SDK (Dart 3.13.4+)
- Android device with USB debugging enabled (or Android Emulator)

### 1. Backend Setup
```powershell
cd Backend
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\pip.exe install -r requirements.txt
cd ..
```

Start the backend (applies migrations, seeds demo data, and starts the server at `http://127.0.0.1:8000/`):
```powershell
.\run_backend.bat
```

### Optional Cloudinary photo storage

Face photos use local storage by default. To store new uploads in Cloudinary, copy the
Cloudinary API environment variable from your Cloudinary Console into `Backend/.env`:

```dotenv
CLOUDINARY_URL=cloudinary://<API_KEY>:<API_SECRET>@<CLOUD_NAME>
```

Keep this credential private and never commit it. The backend uploads photos as
**authenticated** Cloudinary assets; clients continue to receive only DreamCare's
audited, short-lived photo URLs. Existing local photos stay in local storage and are
not migrated automatically. Restart the backend after adding or changing the value.

### 2. Frontend Setup
Connect an Android device with USB debugging enabled and run:
```powershell
.\run_frontend.bat
```
Press **Enter** at the device prompt to auto-select your connected Android device (or type its device ID).

> **Tip (Wireless / ngrok):** To run the app on a phone without USB, expose port `8000` with `ngrok http 8000` and build/run with `--dart-define=API_BASE_URL=https://<your-ngrok-domain>/api/v1` (or set the default URL in `Frontend/lib/core/utils/constants.dart`).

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
