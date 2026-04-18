"""add music task lifecycle fields

Revision ID: 20260412_music_task_lifecycle
Revises: 20260328_pool_name
Create Date: 2026-04-12
"""

from alembic import op
import sqlalchemy as sa

revision = "20260412_music_task_lifecycle"
down_revision = "20260405_quality_metrics"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("music_tasks", sa.Column("request_fingerprint", sa.String(length=64), nullable=True))
    op.add_column("music_tasks", sa.Column("activity_id", sa.String(length=36), nullable=True))
    op.add_column("music_tasks", sa.Column("is_cancel_requested", sa.Boolean(), nullable=False, server_default=sa.false()))
    op.add_column("music_tasks", sa.Column("pool_entries_snapshot", sa.Text(), nullable=True))

    op.create_index("ix_music_tasks_request_fingerprint", "music_tasks", ["request_fingerprint"], unique=False)
    op.create_index("ix_music_tasks_activity_id", "music_tasks", ["activity_id"], unique=False)
    op.create_foreign_key(
        "fk_music_tasks_activity_id_activities",
        "music_tasks",
        "activities",
        ["activity_id"],
        ["id"],
        ondelete="SET NULL",
    )

    op.alter_column("music_tasks", "is_cancel_requested", server_default=None)


def downgrade() -> None:
    op.drop_constraint("fk_music_tasks_activity_id_activities", "music_tasks", type_="foreignkey")
    op.drop_index("ix_music_tasks_activity_id", table_name="music_tasks")
    op.drop_index("ix_music_tasks_request_fingerprint", table_name="music_tasks")
    op.drop_column("music_tasks", "pool_entries_snapshot")
    op.drop_column("music_tasks", "is_cancel_requested")
    op.drop_column("music_tasks", "activity_id")
    op.drop_column("music_tasks", "request_fingerprint")
