import os
import smtplib
import logging
from urllib.parse import urlparse, parse_qs
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from email.utils import formataddr, formatdate, make_msgid
from flask import current_app, render_template

logger = logging.getLogger(__name__)

def is_smtp_configured():
    """
    Check if custom SMTP email sending is enabled and properly configured.
    Returns False if disabled or if credentials are empty.
    """
    config = current_app.config if current_app else {}
    enabled = config.get('SMTP_ENABLED', False)
    user = (config.get('SMTP_USER') or '').strip()
    password = (config.get('SMTP_PASSWORD') or '').strip()
    host = (config.get('SMTP_HOST') or '').strip()

    return bool(enabled and user and password and host)

def generate_action_link(mode, email):
    """
    Generates a genuine Firebase action link (email verification or password reset)
    using the Firebase Admin SDK.
    
    If custom hosting is deployed (ACTION_HANDLER_DEPLOYED=1), extracts oobCode and apiKey
    to route safely to the custom UniConsult action page.
    If custom hosting has not yet been deployed, returns the authentic Firebase action link
    directly so links remain immediately functional without breaking.
    """
    from app.services.firebase_service import is_firebase_ready
    from firebase_admin import auth

    config = current_app.config if current_app else {}
    base_action_url = config.get('ACTION_HANDLER_BASE_URL', 'https://fypproject-82e3f.web.app/auth/action')
    action_handler_deployed = config.get('ACTION_HANDLER_DEPLOYED', False)

    # In testing or dev stub mode:
    is_testing = config.get('TESTING', False)
    if is_testing or not is_firebase_ready():
        logger.info(f"[DEV_STUB] Generated test action link for '{email}' (mode={mode})")
        return f"{base_action_url}?mode={mode}&oobCode=dev_test_code_{mode}_{email.replace('@', '_')}&apiKey=mock_api_key"

    try:
        # Generate authentic Firebase action link
        if mode == 'verifyEmail':
            firebase_link = auth.generate_email_verification_link(email)
        elif mode == 'resetPassword':
            firebase_link = auth.generate_password_reset_link(email)
        else:
            raise ValueError(f"Unsupported action mode: {mode}")

        logger.info(f"Firebase Admin SDK generated authentic link for '{email}' (mode={mode})")

        # If custom hosting has been deployed, construct link to custom action page
        if action_handler_deployed:
            try:
                from urllib.parse import urlencode
                parsed = urlparse(firebase_link)
                params = parse_qs(parsed.query)
                query_dict = {k: v[0] for k, v in params.items() if v}
                query_dict['mode'] = mode
                if 'oobCode' in query_dict:
                    custom_url = f"{base_action_url}?{urlencode(query_dict)}"
                    logger.info(f"Custom hosting action URL prepared: {custom_url}")
                    return custom_url
            except Exception as parse_err:
                logger.warning(f"Could not parse action code from Firebase link ({parse_err}). Falling back to original link.")


        # Default fallback: return authentic Firebase link
        return firebase_link

    except Exception as e:
        logger.error(f"Failed to generate Firebase action link for '{email}' (mode={mode}): {e}")
        raise

def send_smtp_email(to_email, subject, html_content, text_content=None):
    """
    Sends a multipart MIME email (HTML + Plain Text fallback) via SMTP.
    Works with Gmail App Passwords, Brevo, or any standard SMTP server.
    """
    config = current_app.config if current_app else {}
    host = config.get('SMTP_HOST', 'smtp.gmail.com')
    port = int(config.get('SMTP_PORT', 587))
    user = (config.get('SMTP_USER') or '').strip()
    raw_password = (config.get('SMTP_PASSWORD') or '').strip()
    # Strip spaces in case 16-character Google App Password was copied with spaces
    password = raw_password.replace(' ', '')
    from_email = (config.get('SMTP_FROM_EMAIL') or user or 'noreply.uniconsult@gmail.com').strip()
    from_name = config.get('SMTP_FROM_NAME', 'UniConsult')
    use_tls = config.get('SMTP_USE_TLS', True)
    use_ssl = config.get('SMTP_USE_SSL', False)

    msg = MIMEMultipart('alternative')
    msg['Subject'] = subject
    msg['From'] = formataddr((from_name, from_email))
    msg['To'] = to_email
    msg['Date'] = formatdate(localtime=True)
    msg['Message-ID'] = make_msgid(domain='uniconsult.local')

    # Attach plain-text fallback first
    if text_content:
        part_text = MIMEText(text_content, 'plain', 'utf-8')
        msg.attach(part_text)

    # Attach HTML version second (email clients will prioritize the last attached part)
    part_html = MIMEText(html_content, 'html', 'utf-8')
    msg.attach(part_html)

    try:
        if use_ssl:
            server = smtplib.SMTP_SSL(host, port, timeout=15)
        else:
            server = smtplib.SMTP(host, port, timeout=15)
            if use_tls:
                server.starttls()

        if user and password:
            server.login(user, password)

        server.sendmail(from_email, [to_email], msg.as_string())
        server.quit()

        logger.info(f"Custom SMTP email successfully dispatched to {to_email} (Subject: '{subject}')")
        return True, "Email sent successfully"

    except Exception as e:
        logger.error(f"Failed to send email to {to_email} via SMTP: {e}")
        return False, str(e)

