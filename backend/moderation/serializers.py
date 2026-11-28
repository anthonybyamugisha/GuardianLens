from rest_framework import serializers

from alerts.models import Alert
from moderation.models import ModerationEvent


class ModerationEventSerializer(serializers.ModelSerializer):
    device_name = serializers.SerializerMethodField()
    alert_id = serializers.SerializerMethodField()
    alert_status = serializers.SerializerMethodField()

    class Meta:
        model = ModerationEvent
        fields = [
            "event_id",
            "device",
            "device_name",
            "occurred_at",
            "category",
            "risk_level",
            "probability",
            "threshold",
            "decision_reason",
            "warning_shown",
            "details",
            "alert_id",
            "alert_status",
            "created_at",
        ]
        read_only_fields = ["device", "created_at"]

    def get_device_name(self, obj):
        return obj.device.name if obj.device_id else None

    def get_alert_id(self, obj):
        alert = getattr(obj, "alert", None)
        return alert.id if alert else None

    def get_alert_status(self, obj):
        alert = getattr(obj, "alert", None)
        return alert.status if alert else None

    def create(self, validated_data):
        device = self.context.get("device")
        family = device.family if device is not None else self.context.get("family")
        event_id = validated_data.get("event_id")

        if event_id is not None:
            existing = ModerationEvent.objects.filter(event_id=event_id).first()
            if existing is not None:
                if device is not None and existing.device_id != device.pk:
                    raise serializers.ValidationError(
                        {"event_id": "This event id belongs to another device."}
                    )
                if device is None and existing.family_id != getattr(
                    family, "pk", None
                ):
                    raise serializers.ValidationError(
                        {"event_id": "This event id belongs to another family."}
                    )
                self.was_created = False
                return existing

        event = ModerationEvent.objects.create(
            device=device,
            family=family,
            **validated_data,
        )
        Alert.objects.get_or_create(event=event)
        self.was_created = True
        return event
