from rest_framework import generics, status
from rest_framework.response import Response

from accounts.access import family_for
from devices.authentication import DeviceCredentialAuthentication
from devices.models import Device
from moderation.models import ModerationEvent
from moderation.permissions import CanReadOrIngestEvents
from moderation.serializers import ModerationEventSerializer


class EventListCreateView(generics.ListCreateAPIView):
    """List a family's events, or ingest one from a paired device."""

    queryset = ModerationEvent.objects.all()
    serializer_class = ModerationEventSerializer
    permission_classes = [CanReadOrIngestEvents]

    def get_queryset(self):
        queryset = ModerationEvent.objects.for_family(
            family_for(self.request.user)
        )

        device = self.request.query_params.get("device")
        if device:
            queryset = queryset.filter(device_id=device)

        category = self.request.query_params.get("category")
        if category:
            queryset = queryset.filter(category=category)

        risk_level = self.request.query_params.get("risk_level")
        if risk_level:
            queryset = queryset.filter(risk_level=risk_level)

        return queryset

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        # A child device authenticates with a device credential; a parent uses
        # a JWT. Both paths need to know the family the event belongs to.
        device = getattr(request, "auth", None)
        if isinstance(device, Device):
            serializer.context["device"] = device
        else:
            serializer.context["family"] = family_for(request.user)

        serializer.save()
        if isinstance(device, Device):
            device.mark_seen()

        was_created = getattr(serializer, "was_created", True)
        status_code = (
            status.HTTP_201_CREATED if was_created else status.HTTP_200_OK
        )
        return Response(serializer.data, status=status_code)
