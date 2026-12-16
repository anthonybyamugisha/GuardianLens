from django.conf import settings
from django.contrib.auth.tokens import default_token_generator
from django.core import mail
from django.core.management import call_command
from django.test import TestCase
from rest_framework import status
from rest_framework.test import APITestCase, APIRequestFactory

from accounts.dev_auth import DEMO_USERNAME, DevUserAuthentication
from accounts.models import Family, User
from devices.models import Device
from moderation.models import ModerationEvent


class FamilyTests(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            username="parent@example.com",
            email="parent@example.com",
            password="passw0rd123",
        )

    def test_for_user_creates_one_family_per_parent(self):
        family = Family.for_user(self.user)
        again = Family.for_user(self.user)

        self.assertEqual(family.pk, again.pk)
        self.assertEqual(Family.objects.count(), 1)
        self.assertEqual(family.owner, self.user)

    def test_display_name_falls_back_to_owner(self):
        family = Family.for_user(self.user)

        self.assertEqual(family.display_name, f"{self.user} family")
        family.name = "The Byamugishas"
        family.save(update_fields=["name", "updated_at"])
        self.assertEqual(family.display_name, "The Byamugishas")

    def test_deleting_owner_deletes_family(self):
        family = Family.for_user(self.user)
        self.user.delete()

        self.assertFalse(Family.objects.filter(pk=family.pk).exists())


