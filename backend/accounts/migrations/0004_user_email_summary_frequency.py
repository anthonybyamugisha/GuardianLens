from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('accounts', '0003_user_email_summary_enabled_and_more'),
    ]

    operations = [
        migrations.AddField(
            model_name='user',
            name='email_summary_frequency',
            field=models.CharField(
                choices=[('daily', 'Daily'), ('weekly', 'Weekly')],
                default='daily',
                max_length=10,
            ),
        ),
    ]
