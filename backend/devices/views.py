from django.shortcuts import get_object_or_404
from rest_framework import generics, permissions, status
from rest_framework.response import Response

from accounts.access import FamilyScopedQuerysetMixin
from devices.authentication import DeviceCredentialAuthentication
from devices.models import Device
from devices.permissions import IsPairedDevice
from devices.serializers import DeviceSerializer


class DeviceListView(FamilyScopedQuerysetMixin, generics.ListAPIView):
    """List the devices that belong to the requesting parent's family."""

    queryset = Device.objects.all()
    serializer_class = DeviceSerializer
    permission_classes = [permissions.IsAuthenticated]


class DeviceDetailView(FamilyScopedQuerysetMixin, generics.RetrieveAPIView):
    """Show one device in the requesting parent's family."""

    queryset = Device.objects.all()
    serializer_class = DeviceSerializer
    permission_classes = [permissions.IsAuthenticated]


class DeviceRevokeView(FamilyScopedQuerysetMixin, generics.GenericAPIView):
    """Revoke a paired device and clear its credential."""

    queryset = Device.objects.all()
    serializer_class = DeviceSerializer
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, *args, **kwargs):
        device = get_object_or_404(self.get_queryset(), pk=kwargs["pk"])
        device.revoke()
        return Response(
            self.get_serializer(device).data,
            status=status.HTTP_200_OK,
        )


class ChildDeviceProfileView(generics.RetrieveAPIView):
    """Return the paired device's own profile to the child app."""

    authentication_classes = [DeviceCredentialAuthentication]
    permission_classes = [IsPairedDevice]
    serializer_class = DeviceSerializer

    def get_object(self):
        return self.request.auth


class DeviceMonitoringToggleView(FamilyScopedQuerysetMixin, generics.GenericAPIView):
    """Pause or resume monitoring for every active device in a family."""

    queryset = Device.objects.all()
    serializer_class = DeviceSerializer
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, *args, **kwargs):
        enabled = request.data.get("enabled")
        if not isinstance(enabled, bool):
            return Response(
                {"enabled": "A true or false value is required."},
                status=status.HTTP_400_BAD_REQUEST,
            )
        devices = list(self.get_queryset().active())
        for device in devices:
            device.monitoring_enabled = enabled
            device.save(update_fields=["monitoring_enabled", "updated_at"])
        return Response(
            {"enabled": enabled, "devices": self.get_serializer(devices, many=True).data},
            status=status.HTTP_200_OK,
        )
