# UniConsult — Intelligent Consultation & Case Management System

A cross-platform academic consultation scheduling, rule-based smart lecturer recommendation, continuous case management, and real-time messaging system built with **Flutter** (Android Mobile & Web Admin Portal), **Flask** (Python REST API), **MySQL 8.0**, and **Firebase** (Authentication & Cloud Messaging).

---

## Live Deployed Access

- **Administrator Web Portal:** http://13.211.178.158
- **Android Mobile APK Download:** http://13.211.178.158/download/

An active internet connection is required to access the hosted web portal and mobile application (backend hosted on AWS EC2 with AWS RDS MySQL).

---

## Project Structure

```text
intelligent_consultation_n_case_management_system/
├── database_setup.txt         # Complete MySQL 8.0 schema (19 tables) + sample data
├── pubspec.yaml               # Flutter frontend dependencies
├── lib/                       # Flutter source code (Student, Lecturer & Admin UI)
├── android/                   # Android platform configuration & native download channel
├── web/                       # Flutter Web entry files
├── backend/
│   ├── run.py                 # Flask REST API entry point (port 5000)
│   ├── requirements.txt       # Python backend dependencies
│   ├── .env.example           # Environment variable template
│   ├── config/                # Firebase Admin SDK service account JSON (excluded from Git)
│   └── app/                   # Flask blueprints, services, middlewares & DB pool
└── scripts/                   # Production deployment templates (Nginx, systemd, RDS scripts)
```

---

## Local Installation & Setup Guide

### Prerequisites
- **MySQL Server 8.0+** (and optionally MySQL Workbench)
- **Python 3.10+**
- **Flutter SDK 3.x** (with Google Chrome for Web or Android Studio / Android device for Mobile)

### 1. Set Up the Local MySQL Database
Ensure MySQL Server 8.0 is running locally, then import `database_setup.txt` located in the project root directory using either method:

- **MySQL Command Line:**
  ```bash
  mysql -u root -p < database_setup.txt
  ```
- **MySQL Workbench:** Open `database_setup.txt` via **File → Open SQL Script**, then click **Execute** to create the `consultation_management_db` database, all 19 tables, and sample records.

### 2. Configure Backend Environment (`backend/.env`)
- If using the submitted ZIP package, `backend/.env` and `backend/config/firebase_credentials.json` are already pre-configured. Open `backend/.env` and update **only** `DB_PASSWORD` (and `DB_USER` / `DB_HOST` if different) to match your local MySQL server:
  ```env
  DB_HOST=localhost
  DB_PORT=3306
  DB_USER=root
  DB_PASSWORD=<your_local_mysql_password>
  DB_NAME=consultation_management_db
  ```
- If cloning from GitHub, copy `backend/.env.example` to `backend/.env`, set your MySQL password, and place your Firebase Admin SDK JSON file at `backend/config/firebase_credentials.json`.

### 3. Install Backend Dependencies & Start Flask Server
Open a terminal inside the `backend` directory:

```powershell
cd backend
python -m venv venv
```

Activate the virtual environment:
- **Windows PowerShell:** `.\venv\Scripts\Activate.ps1`
- **macOS / Linux:** `source venv/bin/activate`

Install dependencies and run the backend server:
```powershell
pip install -r requirements.txt
python run.py
```

Verify the backend is running at `http://localhost:5000/api/health`.

### 4. Install Flutter Dependencies
Open a second terminal in the **project root** directory:
```powershell
flutter pub get
```

### 5. Run the Administrator Web Portal (Local)
```powershell
flutter run -d chrome
```
When running on localhost in Chrome, the Web Admin Portal automatically connects to your local Flask backend at `http://localhost:5000/api`.

### 6. Run the Mobile Application (Android)
- **Connect to Hosted AWS Backend (default):**
  ```powershell
  flutter run
  ```
- **Connect to Local Flask Backend (Android Emulator):**
  ```powershell
  flutter run --dart-define=USE_PROD_API=false --dart-define=USE_PHYSICAL_DEVICE=false
  ```

---

## Production Deployment Notes

Server deployment templates are provided in `scripts/`:
- `scripts/uniconsult.service` — Gunicorn (`gthread`) systemd unit bound to `127.0.0.1:5000`
- `scripts/nginx_uniconsult.conf` — Nginx reverse proxy (Web Admin SPA, `/api/` with `^~`, SSE streaming without buffering)
- `scripts/deploy_rds.sh` & `scripts/test_rds_connection.sh` — EC2/RDS deployment and TLS diagnostic helpers
