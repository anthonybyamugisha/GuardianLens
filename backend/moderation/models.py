import uuid

from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models
from django.utils import timezone

from devices.models import Device


class ModerationEventQuerySet(models.QuerySet):
    """Events scoped to a device or the family that owns it."""

    def for_device(self, device):
        return self.filter(device=device)

    def for_family(self, family):
        if family is None:
            return self.none()
        # When an event belongs to a device, the device's family is the source
        # of truth. A mismatched legacy ``family`` value must not leak the
        # event to another family. Device-less events use their own family.
        return self.filter(
            models.Q(device__family=family)
            | models.Q(device__isnull=True, family=family)
        )

    def high_risk(self):
        return self.filter(risk_level=ModerationEvent.RiskLevel.HIGH)


class ModerationEvent(models.Model):
    """Minimal metadata for one moderation decision on a device."""

    class Category(models.TextChoices):
        SEXUAL = "sexual", "Sexual"
        VIOLENCE = "violence", "Violence"
        TEXT = "text", "Embedded text"
        OTHER = "other", "Other"

    class RiskLevel(models.TextChoices):
        LOW = "low", "Low"
        MEDIUM = "medium", "Medium"
        HIGH = "high", "High"

    class DecisionReason(models.TextChoices):
        VISUAL = "visual", "Visual threshold"
        TEXT = "text", "Text filter"
        COMBINED = "combined", "Visual and text"
        MANUAL = "manual", "Manual"

    event_id = models.UUIDField(default=uuid.uuid4, unique=True)
    family = models.ForeignKey(
        "accounts.Family",
        on_delete=models.CASCADE,
        related_name="events",
        null=True,
        blank=True,
    )
    device = models.ForeignKey(
        Device,
        on_delete=models.CASCADE,
        related_name="events",
        null=True,
        blank=True,
    )
    occurred_at = models.DateTimeField(default=timezone.now)
    category = models.CharField(max_length=20, choices=Category.choices)
    risk_level = models.CharField(max_length=20, choices=RiskLevel.choices)
    probability = models.FloatField(
        null=True,
        blank=True,
        validators=[MinValueValidator(0.0), MaxValueValidator(1.0)],
    )
    threshold = models.FloatField(
        null=True,
        blank=True,
        validators=[MinValueValidator(0.0), MaxValueValidator(1.0)],
    )
    decision_reason = models.CharField(
        max_length=20,
        choices=DecisionReason.choices,
    )
    warning_shown = models.BooleanField(default=True)
    details = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    objects = ModerationEventQuerySet.as_manager()

    class Meta:
        ordering = ["-occurred_at", "-id"]
        indexes = [
            models.Index(fields=["device", "occurred_at"]),
        ]

    def __str__(self):
        return f"{self.category} event for {self.device_id}"