def send_verification_email(email, name=None):
    """
    Orchestrates sending a custom HTML Verification Email via SMTP.
    If SMTP is not configured, signals that client should use Firebase fallback.
    """
    if not is_smtp_configured():
        logger.info(
            f"Custom SMTP not configured. Preserving Firebase client SDK fallback for email verification ({email})."
        )
        return {
            "success": True,
            "fallback": True,
            "provider": "firebase_client_fallback",
            "message": "Custom SMTP is not enabled. Use Firebase Auth client SDK (user.sendEmailVerification())."
        }

    try:
        action_url = generate_action_link('verifyEmail', email)

        html_content = render_template('emails/email_verification.html', action_url=action_url, name=name, email=email)
        text_content = render_template('emails/email_verification.txt', action_url=action_url, name=name, email=email)

        success, msg = send_smtp_email(
            to_email=email,
            subject="Verify Your Email Address | UniConsult",
            html_content=html_content,
            text_content=text_content
        )

        return {
            "success": success,
            "fallback": not success,
            "provider": "custom_smtp" if success else "failed",
            "message": msg if success else f"SMTP send failed: {msg}"
        }

    except Exception as e:
        logger.error(f"Error in send_verification_email for {email}: {e}")
        return {
            "success": False,
            "fallback": True,
            "provider": "error",
            "error": str(e),
            "message": f"Failed to send custom email: {str(e)}"
        }

def send_invitation_email(email, name=None, role='USER', action_url=None):
    """
    Sends an invitation email to a newly Admin-provisioned user.
    Contains a Firebase password reset link so they can set their own password.
    If SMTP is not configured, logs the invitation link for manual delivery.
    """
    if not action_url:
        try:
            action_url = generate_action_link('resetPassword', email)
        except Exception as e:
            logger.error(f"Could not generate invitation link for {email}: {e}")
            action_url = '#'

    if not is_smtp_configured():
        logger.info(
            f"[INVITATION] SMTP not configured. Invitation link for '{email}' (role={role}): {action_url}"
        )
        return {
            "success": True,
            "fallback": True,
            "provider": "log_only",
            "action_url": action_url,
            "message": "SMTP not configured. Invitation link logged — deliver manually or configure SMTP."
        }

    try:
        html_content = render_template(
            'emails/user_invitation.html',
            action_url=action_url,
            name=name,
            email=email,
            role=role
        )
        text_content = (
            f"Hello {name or email},\n\n"
            f"You have been invited to UniConsult as a {role}.\n\n"
            f"Set your password here (link expires in 24 hours):\n{action_url}\n\n"
            "If you did not expect this invitation, please ignore this email.\n\n"
            "— UniConsult Team"
        )

        success, msg = send_smtp_email(
            to_email=email,
            subject=f"You're Invited to UniConsult | Set Your Password",
            html_content=html_content,
            text_content=text_content
        )

        return {
            "success": success,
            "fallback": not success,
            "provider": "custom_smtp" if success else "failed",
            "action_url": action_url,
            "message": msg if success else f"SMTP send failed: {msg}"
        }

    except Exception as e:
        logger.error(f"Error sending invitation email to {email}: {e}")
        return {
            "success": False,
            "fallback": True,
            "provider": "error",
            "action_url": action_url,
            "error": str(e),
            "message": f"Failed to send invitation email: {str(e)}"
        }


def send_password_reset_email(email, name=None):
    """
    Orchestrates sending a custom HTML Password Reset Email via SMTP.
    If SMTP is not configured, signals that client should use Firebase fallback.
    """
    if not is_smtp_configured():
        logger.info(
            f"Custom SMTP not configured. Preserving Firebase client SDK fallback for password reset ({email})."
        )
        return {
            "success": True,
            "fallback": True,
            "provider": "firebase_client_fallback",
            "message": "Custom SMTP is not enabled. Use Firebase Auth client SDK (sendPasswordResetEmail())."
        }

    try:
        action_url = generate_action_link('resetPassword', email)

        html_content = render_template('emails/password_reset.html', action_url=action_url, name=name, email=email)
        text_content = render_template('emails/password_reset.txt', action_url=action_url, name=name, email=email)

        success, msg = send_smtp_email(
            to_email=email,
            subject="Reset Your Password | UniConsult",
            html_content=html_content,
            text_content=text_content
        )

        return {
            "success": success,
            "fallback": not success,
            "provider": "custom_smtp" if success else "failed",
            "message": msg if success else f"SMTP send failed: {msg}"
        }

    except Exception as e:
        logger.error(f"Error in send_password_reset_email for {email}: {e}")
        return {
            "success": False,
            "fallback": True,
            "provider": "error",
            "error": str(e),
            "message": f"Failed to send custom email: {str(e)}"
        }
