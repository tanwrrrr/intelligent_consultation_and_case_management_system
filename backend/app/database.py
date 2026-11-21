import logging
import os
from contextlib import contextmanager
from flask import current_app
import pymysql
import pymysql.cursors

logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Module-level SQLAlchemy engine reference (populated lazily on first use)
# ---------------------------------------------------------------------------
_engine = None


def _get_engine():
    """
    Returns the SQLAlchemy engine attached to the current Flask app.
    The engine is created once per process and reused (connection pool).

    Supports:
    - Standard local MySQL connections (plain TCP)
    - Verified AWS RDS TLS connections using the Amazon RDS CA bundle
    - Connection pooling with automatic stale connection pruning (pool_pre_ping)
    - Reconnection handling and safe recycling (pool_recycle)

    NOTE: cursorclass must NOT be in connect_args here; SQLAlchemy's MySQL
    dialect calls cursor.fetchone()[0] during initialisation which breaks
    if DictCursor is active at that point.  We pass DictCursor per-cursor
    inside get_db_cursor() instead.
    """
    global _engine
    if _engine is not None:
        return _engine

    try:
        from sqlalchemy import create_engine
        config = current_app.config
        uri = (
            f"mysql+pymysql://{config['DB_USER']}:{config['DB_PASSWORD']}"
            f"@{config['DB_HOST']}:{config['DB_PORT']}/{config['DB_NAME']}"
            "?charset=utf8mb4"
        )

        connect_args = {
            "connect_timeout": int(config.get("DB_CONNECT_TIMEOUT", 10)),
            "read_timeout": 30,
            "write_timeout": 30,
        }

        # AWS RDS TLS / SSL Configuration
        ssl_ca = config.get("DB_SSL_CA")
        if ssl_ca and os.path.exists(ssl_ca):
            connect_args["ssl"] = {
                "ca": ssl_ca,
                "check_hostname": bool(config.get("DB_SSL_VERIFY", True)),
            }
            logger.info(f"Verified TLS enabled for MySQL connection using CA bundle: {ssl_ca}")
        elif ssl_ca:
            logger.warning(
                f"DB_SSL_CA path specified ('{ssl_ca}') but file does not exist. "
                "Connecting without custom SSL CA certificate."
            )

        pool_size = int(config.get("DB_POOL_SIZE", 10))
        max_overflow = int(config.get("DB_MAX_OVERFLOW", 20))
        pool_recycle = int(config.get("DB_POOL_RECYCLE", 1800))
        pool_timeout = int(config.get("DB_POOL_TIMEOUT", 30))

        _engine = create_engine(
            uri,
            pool_pre_ping=True,       # Discard stale / dropped RDS connections silently
            pool_recycle=pool_recycle, # Recycle connections periodically (default 30 min)
            pool_size=pool_size,
            max_overflow=max_overflow,
            pool_timeout=pool_timeout,
            connect_args=connect_args,
        )
        logger.info(
            f"SQLAlchemy connection pool initialised (pool_size={pool_size}, "
            f"max_overflow={max_overflow}, pool_recycle={pool_recycle}s, TLS={'Enabled' if 'ssl' in connect_args else 'Disabled'})."
        )
        return _engine
    except Exception as exc:
        logger.error(f"Failed to initialise SQLAlchemy engine: {exc}")
        raise


@contextmanager
def get_db_cursor(commit=False):
    """
    Context manager that yields a DictCursor backed by the SQLAlchemy
    connection pool.  Automatically handles commit/rollback and returns
    the connection to the pool when done.

    Usage (unchanged from previous API):
        with get_db_cursor(commit=True) as cursor:
            cursor.execute(...)
    """
    engine = _get_engine()
    # raw_connection() checks out a pooled DBAPI connection
    conn = engine.raw_connection()
    # Explicitly request DictCursor here (safe — after SQLAlchemy init is done)
    cursor = conn.cursor(pymysql.cursors.DictCursor)
    try:
        yield cursor
        if commit:
            conn.commit()
    except Exception as exc:
        conn.rollback()
        logger.error(f"Database error: {exc}")
        raise
    finally:
        cursor.close()
        conn.close()   # returns connection to pool, does NOT close the socket


def get_db_connection():
    """
    Legacy helper — returns a raw PyMySQL connection from the pool.
    Callers are responsible for closing it (which returns it to the pool).

    Prefer get_db_cursor() context manager instead.
    """
    engine = _get_engine()
    conn = engine.raw_connection()
    return conn


def check_db_connection():
    """
    Pings the MySQL server to test connectivity.
    Returns (True, "Connected") or (False, error_message).
    """
    try:
        engine = _get_engine()
        conn = engine.raw_connection()
        try:
            with conn.cursor() as cursor:
                cursor.execute("SELECT 1")
                cursor.fetchone()
        finally:
            conn.close()
        return True, "Database connection successful"
    except Exception as exc:
        return False, str(exc)
