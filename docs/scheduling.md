# Scheduling email summaries

GuardianLens does not bundle a task queue. The digest command is a plain Django
management command so it can be scheduled with whatever the host already has.

From the `backend/` directory (with the virtual environment active):

```powershell
python manage.py send_email_summaries --frequency daily
python manage.py send_email_summaries --frequency weekly
python manage.py send_email_summaries --frequency daily --dry-run
```

`--frequency` limits the run to parents who chose that cadence. Omit it to send
each opted-in parent their own cadence. `--user-id` limits the run to one parent
(useful for testing). `--dry-run` prints recipients without sending email.

## Linux / macOS cron

```cron
0 8 * * * cd /path/to/GuardianLens/backend && /path/to/venv/bin/python manage.py send_email_summaries --frequency daily
0 9 * * 1 cd /path/to/GuardianLens/backend && /path/to/venv/bin/python manage.py send_email_summaries --frequency weekly
```

## Windows Task Scheduler

Create two "Daily" tasks with the action:

- Program: `D:\PROJECTS\GuardianLens\venv\Scripts\python.exe`
- Arguments: `manage.py send_email_summaries --frequency daily`
- Start in: `D:\PROJECTS\GuardianLens\backend`

Run the weekly task with `--frequency weekly` and set it to recur weekly.

## Email delivery

Development uses Django's console backend, so messages appear in the server
terminal. For deployment set `EMAIL_BACKEND` to an SMTP backend and configure
`DEFAULT_FROM_EMAIL` in the environment, for example:

```powershell
$env:EMAIL_BACKEND = "django.core.mail.backends.smtp.EmailBackend"
$env:DEFAULT_FROM_EMAIL = "GuardianLens <noreply@your-domain.com>"
```

The same settings also control the password-reset email.
