import os
from pathlib import Path
from dotenv import load_dotenv

# Load environment variables from backend/.env
BASE_DIR = Path(__file__).resolve().parent.parent
dotenv_path = BASE_DIR / '.env'
if dotenv_path.exists():
    load_dotenv(dotenv_path)

class Config:
    """Base application configuration."""
    SECRET_KEY = os.getenv('SECRET_KEY', 'default-dev-secret-key-2026')
    DEBUG = os.getenv('FLASK_DEBUG', '1') == '1'
    PORT = int(os.getenv('PORT', 5000))

    # MySQL Configuration
    DB_HOST = os.getenv('DB_HOST', 'localhost')
    DB_PORT = int(os.getenv('DB_PORT', 3306))
    DB_USER = os.getenv('DB_USER', 'root')
    DB_PASSWORD = os.getenv('DB_PASSWORD', 'root')
    DB_NAME = os.getenv('DB_NAME', 'consultation_management_db')
    
    # MySQL TLS / SSL Configuration (e.g. for AWS RDS)
    DB_SSL_CA = os.getenv('DB_SSL_CA', '')
    DB_SSL_VERIFY = os.getenv('DB_SSL_VERIFY', '1') in ('1', 'true', 'True')

    # Connection Pooling Settings
    DB_POOL_SIZE = int(os.getenv('DB_POOL_SIZE', 10))
    DB_MAX_OVERFLOW = int(os.getenv('DB_MAX_OVERFLOW', 20))
    DB_POOL_RECYCLE = int(os.getenv('DB_POOL_RECYCLE', 1800))
    DB_POOL_TIMEOUT = int(os.getenv('DB_POOL_TIMEOUT', 30))
    DB_CONNECT_TIMEOUT = int(os.getenv('DB_CONNECT_TIMEOUT', 10))

    # SQLAlchemy Database URI
    SQLALCHEMY_DATABASE_URI = (
        f"mysql+pymysql://{DB_USER}:{DB_PASSWORD}@{DB_HOST}:{DB_PORT}/{DB_NAME}"
        "?charset=utf8mb4"
    )
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    SQLALCHEMY_ENGINE_OPTIONS = {
        "pool_pre_ping": True,
        "pool_recycle": DB_POOL_RECYCLE,
        "pool_size": DB_POOL_SIZE,
        "max_overflow": DB_MAX_OVERFLOW,
        "pool_timeout": DB_POOL_TIMEOUT,
    }

    # Firebase Settings (Authentication + FCM only — No Firebase Storage / Blaze plan)
    FIREBASE_CREDENTIALS_PATH = os.getenv(
        'FIREBASE_CREDENTIALS_PATH', 
        str(BASE_DIR / 'config' / 'firebase_credentials.json')
    )

    # Local File Storage (Flask-managed uploads replacing Firebase Storage)
    _raw_upload = os.getenv('UPLOAD_FOLDER', 'uploads')
    UPLOAD_FOLDER = str(Path(_raw_upload) if Path(_raw_upload).is_absolute() else (BASE_DIR / _raw_upload))

    # Cancellation Cutoff (hours before appointment start)
    CANCEL_CUTOFF_HOURS = int(os.getenv('CANCEL_CUTOFF_HOURS', 2))

    # Recommendation System Configurable Weights
    # Formula: Score = (w_exp * ExpertiseMatch) + (w_avail * AvailabilityScore) + (w_rating * RatingScore)
    REC_WEIGHT_EXPERTISE = float(os.getenv('REC_WEIGHT_EXPERTISE', 0.50))
    REC_WEIGHT_AVAILABILITY = float(os.getenv('REC_WEIGHT_AVAILABILITY', 0.30))
    REC_WEIGHT_RATING = float(os.getenv('REC_WEIGHT_RATING', 0.20))

    # SMTP Custom Email Service (Optional free-tier provider, e.g. Gmail App Password or Brevo)
    # Default is disabled (False) to preserve built-in Firebase client fallback
    SMTP_ENABLED = os.getenv('SMTP_ENABLED', '0') in ('1', 'true', 'True')
    SMTP_HOST = os.getenv('SMTP_HOST', 'smtp.gmail.com')
    SMTP_PORT = int(os.getenv('SMTP_PORT', 587))
    SMTP_USER = os.getenv('SMTP_USER', '')
    SMTP_PASSWORD = os.getenv('SMTP_PASSWORD', '')
    SMTP_USE_TLS = os.getenv('SMTP_USE_TLS', '1') in ('1', 'true', 'True')
    SMTP_USE_SSL = os.getenv('SMTP_USE_SSL', '0') in ('1', 'true', 'True')
    SMTP_FROM_EMAIL = os.getenv('SMTP_FROM_EMAIL', 'noreply.uniconsult@gmail.com')
    SMTP_FROM_NAME = os.getenv('SMTP_FROM_NAME', 'UniConsult')
    ACTION_HANDLER_BASE_URL = os.getenv('ACTION_HANDLER_BASE_URL', 'https://fypproject-82e3f.web.app/auth/action')
    ACTION_HANDLER_DEPLOYED = os.getenv('ACTION_HANDLER_DEPLOYED', '0') in ('1', 'true', 'True')


class DevelopmentConfig(Config):
    """Development configuration."""
    DEBUG = True

class TestingConfig(Config):
    """Testing configuration - strictly isolated from live database."""
    TESTING = True
    SMTP_ENABLED = False
    DB_NAME = os.getenv('TEST_DB_NAME', 'consultation_management_test_db')

    SQLALCHEMY_DATABASE_URI = (
        f"mysql+pymysql://{Config.DB_USER}:{Config.DB_PASSWORD}@{Config.DB_HOST}:{Config.DB_PORT}/{DB_NAME}"
        "?charset=utf8mb4"
    )

class ProductionConfig(Config):
    """Production configuration."""
    DEBUG = False

config_by_name = {
    'development': DevelopmentConfig,
    'testing': TestingConfig,
    'production': ProductionConfig,
    'default': DevelopmentConfig,
}
