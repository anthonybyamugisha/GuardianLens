from django.urls import path

from devices.views import (
    ChildDeviceProfileView,
    DeviceDetailView,
    DeviceListView,
    DeviceMonitoringToggleView,
    DeviceRevokeView,
)

urlpatterns = [
    path(
        "device/profile/",
        ChildDeviceProfileView.as_view(),
        name="child-device-profile",
    ),
    path("devices/", DeviceListView.as_view(), name="device-list"),
    path(
        "devices/monitoring/",
        DeviceMonitoringToggleView.as_view(),
        name="device-monitoring-toggle",
    ),
    path("devices/<int:pk>/", DeviceDetailView.as_view(), name="device-detail"),
    path(
        "devices/<int:pk>/revoke/",
        DeviceRevokeView.as_view(),
        name="device-revoke",
    ),
]
