# Stage 8 defensive security review

The review covers source and disposable verification. It does not certify
internet deployment, regulatory compliance or clinical safety.

| Severity | Finding and disposition |
| --- | --- |
| High for public deployment | The app enables wildcard development CORS and default API docs, with no central request-body limit or general login throttling observed. Keep the demo backend on a controlled host. Define deployment origins, transport, limits and exposure before publishing an Internet service. |
| Medium | Registration passed overlong UTF-8 passwords to bcrypt, and login could do the same for existing accounts. Registration now returns a controlled 422 without echoing the password, and login rejects these values with the ordinary 401 response. |
| Low | JWT verification checked expiration when present. It now requires both subject and expiration, which the app already issues. Password reset retains the existing token-version revocation behavior. |
| Medium | SQLite files and backups can contain account and health-related records. The project backup workflow copies data without encryption and does not apply automatic expiry. Restrict access to both and define deletion and backup retention before deployment. |
| Medium | The application SQLite engine has no per-connection foreign-key enablement visible in its configuration. Migration verification checks relationships separately. Review existing datasets and delete behavior before changing enforcement policy. |
| Medium | Provider quotas are process-local. A restart resets the allowance. ANES external explanations require consent and use a derived snapshot. External retention depends on the configured provider and has not been verified. |
| Informational | JWT startup validates signing keys and bcrypt hashes passwords. The API regression suite covers ownership, account isolation, and migration and restore behavior. |

Deleted ANES recommendation snapshots are cleared while retry metadata can be
retained for the receipt lifetime. Historical backups can preserve older copies.
Demo data, keys, tokens and databases belong outside Git.

Review evidence: [auth routes](../backend/app/routers/auth.py),
[JWT and passwords](../backend/app/security.py), [server configuration](../backend/app/main.py),
[database engine](../backend/app/database.py), [migration fixtures](../backend/tests/test_migrations.py),
[consent regressions](../backend/tests/test_nutrition_discussion.py) and
[recommendation storage](../backend/app/routers/nutrition_recommendations.py).

The resumed focused regression run passed 48 tests across migrations and restore, JWT configuration, ATES and ANES discussion privacy. It retained the known TestClient dependency warning. Production deployment controls and backup policy remain open.
