import logging
from flask import Flask
from flask_cors import CORS
from app.config import config_by_name
from app.utils.responses import error_response
from app.services.firebase_service import init_firebase

def create_app(config_name='development'):
    """
    Application factory for the Flask REST API.
    """
    # Configure logging
    logging.basicConfig(
        level=logging.INFO,
        format='%(asctime)s [%(levelname)s] %(name)s: %(message)s'
    )
    logger = logging.getLogger(__name__)

    app = Flask(__name__)
    
    # Load configuration
    config_obj = config_by_name.get(config_name, config_by_name['default'])
    app.config.from_object(config_obj)

    # Enable CORS for Flutter web & mobile clients
    CORS(app, resources={r"/api/*": {"origins": "*"}})

    # Initialize Firebase Admin SDK
    init_firebase(app.config)

    # Register Blueprints
    from app.routes.health_routes import health_bp
    from app.routes.auth_routes import auth_bp
    from app.routes.profile_routes import profile_bp
    from app.routes.consultation_routes import consultation_bp
    from app.routes.case_routes import case_bp
    from app.routes.message_routes import message_bp
    from app.routes.recommendation_routes import recommendation_bp
    from app.routes.attendance_routes import attendance_bp
    from app.routes.waiting_list_routes import waiting_list_bp
    from app.routes.feedback_routes import feedback_bp
    from app.routes.notification_routes import notification_bp
    from app.routes.analytics_routes import analytics_bp
    from app.routes.admin_event_routes import admin_events_bp
    from app.routes.file_routes import file_bp
    from app.routes.directory_routes import directory_bp

    app.register_blueprint(health_bp)
    app.register_blueprint(auth_bp)
    app.register_blueprint(profile_bp)
    app.register_blueprint(consultation_bp)
    app.register_blueprint(case_bp)
    app.register_blueprint(message_bp)
    app.register_blueprint(recommendation_bp)
    app.register_blueprint(attendance_bp)
    app.register_blueprint(waiting_list_bp)
    app.register_blueprint(feedback_bp)
    app.register_blueprint(notification_bp, url_prefix='/api/notifications')
    app.register_blueprint(analytics_bp, url_prefix='/api/analytics')
    app.register_blueprint(admin_events_bp)
    app.register_blueprint(file_bp)
    app.register_blueprint(directory_bp)

    # Global Error Handlers
    @app.errorhandler(400)
    def handle_bad_request(e):
        return error_response(
            message=str(e.description) if hasattr(e, 'description') else "Bad request",
            error_code="BAD_REQUEST",
            status_code=400
        )

    @app.errorhandler(401)
    def handle_unauthorized(e):
        return error_response(
            message="Unauthorized: Authentication token is missing or invalid",
            error_code="UNAUTHORIZED",
            status_code=401
        )

    @app.errorhandler(403)
    def handle_forbidden(e):
        return error_response(
            message="Forbidden: You do not have permission to access this resource",
            error_code="FORBIDDEN",
            status_code=403
        )

    @app.errorhandler(404)
    def handle_not_found(e):
        return error_response(
            message="Resource not found",
            error_code="NOT_FOUND",
            status_code=404
        )

    @app.errorhandler(500)
    def handle_internal_error(e):
        logger.error(f"Internal server error: {str(e)}")
        return error_response(
            message="An unexpected internal server error occurred",
            error_code="INTERNAL_SERVER_ERROR",
            status_code=500
        )

    logger.info("Flask application initialized successfully.")
    return app
