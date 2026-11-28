"""Send the email digests parents opted into.

The command is deliberately dependency-free: schedule it with cron or Windows
Task Scheduler (for example ``python manage.py send_email_summaries --frequency
daily`` every morning and ``--frequency weekly`` every Monday). The Django test
runner swaps in the in-memory email backend, so tests can inspect ``mail.outbox``.
"""

from collections import Counter
from datetime import timedelta

from django.conf import settings
from django.core.mail import send_mail
from django.core.management.base import BaseCommand
from django.utils import timezone

from accounts.models import Family, User
from alerts.models import Alert
from moderation.models import ModerationEvent

WINDOWS = {
    User.EmailSummaryFrequency.DAILY: timedelta(days=1),
    User.EmailSummaryFrequency.WEEKLY: timedelta(days=7),
}


class Command(BaseCommand):
    help = "Email activity summaries to parents with email summaries enabled."

    def add_arguments(self, parser):
        parser.add_argument(
            "--frequency",
            choices=[choice.value for choice in User.EmailSummaryFrequency],
            help="Only send summaries for this frequency (default: each user's setting).",
        )
        parser.add_argument(
            "--user-id",
            type=int,
            help="Only send a summary for this parent.",
        )
        parser.add_argument(
            "--dry-run",
            action="store_true",
            help="Report recipients without sending email.",
        )

    def handle(self, *args, **options):
        now = timezone.now()
        users = User.objects.filter(email_summary_enabled=True).exclude(email="")
        if options["user_id"]:
            users = users.filter(pk=options["user_id"])
        if options["frequency"]:
            users = users.filter(email_summary_frequency=options["frequency"])

        sent = 0
        for user in users:
            frequency = user.email_summary_frequency
            if frequency not in WINDOWS:
                frequency = User.EmailSummaryFrequency.DAILY
            since = now - WINDOWS[frequency]
            family = Family.objects.filter(owner=user).first()
            if family is None:
                continue

            events = list(
                ModerationEvent.objects.for_family(family)
                .filter(occurred_at__gte=since)
                .select_related("device")
            )
            if not events:
                # An empty digest is noise; skip it.
                continue

            unresolved = (
                Alert.objects.for_family(family)
                .filter(created_at__gte=since, status=Alert.Status.PENDING)
                .count()
            )
            subject = f"Your GuardianLens {frequency} summary"
            message = self._message(frequency, events, unresolved)

            if not options["dry_run"]:
                send_mail(
                    subject=subject,
                    message=message,
                    from_email=settings.DEFAULT_FROM_EMAIL,
                    recipient_list=[user.email],
                    fail_silently=True,
                )
            sent += 1
            self.stdout.write(
                f"{'Would send' if options['dry_run'] else 'Sent'} {frequency} "
                f"summary to {user.email} ({len(events)} events)"
            )

        self.stdout.write(self.style.SUCCESS(f"Summaries processed: {sent}"))

    @staticmethod
    def _message(frequency, events, unresolved):
        severities = Counter(event.risk_level for event in events)
        categories = Counter(event.category for event in events)
        devices = sorted(
            {
                event.device.name
                for event in events
                if event.device_id and event.device.name
            }
        )

        lines = [
            f"Here is what GuardianLens recorded over the last {frequency}:",
            "",
            f"Events checked: {len(events)}",
            f"High-risk events: {severities.get('high', 0)}",
            f"Alerts still needing attention: {unresolved}",
        ]
        if categories:
            lines.append("")
            lines.append("By category:")
            lines.extend(
                f"  - {category}: {count}"
                for category, count in sorted(categories.items())
            )
        if devices:
            lines.append("")
            lines.append("Devices with activity: " + ", ".join(devices))
        lines.extend(
            [
                "",
                "Open the GuardianLens parent app to review alerts and adjust "
                "your notification preferences.",
            ]
        )
        return "\n".join(lines)
