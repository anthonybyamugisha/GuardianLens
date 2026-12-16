from rest_framework import generics, permissions

from accounts.access import family_for
from alerts.models import Alert
from alerts.serializers import AlertSerializer


class AlertListView(generics.ListAPIView):
    """List the alerts raised for the requesting parent's family."""

    queryset = Alert.objects.all()
    serializer_class = AlertSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        family = family_for(self.request.user)
        if family is None:
            return Alert.objects.none()

        queryset = Alert.objects.for_family(family).select_related(
            "event", "event__device"
        )

        status_filter = self.request.query_params.get("status")
        if status_filter:
            queryset = queryset.filter(status=status_filter)

        device = self.request.query_params.get("device")
        if device:
            queryset = queryset.filter(event__device_id=device)

        risk_level = self.request.query_params.get("risk_level")
        if risk_level:
            queryset = queryset.filter(event__risk_level=risk_level)

        return queryset


class AlertDetailView(generics.RetrieveUpdateAPIView):
    """Read one family alert, or mark it resolved from the parent app."""

    serializer_class = AlertSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        family = family_for(self.request.user)
        if family is None:
            return Alert.objects.none()
        return Alert.objects.for_family(family).select_related(
            "event", "event__device"
        )
