from rest_framework import permissions

from devices.models import Device


class CanReadOrIngestEvents(permissions.BasePermission):
    """Parents may read events; paired devices may submit them."""

    message = "A parent login or paired device credential is required."

    def has_permission(self, request, view):
        if request.method == "POST":
            # Accept paired device credentials
            device = request.auth
            if isinstance(device, Device) and device.is_paired:
                return True
            # Also accept authenticated parents
            return bool(request.user and request.user.is_authenticated)
        # GET/other methods: parent auth only
        return bool(request.user and request.user.is_authenticated)
