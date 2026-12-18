"""Tests for moderation event ingestion and filtering."""

import uuid

from rest_framework import status
from rest_framework.test import APITestCase

from accounts.models import Family, User
from alerts.models import Alert
from devices.models import Device
from moderation.models import ModerationEvent
from moderation.serializers import ModerationEventSerializer


class ModerationEventAPITests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            username="parent@example.com",
            email="parent@example.com",
            password="passw0rd123",
        )
        self.family = Family.for_user(self.user)
        self.device = Device.objects.create(family=self.family, name="Child phone")
        self.client.force_authenticate(self.user)

    def test_parent_can_list_events(self):
        response = self.client.get("/api/events/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)

    def test_parent_can_ingest_an_event(self):
        response = self.client.post(
            "/api/events/",
            {
                "category": "sexual",
                "risk_level": "high",
                "probability": 0.95,
                "threshold": 0.8,
                "decision_reason": "visual",
                "warning_shown": True,
                "details": {"notifications": 10},
            },
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(ModerationEvent.objects.count(), 1)

    def test_child_device_can_ingest_events(self):
        secret = self.device.issue_credential()
        self.device.mark_paired()
        self.client.force_authenticate(None)
        self.client.credentials(
            HTTP_AUTHORIZATION=f"Device {self.device.pk}.{secret}"
        )

        response = self.client.post(
            "/api/events/",
            {
                "category": "text",
                "risk_level": "medium",
                "probability": 0.7,
                "decision_reason": "text",
                "warning_shown": True,
            },
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        event = ModerationEvent.objects.get()
        self.assertEqual(event.device_id, self.device.pk)
        self.assertEqual(event.family_id, self.family.pk)
        self.assertEqual(response.data["device_name"], self.device.name)

    def test_revoked_device_cannot_ingest_events(self):
        secret = self.device.issue_credential()
        self.device.mark_paired()
        self.device.revoke()
        self.client.force_authenticate(None)
        self.client.credentials(
            HTTP_AUTHORIZATION=f"Device {self.device.pk}.{secret}"
        )

        response = self.client.post(
            "/api/events/",
            {
                "category": "text",
                "risk_level": "medium",
                "decision_reason": "text",
            },
            format="json",
        )

        self.assertIn(
            response.status_code,
            (status.HTTP_401_UNAUTHORIZED, status.HTTP_403_FORBIDDEN),
        )
        self.assertEqual(ModerationEvent.objects.count(), 0)

    def test_event_auto_creates_alert(self):
        response = self.client.post(
            "/api/events/",
            {
                "category": "sexual",
                "risk_level": "high",
                "decision_reason": "visual",
            },
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(ModerationEvent.objects.count(), 1)
        self.assertEqual(Alert.objects.count(), 1)
        self.assertEqual(Alert.objects.first().status, "pending")

    def test_event_is_idempotent_on_event_id(self):
        event_id = str(uuid.uuid4())
        data = {
            "event_id": event_id,
            "category": "sexual",
            "risk_level": "high",
            "decision_reason": "visual",
        }

        self.client.post("/api/events/", data, format="json")
        self.client.post("/api/events/", data, format="json")

        self.assertEqual(ModerationEvent.objects.count(), 1)

    def test_event_id_from_another_family_is_rejected(self):
        other = User.objects.create_user(
            username="other2@example.com",
            email="other2@example.com",
            password="passw0rd123",
        )
        event_id = uuid.uuid4()
        ModerationEvent.objects.create(
            event_id=event_id,
            family=Family.for_user(other),
            category=ModerationEvent.Category.TEXT,
            risk_level=ModerationEvent.RiskLevel.LOW,
            decision_reason=ModerationEvent.DecisionReason.TEXT,
        )

        response = self.client.post(
            "/api/events/",
            {
                "event_id": str(event_id),
                "category": "text",
                "risk_level": "low",
                "decision_reason": "text",
            },
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(ModerationEvent.objects.count(), 1)

    def test_list_filters_by_category(self):
        # Create an event via parent
        self.client.post(
            "/api/events/",
            {
                "category": "sexual",
                "risk_level": "high",
                "decision_reason": "visual",
            },
            format="json",
        )

        response = self.client.get("/api/events/?category=sexual")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data["results"]), 1)
        self.assertEqual(response.data["results"][0]["category"], "sexual")

    def test_list_filters_by_risk_level(self):
        self.client.post(
            "/api/events/",
            {
                "category": "text",
                "risk_level": "high",
                "decision_reason": "text",
            },
            format="json",
        )

        response = self.client.get("/api/events/?risk_level=high")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data["results"]), 1)

    def test_parent_created_event_is_scoped_to_their_family(self):
        other = User.objects.create_user(
            username="other@example.com",
            email="other@example.com",
            password="passw0rd123",
        )
        ModerationEvent.objects.create(
            family=Family.for_user(other),
            category=ModerationEvent.Category.OTHER,
            risk_level=ModerationEvent.RiskLevel.LOW,
            decision_reason=ModerationEvent.DecisionReason.MANUAL,
        )

        response = self.client.get("/api/events/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["count"], 0)

    def test_event_with_mismatched_family_and_device_is_not_leaked(self):
        other = User.objects.create_user(
            username="other-device@example.com",
            email="other-device@example.com",
            password="passw0rd123",
        )
        other_device = Device.objects.create(
            family=Family.for_user(other), name="Other phone"
        )
        ModerationEvent.objects.create(
            device=other_device,
            family=self.family,
            category=ModerationEvent.Category.VIOLENCE,
            risk_level=ModerationEvent.RiskLevel.HIGH,
            decision_reason=ModerationEvent.DecisionReason.VISUAL,
        )

        response = self.client.get("/api/events/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["count"], 0)

    def test_parent_with_multiple_children_sees_all_their_events(self):
        second_device = Device.objects.create(
            family=self.family, name="Second child phone"
        )
        ModerationEvent.objects.create(
            device=self.device,
            category=ModerationEvent.Category.TEXT,
            risk_level=ModerationEvent.RiskLevel.LOW,
            decision_reason=ModerationEvent.DecisionReason.TEXT,
        )
        ModerationEvent.objects.create(
            device=second_device,
            category=ModerationEvent.Category.VIOLENCE,
            risk_level=ModerationEvent.RiskLevel.HIGH,
            decision_reason=ModerationEvent.DecisionReason.VISUAL,
        )

        response = self.client.get("/api/events/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["count"], 2)
        device_names = {
            item["device_name"] for item in response.data["results"]
        }
        self.assertEqual(device_names, {self.device.name, second_device.name})

    def test_event_response_includes_alert_metadata(self):
        response = self.client.post(
            "/api/events/",
            {
                "category": "sexual",
                "risk_level": "high",
                "decision_reason": "visual",
            },
            format="json",
        )

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertIsNotNone(response.data["alert_id"])
        self.assertEqual(response.data["alert_status"], "pending")
        self.assertIsNone(response.data["device_name"])


class ModerationFilteringTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            username="parent@example.com",
            email="parent@example.com",
            password="passw0rd123",
        )
        self.family = Family.for_user(self.user)
        self.device = Device.objects.create(family=self.family, name="Child phone")
        self.client.force_authenticate(self.user)

    def test_list_filter_by_category(self):
        ModerationEvent.objects.create(
            device=self.device,
            category=ModerationEvent.Category.TEXT,
            risk_level=ModerationEvent.RiskLevel.LOW,
            decision_reason=ModerationEvent.DecisionReason.VISUAL,
        )

        response = self.client.get("/api/events/?category=text")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data["results"]), 1)

    def test_list_filter_by_risk_level_high(self):
        ModerationEvent.objects.create(
            device=self.device,
            category=ModerationEvent.Category.VIOLENCE,
            risk_level=ModerationEvent.RiskLevel.HIGH,
            decision_reason=ModerationEvent.DecisionReason.TEXT,
        )

        response = self.client.get("/api/events/?risk_level=high")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data["results"]), 1)

    def test_list_no_filters_returns_all(self):
        ModerationEvent.objects.create(
            device=self.device,
            category=ModerationEvent.Category.SEXUAL,
            risk_level=ModerationEvent.RiskLevel.MEDIUM,
            decision_reason=ModerationEvent.DecisionReason.COMBINED,
        )

        response = self.client.get("/api/events/")

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertGreaterEqual(len(response.data["results"]), 1)
