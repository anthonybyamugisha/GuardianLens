from rest_framework import serializers

from alerts.models import Alert


class AlertSerializer(serializers.ModelSerializer):
    """Parent-facing alert with the event metadata the UI needs."""

    event_uuid = serializers.UUIDField(source="event.event_id", read_only=True)
    device_name = serializers.SerializerMethodField()
    category = serializers.CharField(source="event.category", read_only=True)
    risk_level = serializers.CharField(source="event.risk_level", read_only=True)
    decision_reason = serializers.CharField(
        source="event.decision_reason", read_only=True
    )
    occurred_at = serializers.DateTimeField(source="event.occurred_at", read_only=True)
    details = serializers.JSONField(source="event.details", read_only=True)

    class Meta:
        model = Alert
        fields = [
            "id",
            "event",
            "event_uuid",
            "device_name",
            "category",
            "risk_level",
            "decision_reason",
            "occurred_at",
            "details",
            "status",
            "channel",
            "sent_at",
            "failure_reason",
            "created_at",
        ]
        read_only_fields = [
            "id",
            "event",
            "event_uuid",
            "device_name",
            "category",
            "risk_level",
            "decision_reason",
            "occurred_at",
            "details",
            "channel",
            "sent_at",
            "failure_reason",
            "created_at",
        ]

    def get_device_name(self, obj):
        return obj.event.device.name if obj.event.device_id else None

    def validate_status(self, value):
        if value != Alert.Status.RESOLVED:
            raise serializers.ValidationError(
                "Only 'resolved' can be set by a parent."
            )
        return value
