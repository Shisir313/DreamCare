# Dreamcare (DermaCare)

Dreamcare is a dermatology and skincare companion app built with Flutter and Django REST Framework. Patients can track their daily skincare routine, log water intake, scan product ingredients, save weekly progress photos, chat with the Dermi assistant, and book consultations with dermatologists.

## Project Folders

- `Backend/` holds the Django REST API (authentication, skin profiles, routines, hydration, photo vault, consultations, and prescriptions).
- `Frontend/` holds the Flutter mobile app.

## Requirements

Before running the project on Windows:

- Python 3.12 or newer
- Flutter SDK (with `flutter` and `dart` on your `PATH`)
- Android Studio with Android SDK and `adb` (Platform-Tools)
- An Android phone with USB debugging turned on, or an Android emulator

You can check that Flutter and your device are ready by running:

```powershell
flutter doctor
adb devices
```

## How to Run Locally

You will need two PowerShell terminals: one for the Django backend and one for the Flutter app. Start the backend first.

### 1. Start the Backend

Open PowerShell in the project root and move into `Backend`:

```powershell
cd Backend
```

If this is your first time running the project, create a virtual environment, install the Python packages, and copy the example environment file:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\pip.exe install -r requirements.txt
Copy-Item .env.example .env
```

Next, run the database migrations and load the sample users and doctors:

```powershell
.\.venv\Scripts\python.exe manage.py migrate --noinput
.\.venv\Scripts\python.exe manage.py seed_nepal_demo
```

Start the Django server:

```powershell
.\.venv\Scripts\python.exe manage.py runserver 0.0.0.0:8000
```

Leave this terminal open. You can check that the server is running by opening `http://127.0.0.1:8000/api/v1/health/` in your browser.

### 2. Start the Frontend

Open a second PowerShell window in the project root and check your connected Android device ID:

```powershell
adb devices
```

Forward port 8000 over USB so the phone can reach your local Django server (replace `<device-id>` with the ID from `adb devices`):

```powershell
adb -s <device-id> reverse tcp:8000 tcp:8000
```

Now go into `Frontend`, fetch the packages, and run the app:

```powershell
cd Frontend
flutter pub get
flutter run -d <device-id> --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

If you are using an Android emulator without `adb reverse`, pass `http://10.0.2.2:8000/api/v1` as `API_BASE_URL` instead.

## Demo Accounts

Running `seed_nepal_demo` creates these accounts for testing:

| Role | Email | Phone | Password |
| :--- | :--- | :--- | :--- |
| Patient | sujana@dermacare.np | 9841000001 | SujanaPassword123! |
| Doctor | dr.anjali@dermacare.np | 9841234567 | DoctorPassword123! |
| Admin | admin@dermacare.np | - | AdminPassword123! |

You can also register a new patient account in the app. Phone numbers must be 10 digits starting with `98` or `97`, and passwords must be at least 9 characters with at least one number and one special character.

## Backend URLs

- Health check: `http://127.0.0.1:8000/api/v1/health/`
- Swagger API docs: `http://127.0.0.1:8000/api/docs/`
- Django admin: `http://127.0.0.1:8000/admin/`

## Common Issues

- If the phone says it cannot connect to `http://127.0.0.1:8000/api/v1`, make sure the Django terminal is still running and re-run `adb -s <device-id> reverse tcp:8000 tcp:8000` in case the USB connection reset.
- Always pass `--dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1` when running locally. Without it, the app falls back to the URL in `Frontend/lib/core/utils/constants.dart`.

## Running Tests

Backend:

```powershell
cd Backend
.\.venv\Scripts\python.exe -m pytest -q
```

Frontend:

```powershell
cd Frontend
flutter test
```
