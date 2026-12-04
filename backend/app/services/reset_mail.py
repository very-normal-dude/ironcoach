"""SMTP delivery for password recovery. Tests can inject a callable mailer."""
import logging
import smtplib
import ssl
from collections.abc import Callable
from email.message import EmailMessage

from app.config import settings

logger = logging.getLogger(__name__)


def send_reset_mail(email: str, code: str) -> None:
    if not settings.smtp_host or not settings.smtp_sender:
        return
    message = EmailMessage()
    message["From"] = settings.smtp_sender
    message["To"] = email
    message["Subject"] = "IronCoach password reset"
    message.set_content(
        f"Your IronCoach password reset code is {code}.\n"
        "It expires in 10 minutes. If you did not request it, you can ignore this email.\n\n"
        f"رمز إعادة تعيين كلمة مرور IronCoach هو {code}.\n"
        "تنتهي صلاحيته بعد 10 دقائق. إذا لم تطلبه، يمكنك تجاهل هذه الرسالة."
    )
    security = settings.smtp_security
    if security == "local" and (
        settings.smtp_host not in {"localhost", "127.0.0.1", "::1"} or settings.smtp_username
    ):
        raise ValueError("Local SMTP requires a loopback host and no authentication")
    context = ssl.create_default_context()
    address = (settings.smtp_host, settings.smtp_port)
    client = (
        smtplib.SMTP_SSL(*address, timeout=10, context=context)
        if security == "ssl"
        else smtplib.SMTP(*address, timeout=10)
    )
    with client:
        if security == "starttls":
            client.starttls(context=context)
        if settings.smtp_username:
            client.login(settings.smtp_username, settings.smtp_password.get_secret_value())
        client.send_message(message)


def get_reset_mailer() -> Callable[[str, str], None]:
    return send_reset_mail


def deliver_reset_mail(mailer: Callable[[str, str], None], email: str, code: str) -> None:
    try:
        mailer(email, code)
    except (OSError, ValueError):
        logger.warning("Password reset email delivery failed")
