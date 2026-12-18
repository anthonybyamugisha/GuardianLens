from datetime import timedelta

from django.test import override_settings
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase

from accounts.models import Family, User
from alerts.models import Alert
from alerts.services import MONITORING_STOPPED_KIND
from devices.models import Device
from moderation.models import ModerationEvent


class AlertAPITests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            username="parent@example.com",
            email="parent@example.com",
            password="passw0rd123",
        )
        self.family = Family.for_user(self.user)
        self.device = Device.objects.create(family=self.family, name="Child phone")
        event = ModerationEvent.objects.create(
            device=self.device,
            family=self.family,
            category=ModerationEvent.Category.TEXT,
            risk_level=ModerationEvent.RiskLevel.MEDIUM,
            decision_reason=ModerationEvent.DecisionReason.TEXT,
        )
        Alert.objects.get_or_create(event=event)
        self.client.force_authenticate(self.user)

    def test_alert_list_for_parent(self):
        response = self.client.get("/api/alerts/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["count"], 1)

    def test_alert_list_is_scoped_to_the_family(self):
        other = User.objects.create_user(
            username="other@example.com",
            email="other@example.com",
            password="passw0rd123",
        )
        other_device = Device.objects.create(
            family=Family.for_user(other), name="Other phone"
        )
        other_event = ModerationEvent.objects.create(
            device=other_device,
            category=ModerationEvent.Category.VIOLENCE,
            risk_level=ModerationEvent.RiskLevel.HIGH,
            decision_reason=ModerationEvent.DecisionReason.TEXT,
        )
        Alert.objects.get_or_create(event=other_event)

        response = self.client.get("/api/alerts/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["count"], 1)
        self.assertEqual(
            response.data["results"][0]["device_name"], self.device.name
        )

    def test_alert_includes_event_metadata(self):
        response = self.client.get("/api/alerts/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        alert = response.data["results"][0]
        self.assertEqual(alert["category"], ModerationEvent.Category.TEXT)
        self.assertEqual(alert["risk_level"], ModerationEvent.RiskLevel.MEDIUM)
        self.assertEqual(alert["device_name"], self.device.name)
        self.assertEqual(alert["status"], Alert.Status.PENDING)

    def test_alert_list_pending_only(self):
        response = self.client.get("/api/alerts/?status=pending")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data["results"]), 1)

    def test_alert_list_filters_by_risk_level(self):
        response = self.client.get("/api/alerts/?risk_level=high")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["count"], 0)

    def test_parent_can_resolve_an_alert(self):
        alert = Alert.objects.get()

        response = self.client.patch(
            f"/api/alerts/{alert.pk}/",
            {"status": Alert.Status.RESOLVED},
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        alert.refresh_from_db()
        self.assertEqual(alert.status, Alert.Status.RESOLVED)

    def test_alert_for_mismatched_family_and_device_is_not_leaked(self):
        other = User.objects.create_user(
            username="other-device@example.com",
            email="other-device@example.com",
            password="passw0rd123",
        )
        other_device = Device.objects.create(
            family=Family.for_user(other), name="Other phone"
        )
        mismatched_event = ModerationEvent.objects.create(
            device=other_device,
            family=self.family,
            category=ModerationEvent.Category.VIOLENCE,
            risk_level=ModerationEvent.RiskLevel.HIGH,
            decision_reason=ModerationEvent.DecisionReason.TEXT,
        )
        Alert.objects.get_or_create(event=mismatched_event)

        response = self.client.get("/api/alerts/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["count"], 1)
        self.assertEqual(
            response.data["results"][0]["device_name"], self.device.name
        )

    def test_parent_cannot_set_delivery_status(self):
        alert = Alert.objects.get()

        response = self.client.patch(
            f"/api/alerts/{alert.pk}/",
            {"status": Alert.Status.SENT},
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        alert.refresh_from_db()
        self.assertEqual(alert.status, Alert.Status.PENDING)

    def test_resolve_hides_other_families(self):
        other = User.objects.create_user(
            username="other@example.com",
            email="other@example.com",
            password="passw0rd123",
        )
        other_device = Device.objects.create(
            family=Family.for_user(other), name="Other phone"
        )
        other_event = ModerationEvent.objects.create(
            device=other_device,
            category=ModerationEvent.Category.VIOLENCE,
            risk_level=ModerationEvent.RiskLevel.HIGH,
            decision_reason=ModerationEvent.DecisionReason.TEXT,
        )
        other_alert = Alert.objects.get_or_create(event=other_event)[0]

        response = self.client.patch(
            f"/api/alerts/{other_alert.pk}/",
            {"status": Alert.Status.RESOLVED},
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_404_NOT_FOUND)
        other_alert.refresh_from_db()
        self.assertEqual(other_alert.status, Alert.Status.PENDING)


class MonitoringHeartbeatAlertTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            username="parent@example.com",
            email="parent@example.com",
            password="passw0rd123",
        )
        self.family = Family.for_user(self.user)
        self.device = Device.objects.create(
            family=self.family,
            name="Child phone",
            monitoring_enabled=True,
        )
        self.client.force_authenticate(self.user)

    @override_settings(MONITORING_HEARTBEAT_TIMEOUT_SECONDS=180)
    def test_stale_heartbeat_creates_one_monitoring_stopped_alert(self):
        self.device.last_seen_at = timezone.now() - timedelta(minutes=5)
        self.device.save(update_fields=["last_seen_at"])

        first = self.client.get("/api/alerts/")
        second = self.client.get("/api/alerts/")

        self.assertEqual(first.status_code, status.HTTP_200_OK)
        self.assertEqual(first.data["count"], 1)
        self.assertEqual(second.data["count"], 1)
        alert = first.data["results"][0]
        self.assertEqual(alert["category"], ModerationEvent.Category.OTHER)
        self.assertEqual(alert["risk_level"], ModerationEvent.RiskLevel.HIGH)
        self.assertEqual(alert["details"]["kind"], MONITORING_STOPPED_KIND)
        self.assertFalse(ModerationEvent.objects.filter(warning_shown=True).exists())

    @override_settings(MONITORING_HEARTBEAT_TIMEOUT_SECONDS=180)
    def test_recent_heartbeat_does_not_create_an_alert(self):
        self.device.last_seen_at = timezone.now() - timedelta(seconds=30)
        self.device.save(update_fields=["last_seen_at"])

        response = self.client.get("/api/alerts/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["count"], 0)

    @override_settings(MONITORING_HEARTBEAT_TIMEOUT_SECONDS=180)
    def test_stale_other_family_device_is_not_derived_by_parent_check(self):
        other = User.objects.create_user(
            username="other@example.com",
            email="other@example.com",
            password="passw0rd123",
        )
        other_device = Device.objects.create(
            family=Family.for_user(other),
            name="Other phone",
            monitoring_enabled=True,
            last_seen_at=timezone.now() - timedelta(minutes=5),
        )

        response = self.client.get("/api/alerts/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["count"], 0)
        self.assertFalse(
            ModerationEvent.objects.filter(device=other_device).exists()
        )

    @override_settings(MONITORING_HEARTBEAT_TIMEOUT_SECONDS=180)
    def test_paused_device_does_not_create_an_alert(self):
        self.device.monitoring_enabled = False
        self.device.last_seen_at = timezone.now() - timedelta(minutes=5)
        self.device.save(update_fields=["monitoring_enabled", "last_seen_at"])

        response = self.client.get("/api/alerts/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["count"], 0)
