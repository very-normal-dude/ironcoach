# Password recovery API for Nour

Both endpoints are public and expect JSON. The existing sign-in endpoint still expects form data.

| Action | Endpoint | JSON body | Response |
| --- | --- | --- | --- |
| Request or resend | `POST /auth/password-reset/request` | `{"email":"user@example.org"}` | `202` with `{"message":"If the account exists, a reset code will be sent."}` |
| Set the new password | `POST /auth/password-reset/confirm` | `{"email":"user@example.org","code":"012345","new_password":"new-passphrase"}` | `204` with an empty body |

- After `202`, show the code and new-password form. The response is the same for unknown accounts, throttled requests, and requests accepted for delivery. SMTP delivery can fail after acceptance.
- Keep the code as a string to preserve leading zeroes. A code is valid for 10 minutes and up to five confirmation attempts. Successfully issuing a replacement invalidates the previous code. Enable the resend button after 60 seconds.
- New passwords must have 8–64 characters and fit within bcrypt’s 72-byte UTF-8 limit. Confirm the new password locally before submission.
- Confirmation returns `400` with `{"detail":"Invalid or expired reset code"}` for invalid, expired, used, or throttled codes. A password outside the supported range returns `400` with `{"detail":"Invalid new password"}`. Invalid JSON or fields return `422`.
- After `204`, return to sign-in. Existing tokens for that account will receive `401` on protected requests. Other accounts’ tokens remain valid.

The database enforces a 60-second cooldown and hourly limits of five code requests per normalized email and 20 per IP. Confirmation has separate hourly limits of 15 attempts per normalized email and 60 per IP. Behind a reverse proxy, configure Uvicorn to trust forwarded IP information only from the actual proxy. Keep the same `SECRET_KEY` across API workers since it also keys the reset digest and rate-limit identifiers.

## Backend setup

1. Keep the existing backend environment and `SECRET_KEY`. Start the API normally with `uvicorn app.main:app --reload` from `backend/`. SQLite startup upgrades the schema to v4, creating a timestamped backup of an existing database before upgrading.
2. For automated tests, run `python -m pytest` from `backend/`. Recovery tests use an injected fake mailer and a temporary SQLite database.
3. For manual testing without sending external email, start an SMTP capture service on the same machine and set `SMTP_HOST=127.0.0.1`, `SMTP_PORT` to its listening port, `SMTP_SECURITY=local` and `SMTP_SENDER=ironcoach@example.org` in `backend/.env`. Leave `SMTP_USERNAME` and `SMTP_PASSWORD` empty. Read the message in the capture service, then enter its code in the app.
4. For external delivery when authorized, configure an SMTP relay you already have access to. Set `SMTP_HOST`, `SMTP_PORT`, `SMTP_SENDER`, and the relay credentials if required. Use `SMTP_SECURITY=starttls` (typically port 587) or `SMTP_SECURITY=ssl` (typically port 465) according to the relay’s settings. The sender must be permitted by the relay. Restart the API after changing the environment.

## Gmail setup for local development (optional)

Use a dedicated Gmail sender account, not your personal mailbox. Enable Google 2-Step Verification and create an App Password at https://myaccount.google.com/apppasswords. Some Google accounts do not permit App Passwords; in that case use an authorized SMTP relay or local capture instead.

From `backend/` with your existing virtual environment active and `.env` already configured:

```powershell
python scripts/setup_smtp.py
```

Enter the dedicated Gmail address and the generated App Password at the hidden local prompt. The helper sends one explicitly labeled test email to the sender using STARTTLS on port 587. Only after SMTP accepts that message does it update the six SMTP settings in `.env`, preserving your existing database and signing key. Never share the App Password, paste it into chat, or commit `.env`. Check the inbox (including spam), restart FastAPI, and request a reset for a registered test account whose inbox you control. The SMTP test is not a reset code and does not prove inbox delivery. Provider limits apply; this is intended for local development and demonstration, not production-scale email.

SMTP is disabled by default. Local capture is free. External delivery can be free if the relay offers sufficient quota and permits your sender. Provider quotas, authentication rules, hosting egress restrictions and spam filtering can affect delivery. Delivery runs after the API response, with no durable queue or automatic retry. If delivery fails or the worker stops, the user can request a new code after the cooldown. The server logs a generic delivery failure without recording the address or code.
