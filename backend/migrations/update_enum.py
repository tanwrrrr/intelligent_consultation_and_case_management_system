from app import create_app
from app.database import get_db_cursor

app = create_app()
with app.app_context():
    with get_db_cursor(commit=True) as cur:
        cur.execute("ALTER TABLE institutional_directory MODIFY COLUMN status ENUM('ELIGIBLE', 'REGISTERED', 'DISABLED', 'LINKED') DEFAULT 'ELIGIBLE'")
        print("Updated institutional_directory status ENUM to include LINKED.")

