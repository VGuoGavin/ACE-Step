"""widen music task request fingerprint length

Revision ID: 20260415_music_task_fingerprint
Revises: 20260415_music_pool_quality
Create Date: 2026-04-15
"""

from alembic import op
import sqlalchemy as sa


revision = "20260415_music_task_fingerprint"
down_revision = "20260415_music_pool_quality"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.alter_column(
        "music_tasks",
        "request_fingerprint",
        existing_type=sa.String(length=64),
        type_=sa.String(length=128),
        existing_nullable=True,
    )


def downgrade() -> None:
    op.alter_column(
        "music_tasks",
        "request_fingerprint",
        existing_type=sa.String(length=128),
        type_=sa.String(length=64),
        existing_nullable=True,
    )
