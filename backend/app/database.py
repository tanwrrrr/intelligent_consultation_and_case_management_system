import pymysql
import pymysql.cursors
from contextlib import contextmanager
from flask import current_app
import logging

logger = logging.getLogger(__name__)

def get_db_connection():
    """
    Creates and returns a raw PyMySQL connection using current app config.
    """
    config = current_app.config
    return pymysql.connect(
        host=config['DB_HOST'],
        port=config['DB_PORT'],
        user=config['DB_USER'],
        password=config['DB_PASSWORD'],
        database=config['DB_NAME'],
        cursorclass=pymysql.cursors.DictCursor,
        autocommit=False,
        charset='utf8mb4'
    )

@contextmanager
def get_db_cursor(commit=False):
    """
    Context manager that yields a database cursor and automatically handles
    commit/rollback and connection closing.
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    try:
        yield cursor
        if commit:
            conn.commit()
    except Exception as e:
        conn.rollback()
        logger.error(f"Database error occurred: {str(e)}")
        raise e
    finally:
        cursor.close()
        conn.close()

def check_db_connection():
    """
    Pings the MySQL server to test connectivity.
    Returns (True, "Connected") or (False, error_message).
    """
    try:
        config = current_app.config
        conn = pymysql.connect(
            host=config['DB_HOST'],
            port=config['DB_PORT'],
            user=config['DB_USER'],
            password=config['DB_PASSWORD'],
            database=config['DB_NAME'],
            connect_timeout=3
        )
        with conn.cursor() as cursor:
            cursor.execute("SELECT 1")
            cursor.fetchone()
        conn.close()
        return True, "Database connection successful"
    except Exception as e:
        return False, str(e)
