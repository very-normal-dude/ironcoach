"""Configure Gmail SMTP for local IronCoach development; never print credentials."""
import getpass
import os
import re
import smtplib
import ssl
import warnings
from email.message import EmailMessage
from pathlib import Path

from dotenv import dotenv_values, set_key

BACKEND = Path(__file__).resolve().parents[1]
SMTP_KEYS = (
    "SMTP_HOST", "SMTP_PORT", "SMTP_SECURITY", "SMTP_SENDER",
    "SMTP_USERNAME", "SMTP_PASSWORD",
)


def gmail_settings(email: str, app_password: str) -> dict[str, str]:
    email = email.strip().lower()
    password = "".join(app_password.split())
    if not re.fullmatch(r"[a-z0-9._+%-]+@gmail\.com", email):
        raise ValueError("Enter your dedicated Gmail address.")
    if not re.fullmatch(r"[a-zA-Z0-9]{16}", password):
        raise ValueError("Enter the 16-character Google App Password, not your normal password.")
    return dict(zip(SMTP_KEYS, (
        "smtp.gmail.com", "587", "starttls", email, email, password,
    )))


def send_test(values: dict[str, str]) -> None:
    message = EmailMessage()
    message["From"] = values["SMTP_SENDER"]
    message["To"] = values["SMTP_SENDER"]
    message["Subject"] = "IronCoach SMTP setup test"
    message.set_content("IronCoach's SMTP settings were accepted. This is not a password reset code.")
    with smtplib.SMTP(values["SMTP_HOST"], int(values["SMTP_PORT"]), timeout=15) as client:
        client.starttls(context=ssl.create_default_context())
        client.login(values["SMTP_USERNAME"], values["SMTP_PASSWORD"])
        client.send_message(message)


def configure(env_file: Path, email: str, app_password: str) -> None:
    if not env_file.is_file():
        raise ValueError("backend/.env is missing. Complete the backend setup first.")
    if {key.upper() for key in os.environ}.intersection(SMTP_KEYS):
        raise ValueError("Clear SMTP_* environment overrides before setup; they take priority over .env.")
    if any(key.upper() in SMTP_KEYS and key not in SMTP_KEYS for key in dotenv_values(env_file)):
        raise ValueError("Use uppercase SMTP_* keys in backend/.env before running setup.")
    values = gmail_settings(email, app_password)
    # Test authentication and delivery before touching the existing configuration.
    send_test(values)
    for key, value in values.items():
        updated, _, _ = set_key(str(env_file), key, value)
        if not updated:
            raise OSError("Could not save SMTP settings.")


def main() -> int:
    print("Gmail SMTP setup for IronCoach (local development).")
    print("Use a dedicated Gmail account with 2-Step Verification and an App Password.")
    print("Create one at https://myaccount.google.com/apppasswords")
    print("This sends one test email to your own Gmail inbox and saves settings in backend/.env.")
    print("Never share your App Password or commit .env.")
    try:
        email = input("Gmail address: ")
        # Abort instead of allowing an echoed password if input is not a terminal.
        with warnings.catch_warnings():
            warnings.simplefilter("error", getpass.GetPassWarning)
            password = getpass.getpass("Google App Password (hidden): ")
        configure(BACKEND / ".env", email, password)
    except ValueError as error:
        print(f"Setup failed: {error}")
        return 1
    except smtplib.SMTPAuthenticationError:
        print("Gmail rejected authentication. Verify your Gmail address and App Password.")
        return 1
    except (OSError, getpass.GetPassWarning, EOFError, KeyboardInterrupt):
        print("Setup failed or was cancelled. Check your internet connection and local .env permissions.")
        return 1
    print("SMTP accepted the test email. Settings saved in backend/.env.")
    print("Check your inbox or spam, restart the backend, then test Forgot Password.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