class RegisterTests(APITestCase):
    def test_register_creates_user(self):
        response = self.client.post(
            "/api/auth/register/",
            {
                "name": "Menhya Joshua",
                "email": "joshua@example.com",
                "password": "passw0rd123",
                "password2": "passw0rd123",
            },
            format="json",
        )
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        user = User.objects.get(email="joshua@example.com")
        self.assertEqual(user.first_name, "Menhya Joshua")
        self.assertEqual(user.username, "joshua@example.com")

    def test_register_email_is_normalized(self):
        self.client.post(
            "/api/auth/register/",
            {
                "name": "Joshua",
                "email": "  JOSHUA@Example.COM ",
                "password": "passw0rd123",
                "password2": "passw0rd123",
            },
            format="json",
        )
        self.assertTrue(User.objects.filter(email="joshua@example.com").exists())

    def test_register_rejects_duplicate_email(self):
        payload = {
            "name": "Joshua",
            "email": "joshua@example.com",
            "password": "passw0rd123",
            "password2": "passw0rd123",
        }
        self.client.post("/api/auth/register/", payload, format="json")
        response = self.client.post("/api/auth/register/", payload, format="json")
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_register_rejects_mismatched_passwords(self):
        response = self.client.post(
            "/api/auth/register/",
            {
                "name": "Joshua",
                "email": "joshua@example.com",
                "password": "passw0rd123",
                "password2": "different123",
            },
            format="json",
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_register_rejects_short_password(self):
        response = self.client.post(
            "/api/auth/register/",
            {
                "name": "Joshua",
                "email": "joshua@example.com",
                "password": "short",
                "password2": "short",
            },
            format="json",
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_register_creates_a_family(self):
        self.client.post(
            "/api/auth/register/",
            {
                "name": "Joshua",
                "email": "joshua@example.com",
                "password": "passw0rd123",
                "password2": "passw0rd123",
            },
            format="json",
        )

        user = User.objects.get(email="joshua@example.com")
        self.assertTrue(Family.objects.filter(owner=user).exists())


class LoginTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            username="joshua@example.com",
            email="joshua@example.com",
            password="passw0rd123",
        )

    def test_login_returns_tokens_and_user(self):
        response = self.client.post(
            "/api/auth/login/",
            {"username": "joshua@example.com", "password": "passw0rd123"},
            format="json",
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertIn("access", response.data)
        self.assertIn("refresh", response.data)
        self.assertEqual(response.data["user"]["email"], "joshua@example.com")

    def test_login_rejects_wrong_password(self):
        response = self.client.post(
            "/api/auth/login/",
            {"username": "joshua@example.com", "password": "wrongpassword"},
            format="json",
        )
        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_refresh_token_round_trip(self):
        token_response = self.client.post(
            "/api/auth/login/",
            {"username": "joshua@example.com", "password": "passw0rd123"},
            format="json",
        )
        refresh = token_response.data["refresh"]
        response = self.client.post(
            "/api/auth/token/refresh/", {"refresh": refresh}, format="json"
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertIn("access", response.data)


class MeTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            username="joshua@example.com",
            email="joshua@example.com",
            password="passw0rd123",
            first_name="Joshua",
        )

    def test_me_requires_authentication(self):
        response = self.client.get("/api/auth/me/")
        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_me_returns_profile(self):
        self.client.force_authenticate(self.user)
        response = self.client.get("/api/auth/me/")
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["email"], "joshua@example.com")
        self.assertEqual(response.data["name"], "Joshua")

    def test_me_returns_the_family(self):
        self.client.force_authenticate(self.user)
        response = self.client.get("/api/auth/me/")
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(
            response.data["family"]["id"],
            Family.for_user(self.user).id,
        )

    def test_me_updates_profile(self):
        self.client.force_authenticate(self.user)
        response = self.client.patch(
            "/api/auth/me/",
            {"name": "Joshua Updated", "phone_number": "+256700000000"},
            format="json",
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.user.refresh_from_db()
        self.assertEqual(self.user.first_name, "Joshua Updated")
        self.assertEqual(self.user.phone_number, "+256700000000")

    def test_me_updates_notification_preferences(self):
        self.client.force_authenticate(self.user)
        response = self.client.patch(
            "/api/auth/me/",
            {
                "push_notifications_enabled": False,
                "email_summary_enabled": False,
            },
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.user.refresh_from_db()
        self.assertFalse(self.user.push_notifications_enabled)
        self.assertFalse(self.user.email_summary_enabled)

    def test_me_keeps_username_in_sync_with_email(self):
        self.client.force_authenticate(self.user)
        response = self.client.patch(
            "/api/auth/me/",
            {"email": "  New.Address@Example.com "},
            format="json",
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.user.refresh_from_db()
        self.assertEqual(self.user.email, "new.address@example.com")
        self.assertEqual(self.user.username, "new.address@example.com")

        login = self.client.post(
            "/api/auth/login/",
            {"username": "new.address@example.com", "password": "passw0rd123"},
            format="json",
        )
        self.assertEqual(login.status_code, status.HTTP_200_OK)


class ChangePasswordTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            username="joshua@example.com",
            email="joshua@example.com",
            password="passw0rd123",
        )
        self.client.force_authenticate(self.user)

    def test_change_password(self):
        response = self.client.post(
            "/api/auth/change-password/",
            {"old_password": "passw0rd123", "new_password": "newpassw0rd456"},
            format="json",
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password("newpassw0rd456"))

    def test_change_password_rejects_wrong_old_password(self):
        response = self.client.post(
            "/api/auth/change-password/",
            {"old_password": "wrong", "new_password": "newpassw0rd456"},
            format="json",
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_change_password_requires_auth(self):
        self.client.logout()
        response = self.client.post(
            "/api/auth/change-password/",
            {"old_password": "passw0rd123", "new_password": "newpassw0rd456"},
            format="json",
        )
        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)


class DevUserAuthenticationTests(TestCase):
    """The DISABLE_AUTH bypass must not hide a real signed-in parent."""

    def test_anonymous_request_becomes_the_demo_user(self):
        request = APIRequestFactory().get("/api/devices/")

        user, _ = DevUserAuthentication().authenticate(request)

        self.assertEqual(user.username, DEMO_USERNAME)

    def test_request_with_a_token_is_left_to_jwt_authentication(self):
        request = APIRequestFactory().get(
            "/api/devices/",
            HTTP_AUTHORIZATION="Bearer some-token",
        )

        self.assertIsNone(DevUserAuthentication().authenticate(request))


class PasswordResetTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            username="joshua@example.com",
            email="joshua@example.com",
            password="passw0rd123",
        )
        mail.outbox.clear()

    def test_request_sends_a_reset_code_for_a_known_email(self):
        response = self.client.post(
            "/api/auth/password-reset/",
            {"email": "Joshua@Example.com"},
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(mail.outbox[0].to, [self.user.email])
        self.assertEqual(mail.outbox[0].from_email, settings.DEFAULT_FROM_EMAIL)

    def test_request_does_not_reveal_unknown_emails(self):
        response = self.client.post(
            "/api/auth/password-reset/",
            {"email": "nobody@example.com"},
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data, self.client.post(
            "/api/auth/password-reset/",
            {"email": self.user.email},
            format="json",
        ).data)
        self.assertEqual(len(mail.outbox), 1)

    def test_confirm_changes_the_password(self):
        token = default_token_generator.make_token(self.user)

        response = self.client.post(
            "/api/auth/password-reset/confirm/",
            {
                "email": self.user.email,
                "token": token,
                "new_password": "newpassw0rd456",
            },
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password("newpassw0rd456"))

    def test_confirm_rejects_a_bad_code(self):
        response = self.client.post(
            "/api/auth/password-reset/confirm/",
            {
                "email": self.user.email,
                "token": "bad-code",
                "new_password": "newpassw0rd456",
            },
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password("passw0rd123"))


class DeleteAccountTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            username="joshua@example.com",
            email="joshua@example.com",
            password="passw0rd123",
        )
        self.client.force_authenticate(self.user)

    def test_delete_requires_the_correct_password(self):
        response = self.client.post(
            "/api/auth/delete-account/",
            {"password": "wrong"},
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertTrue(User.objects.filter(pk=self.user.pk).exists())

    def test_delete_removes_the_account_and_its_family(self):
        family = Family.for_user(self.user)

        response = self.client.post(
            "/api/auth/delete-account/",
            {"password": "passw0rd123"},
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertFalse(User.objects.filter(pk=self.user.pk).exists())
        self.assertFalse(Family.objects.filter(pk=family.pk).exists())


class EmailSummaryCommandTests(APITestCase):
    def setUp(self):
        mail.outbox.clear()
        self.user = User.objects.create_user(
            username="parent@example.com",
            email="parent@example.com",
            password="passw0rd123",
        )
        self.family = Family.for_user(self.user)
        self.device = Device.objects.create(
            family=self.family, name="Alex phone", monitoring_enabled=True
        )
        self.other_user = User.objects.create_user(
            username="other@example.com",
            email="other@example.com",
            password="passw0rd123",
        )

    def add_event(self):
        return ModerationEvent.objects.create(
            family=self.family,
            device=self.device,
            category="sexual",
            risk_level="high",
            decision_reason="visual",
        )

    def test_sends_only_to_opted_in_users_with_recent_activity(self):
        self.add_event()
        self.other_user.email_summary_enabled = False
        self.other_user.save(update_fields=["email_summary_enabled"])

        call_command("send_email_summaries", "--frequency", "daily")

        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(mail.outbox[0].to, [self.user.email])
        self.assertIn("daily summary", mail.outbox[0].subject)
        self.assertIn("Alex phone", mail.outbox[0].body)
    def test_digest_contains_only_the_users_family(self):
        self.add_event()
        other_family = Family.for_user(self.other_user)
        other_device = Device.objects.create(
            family=other_family, name="Other phone", monitoring_enabled=True
        )
        ModerationEvent.objects.create(
            family=other_family,
            device=other_device,
            category="violence",
            risk_level="high",
            decision_reason="visual",
        )

        call_command("send_email_summaries", "--frequency", "daily")

        self.assertEqual(len(mail.outbox), 2)
        own_message = next(
            message for message in mail.outbox if message.to == [self.user.email]
        )
        self.assertIn("Alex phone", own_message.body)
        self.assertNotIn("Other phone", own_message.body)

    def test_respects_the_saved_frequency(self):
        self.add_event()
        self.user.email_summary_frequency = User.EmailSummaryFrequency.WEEKLY
        self.user.save(update_fields=["email_summary_frequency"])

        call_command("send_email_summaries", "--frequency", "daily")
        self.assertEqual(len(mail.outbox), 0)

        call_command("send_email_summaries", "--frequency", "weekly")
        self.assertEqual(len(mail.outbox), 1)
        self.assertIn("weekly summary", mail.outbox[0].subject)

    def test_dry_run_does_not_send(self):
        self.add_event()

        call_command("send_email_summaries", "--frequency", "daily", "--dry-run")

        self.assertEqual(len(mail.outbox), 0)

    def test_me_accepts_the_summary_frequency(self):
        self.client.force_authenticate(self.user)
        response = self.client.patch(
            "/api/auth/me/",
            {
                "email_summary_enabled": True,
                "email_summary_frequency": "weekly",
            },
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.user.refresh_from_db()
        self.assertEqual(self.user.email_summary_frequency, "weekly")
