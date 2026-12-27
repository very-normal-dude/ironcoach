import os
import smtplib
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from dotenv import dotenv_values
from scripts import setup_smtp


class SetupSMTPTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.env = Path(self.temp.name) / ".env"
        self.original = "SECRET_KEY=existing-key\nDATABASE_URL=sqlite:///existing.db\n"
        self.env.write_text(self.original, encoding="utf-8")
        self.addCleanup(patch.stopall)
        patch.dict(os.environ, {}, clear=True).start()

    def test_saves_only_smtp_settings_after_tls_delivery(self):
        with patch.object(setup_smtp.smtplib, "SMTP") as smtp:
            setup_smtp.configure(self.env, "tester@gmail.com", "abcd efgh ijkl mnop")
            client = smtp.return_value.__enter__.return_value
            self.assertEqual([call[0] for call in client.method_calls],
                             ["starttls", "login", "send_message"])
            client.login.assert_called_once_with("tester@gmail.com", "abcdefghijklmnop")
            message = client.send_message.call_args.args[0]
            self.assertEqual(message["To"], "tester@gmail.com")
            self.assertNotIn("abcdefghijklmnop", message.as_string())
        values = dotenv_values(self.env)
        self.assertEqual(values["SECRET_KEY"], "existing-key")
        self.assertEqual(values["DATABASE_URL"], "sqlite:///existing.db")
        self.assertEqual(values["SMTP_HOST"], "smtp.gmail.com")
        self.assertEqual(values["SMTP_SECURITY"], "starttls")
        self.assertEqual(values["SMTP_PASSWORD"], "abcdefghijklmnop")

    def test_auth_failure_preserves_existing_file(self):
        with patch.object(setup_smtp, "send_test", side_effect=smtplib.SMTPAuthenticationError(535, b"Rejected")):
            with self.assertRaises(smtplib.SMTPAuthenticationError):
                setup_smtp.configure(self.env, "tester@gmail.com", "abcdefghijklmnop")
        self.assertEqual(self.env.read_text(), self.original)

    def test_invalid_input_and_environment_override_do_not_send(self):
        with patch.object(setup_smtp, "send_test") as send:
            with self.assertRaises(ValueError):
                setup_smtp.configure(self.env, "tester@gmail.com", "bad-password")
            with patch.dict(os.environ, {"smtp_host": "other"}):
                with self.assertRaises(ValueError):
                    setup_smtp.configure(self.env, "tester@gmail.com", "abcdefghijklmnop")
            send.assert_not_called()
        self.assertEqual(self.env.read_text(), self.original)


if __name__ == "__main__":
    unittest.main()
