from flask import Blueprint, current_app
from app.utils.responses import success_response
from app.database import check_db_connection
from app.services.firebase_service import is_firebase_ready

health_bp = Blueprint('health', __name__, url_prefix='/api')

@health_bp.route('/health', methods=['GET'])
def health_check():
    """
    Health check endpoint to verify backend status, MySQL connectivity, 
    and Firebase service readiness.
    """
    db_connected, db_message = check_db_connection()
    firebase_ready = is_firebase_ready()

    status = "HEALTHY" if db_connected else "DEGRADED"

    health_data = {
        "status": status,
        "service": "Intelligent Consultation & Case Management System API",
        "version": "1.0.0",
        "environment": current_app.config.get('ENV', 'development'),
        "database": {
            "status": "connected" if db_connected else "disconnected",
            "message": db_message,
            "host": current_app.config.get('DB_HOST'),
            "database_name": current_app.config.get('DB_NAME')
        },
        "firebase": {
            "status": "initialized" if firebase_ready else "not_configured",
            "mode": "live" if firebase_ready else "dev_stub"
        },
        "recommendation_weights": {
            "expertise": current_app.config.get('REC_WEIGHT_EXPERTISE'),
            "availability": current_app.config.get('REC_WEIGHT_AVAILABILITY'),
            "rating": current_app.config.get('REC_WEIGHT_RATING')
        }
    }

    status_code = 200 if db_connected else 503
    return success_response(data=health_data, message="Health check performed", status_code=status_code)
