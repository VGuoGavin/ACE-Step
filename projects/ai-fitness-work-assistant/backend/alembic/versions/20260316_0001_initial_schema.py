"""initial schema with optional postgis extras

Revision ID: 20260316_0001
Revises:
Create Date: 2026-03-16
"""

from alembic import op
import sqlalchemy as sa


revision = "20260316_0001"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "users",
        sa.Column("id", sa.String(length=36), primary_key=True),
        sa.Column("email", sa.String(length=255), nullable=False, unique=True),
        sa.Column("password_hash", sa.String(length=255), nullable=False),
        sa.Column("display_name", sa.String(length=120), nullable=True),
    )
    op.create_index("ix_users_email", "users", ["email"], unique=True)

    op.create_table(
        "activities",
        sa.Column("id", sa.String(length=36), primary_key=True),
        sa.Column("user_id", sa.String(length=36), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("activity_type", sa.String(length=20), nullable=False),
        sa.Column("started_at", sa.DateTime(), nullable=False),
        sa.Column("ended_at", sa.DateTime(), nullable=True),
        sa.Column("duration_seconds", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("distance_km", sa.Float(), nullable=False, server_default="0"),
        sa.Column("summary", sa.Text(), nullable=True),
        sa.Column("latitude", sa.Float(), nullable=True),
        sa.Column("longitude", sa.Float(), nullable=True),
    )
    op.create_index("ix_activities_user_id", "activities", ["user_id"])
    op.create_index("ix_activities_activity_type", "activities", ["activity_type"])
    op.create_index("ix_activities_started_at", "activities", ["started_at"])

    op.create_table(
        "music_tasks",
        sa.Column("id", sa.String(length=36), primary_key=True),
        sa.Column("user_id", sa.String(length=36), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("status", sa.String(length=20), nullable=False, server_default="queued"),
        sa.Column("prompt", sa.Text(), nullable=False),
        sa.Column("provider", sa.String(length=32), nullable=False, server_default="mock"),
        sa.Column("stream_url", sa.Text(), nullable=True),
        sa.Column("error_message", sa.Text(), nullable=True),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.Column("completed_at", sa.DateTime(), nullable=True),
    )
    op.create_index("ix_music_tasks_user_id", "music_tasks", ["user_id"])
    op.create_index("ix_music_tasks_status", "music_tasks", ["status"])
    op.create_index("ix_music_tasks_created_at", "music_tasks", ["created_at"])

    bind = op.get_bind()
    bind.execute(
        sa.text(
            """
            DO $$
            BEGIN
                BEGIN
                    CREATE EXTENSION IF NOT EXISTS postgis;
                EXCEPTION WHEN OTHERS THEN
                    RAISE NOTICE 'postgis extension unavailable; continuing with plain postgres';
                END;

                IF EXISTS (SELECT 1 FROM pg_extension WHERE extname='postgis') THEN
                    ALTER TABLE activities
                    ADD COLUMN IF NOT EXISTS route_geog geography(LineString, 4326);
                END IF;
            END
            $$;
            """
        )
    )


def downgrade() -> None:
    op.drop_index("ix_music_tasks_created_at", table_name="music_tasks")
    op.drop_index("ix_music_tasks_status", table_name="music_tasks")
    op.drop_index("ix_music_tasks_user_id", table_name="music_tasks")
    op.drop_table("music_tasks")

    op.drop_index("ix_activities_started_at", table_name="activities")
    op.drop_index("ix_activities_activity_type", table_name="activities")
    op.drop_index("ix_activities_user_id", table_name="activities")
    op.drop_table("activities")

    op.drop_index("ix_users_email", table_name="users")
    op.drop_table("users")
