"""Derived parent alerts that are not tied to one visual moderation event."""

import uuid
from datetime import timedelta

from django.conf import settings
from django.utils import timezone

from devices.models import Device
from moderation.models import ModerationEvent

# Stable namespace so repeated alert checks cannot create duplicate UUIDs.
ALERT_NAMESPACE = uuid.UUID("4b7a0a3e-3c67-4b45-9c2e-6a2e3f0d1b55")
MONITORING_STOPPED_KIND = "monitoring_stopped"


def _timeout() -> timedelta:
    return timedelta(
        seconds=getattr(settings, "MONITORING_HEARTBEAT_TIMEOUT_SECONDS", 180)
    )


def _event_id(device: Device, last_seen_at) -> uuid.UUID:
    """Derive one stable event id for each missed-heartbeat window."""
    return uuid.uuid5(
        ALERT_NAMESPACE,
        f"{device.installation_id}:{last_seen_at.isoformat()}",
    )


def sync_monitoring_stopped_alerts(now=None, family=None):
    """Create parent alerts for monitored devices whose heartbeats stopped.

    The check is intentionally performed when the parent loads alerts, so no
    background scheduler or celery worker is required for this small project.
    The stable UUID derived from the device and its last heartbeat makes the
    operation idempotent. Passing ``family`` limits both the work and the
    created records to the requesting parent's family.
    """
    from alerts.models import Alert

    current = now or timezone.now()
    window = _timeout()
    cutoff = current - window

    stale = (
        Device.objects.monitoring()
        .exclude(last_seen_at=None)
        .filter(last_seen_at__lt=cutoff)
        .select_related("family")
    )
    if family is not None:
        stale = stale.filter(family=family)

    created = []
    for device in stale:
        event_id = _event_id(device, device.last_seen_at)
        if ModerationEvent.objects.filter(event_id=event_id).exists():
            continue

        event = ModerationEvent.objects.create(
            event_id=event_id,
            device=device,
            family=device.family,
            occurred_at=current,
            category=ModerationEvent.Category.OTHER,
            risk_level=ModerationEvent.RiskLevel.HIGH,
            probability=1.0,
            threshold=1.0,
            decision_reason=ModerationEvent.DecisionReason.MANUAL,
            warning_shown=False,
            details={
                "kind": MONITORING_STOPPED_KIND,
                "last_seen_at": device.last_seen_at.isoformat(),
                "timeout_seconds": int(window.total_seconds()),
            },
        )
        Alert.objects.get_or_create(event=event)
        created.append(event)

    return created
