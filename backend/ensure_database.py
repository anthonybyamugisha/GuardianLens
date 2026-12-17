"""Create the application database on RDS if it does not exist yet.

Run during Elastic Beanstalk deploys before ``manage.py migrate``. It connects
to the default ``postgres`` maintenance database using the same credentials
and SSL settings as ``DATABASE_URL``, then creates the target database when
it is missing. Safe to run on every deploy.
"""

import os
from urllib.parse import urlsplit, urlunsplit

import psycopg
from psycopg import sql


def main() -> None:
    database_url = os.environ["DATABASE_URL"]
    parts = urlsplit(database_url)
    database_name = parts.path.lstrip("/") or "postgres"
    admin_url = urlunsplit(
        (parts.scheme, parts.netloc, "/postgres", parts.query, parts.fragment)
    )

    with psycopg.connect(admin_url, autocommit=True) as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                "SELECT 1 FROM pg_database WHERE datname = %s",
                (database_name,),
            )
            if cursor.fetchone() is not None:
                print(f"Database {database_name!r} already exists")
                return

            cursor.execute(
                sql.SQL("CREATE DATABASE {}").format(sql.Identifier(database_name))
            )
            print(f"Created database {database_name!r}")


if __name__ == "__main__":
    main()
