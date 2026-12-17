from django.contrib import admin
from django.http import JsonResponse
from django.urls import include, path


def health(request):
    return JsonResponse({"status": "ok"})


urlpatterns = [
    path("admin/", admin.site.urls),
    path("api/health/", health, name="health"),
    path("api/", include("accounts.urls")),
    path("api/", include("child_profiles.urls")),
    path("api/", include("devices.urls")),
    path("api/", include("pairing.urls")),
    path("api/", include("monitoring.urls")),
    path("api/", include("moderation.urls")),
    path("api/", include("alerts.urls")),
]
