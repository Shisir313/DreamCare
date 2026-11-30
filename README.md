# DreamCare

DreamCare is a Flutter application with a Django REST API backend.

## Prerequisites

- Python 3.12
- Flutter with Dart 3.13.4 or newer
- Git
- Docker Desktop (optional, for the containerized backend services)

## Quick start on Windows

1. Clone the repository and open its folder:

   ```powershell
   git clone https://github.com/Shisir313/DreamCare.git
   cd DreamCare
   ```

2. Set up the backend virtual environment and install its dependencies:

   ```powershell
   cd Backend
   py -3.12 -m venv .venv
   .\.venv\Scripts\python.exe -m pip install --upgrade pip
   .\.venv\Scripts\pip.exe install -r requirements.txt
   cd ..
   ```

3. Start the backend and frontend in separate terminals:

   ```bat
   run_backend.bat
   ```

   ```bat
   run_frontend.bat
   ```

   The backend script applies migrations, loads demo data, and starts the API. The frontend script fetches Flutter packages and prompts you to choose Windows Desktop, Chrome, or Android. You can also run `run_all.bat` to launch both scripts in separate windows.

## Manual setup

### Backend

From the repository root, create the environment and install dependencies as shown above. Then start the API:

```powershell
cd Backend
.\.venv\Scripts\python.exe manage.py migrate
.\.venv\Scripts\python.exe manage.py seed_nepal_demo
.\.venv\Scripts\python.exe manage.py runserver 0.0.0.0:8000
```

The development settings use SQLite by default, so no separate database setup is needed.

### Android app

```powershell
run_frontend.bat
```

Keep the backend running with `run_backend.bat`. Connect an Android phone with USB debugging enabled, run `run_frontend.bat`, and enter the device ID shown by `adb devices`. The launcher checks the backend, forwards port 8000 over USB, and starts the Android app with the correct API URL.

The Android app uses `http://127.0.0.1:8000/api/v1` with USB forwarding. `10.0.2.2` is only for Android emulators. Web platform files remain in the project, but the normal launcher now starts the Android app only.

After a successful login, tokens are stored securely on the device. At startup, the app validates the saved session and refreshes the access token when needed, so you do not need to sign in again while the refresh token remains valid.

## Optional Docker backend

Docker Compose starts the backend with PostgreSQL and Redis, as well as MinIO:

```powershell
docker compose up --build -d
docker compose exec backend python manage.py migrate
docker compose exec backend python manage.py seed_nepal_demo
```

Run the Flutter frontend separately using the steps above. Stop the containers with:

```powershell
docker compose down
```

## Useful URLs

- API health check: <http://127.0.0.1:8000/api/v1/health/>
- Interactive API documentation: <http://127.0.0.1:8000/api/docs/>
- Django admin: <http://127.0.0.1:8000/admin/>

See [docs/backend/ENDPOINTS.md](docs/backend/ENDPOINTS.md) for the API endpoint reference.
