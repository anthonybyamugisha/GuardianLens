from django.core.exceptions import ValidationError
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models

from devices.models import Device

MIN_SAMPLE_INTERVAL = 5
MAX_SAMPLE_INTERVAL = 10
MAX_DAILY_MONITOR_MINUTES = 24 * 60
MIN_DAILY_MONITOR_MINUTES = 1

APP_CONTROL_FIELDS = ("start_minute", "end_minute", "daily_limit_minutes")


def _format_minute(minute):
    """Render a minute-of-day as a short, parent-friendly clock time."""
    hour, remainder = divmod(minute, 60)
    suffix = "AM" if hour < 12 else "PM"
    display_hour = hour % 12 or 12
    return f"{display_hour}:{remainder:02d} {suffix}"


def _format_duration(minutes):
    hours, remainder = divmod(minutes, 60)
    if hours and remainder:
        hour_label = "hour" if hours == 1 else "hours"
        minute_label = "minute" if remainder == 1 else "minutes"
        return f"{hours} {hour_label} {remainder} {minute_label}"
    if hours:
        return f"{hours} hour{'s' if hours != 1 else ''}"
    return f"{remainder} minute{'s' if remainder != 1 else ''}"


def _whole_number(value, field, package):
    """JSON numbers arrive as ints here; reject bools and fractions."""
    if isinstance(value, bool) or not isinstance(value, int):
        raise ValidationError(
            {
                "app_controls": (
                    f"{field} for {package} must be a whole number."
                )
            }
        )
    return value


class MonitoringRule(models.Model):
    """Parent-managed monitoring configuration for one device."""

    class Sensitivity(models.TextChoices):
        LOW = "low", "Low"
        STANDARD = "standard", "Standard"
        STRICT = "strict", "Strict"

    device = models.OneToOneField(
        Device,
        on_delete=models.CASCADE,
        related_name="monitoring_rule",
    )
    sensitivity = models.CharField(
        max_length=20,
        choices=Sensitivity.choices,
        default=Sensitivity.STANDARD,
    )
    sample_interval_seconds = models.PositiveSmallIntegerField(
        default=7,
        validators=[
            MinValueValidator(MIN_SAMPLE_INTERVAL),
            MaxValueValidator(MAX_SAMPLE_INTERVAL),
        ],
    )
    monitored_packages = models.JSONField(default=list, blank=True)
    app_controls = models.JSONField(default=dict, blank=True)
    version = models.PositiveIntegerField(default=1)
    acknowledged_version = models.PositiveIntegerField(default=0)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["device__name", "device_id"]

    def __str__(self):
        return f"Rule for {self.device}"

    def clean(self):
        super().clean()
        if not (
            MIN_SAMPLE_INTERVAL
            <= self.sample_interval_seconds
            <= MAX_SAMPLE_INTERVAL
        ):
            raise ValidationError(
                {
                    "sample_interval_seconds": (
                        "Sampling interval must be between "
                        f"{MIN_SAMPLE_INTERVAL} and {MAX_SAMPLE_INTERVAL} seconds."
                    )
                }
            )

        if not isinstance(self.monitored_packages, list):
            raise ValidationError(
                {"monitored_packages": "Monitored packages must be a list."}
            )

        cleaned = []
        for package in self.monitored_packages:
            if not isinstance(package, str):
                raise ValidationError(
                    {"monitored_packages": "Each package must be a string."}
                )
            package = package.strip()
            if package and package not in cleaned:
                cleaned.append(package)
        self.monitored_packages = cleaned
        self.app_controls = self._clean_app_controls()

    def _clean_app_controls(self):
        """Validate and drop controls that no longer match a monitored app."""
        controls = getattr(self, "app_controls", None) or {}
        if not isinstance(controls, dict):
            raise ValidationError(
                {"app_controls": "App controls must be an object."}
            )

        cleaned = {}
        for package, raw in controls.items():
            if not isinstance(package, str):
                raise ValidationError(
                    {"app_controls": "Every app control key must be a string."}
                )
            package = package.strip()
            # A parent can turn an app off without deleting its preferences.
            # Ignore the stale control instead of reviving the app.
            if package not in self.monitored_packages:
                continue
            if not isinstance(raw, dict):
                raise ValidationError(
                    {"app_controls": f"Controls for {package} must be an object."}
                )

            control = {}
            for field in APP_CONTROL_FIELDS:
                value = raw.get(field)
                if value is not None:
                    control[field] = _whole_number(value, field, package)

            start = control.get("start_minute")
            end = control.get("end_minute")
            if (start is None) != (end is None):
                raise ValidationError(
                    {
                        "app_controls": (
                            f"{package} needs both start_minute and end_minute."
                        )
                    }
                )
            if start is not None and not (
                0 <= start < end <= MAX_DAILY_MONITOR_MINUTES
            ):
                raise ValidationError(
                    {
                        "app_controls": (
                            f"{package} needs a window between 0 and "
                            f"{MAX_DAILY_MONITOR_MINUTES} minutes, "
                            "with start before end."
                        )
                    }
                )

            limit = control.get("daily_limit_minutes")
            if limit is not None and not (
                MIN_DAILY_MONITOR_MINUTES <= limit <= MAX_DAILY_MONITOR_MINUTES
            ):
                raise ValidationError(
                    {
                        "app_controls": (
                            f"{package} daily limit must be between "
                            f"{MIN_DAILY_MONITOR_MINUTES} and "
                            f"{MAX_DAILY_MONITOR_MINUTES} minutes."
                        )
                    }
                )

            if control:
                cleaned[package] = control
        return cleaned

    @property
    def control_explanations(self):
        """Plain-language summaries the parent and child apps can display."""
        explanations = []
        for package, control in sorted((self.app_controls or {}).items()):
            parts = []
            if control.get("start_minute") is not None:
                parts.append(
                    "checks this app from "
                    f"{_format_minute(control['start_minute'])} to "
                    f"{_format_minute(control['end_minute'])}"
                )
            if control.get("daily_limit_minutes") is not None:
                parts.append(
                    "pauses after "
                    f"{_format_duration(control['daily_limit_minutes'])} a day"
                )
            if parts:
                explanations.append(f"{package}: " + "; ".join(parts) + ".")
        return explanations

    @property
    def needs_acknowledgement(self):
        return self.acknowledged_version < self.version

    def bump_version(self):
        """Record a configuration change the child must acknowledge."""
        self.version += 1
        self.save(update_fields=["version", "updated_at"])
        return self.version

    def acknowledge(self, version=None):
        """Store the configuration version the child has applied."""
        target = self.version if version is None else min(version, self.version)
        if target <= self.acknowledged_version:
            return self.acknowledged_version
        self.acknowledged_version = target
        self.save(update_fields=["acknowledged_version", "updated_at"])
        return target
