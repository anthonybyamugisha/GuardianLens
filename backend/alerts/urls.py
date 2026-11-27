from django.urls import path

from alerts.views import AlertDetailView, AlertListView

urlpatterns = [
    path("alerts/", AlertListView.as_view(), name="alert-list"),
    path(
        "alerts/<int:pk>/",
        AlertDetailView.as_view(),
        name="alert-detail",
    ),
]
