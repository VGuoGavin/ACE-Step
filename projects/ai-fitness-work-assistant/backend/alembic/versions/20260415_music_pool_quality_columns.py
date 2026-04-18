"""add quality evaluation columns to music_pool_entries

Revision ID: 20260415_music_pool_quality
Revises: 20260412_music_task_lifecycle
Create Date: 2026-04-15
"""

from alembic import op
import sqlalchemy as sa


revision = "20260415_music_pool_quality"
down_revision = "20260412_music_task_lifecycle"
branch_labels = None
depends_on = None


def _column_names(table_name: str) -> set[str]:
    inspector = sa.inspect(op.get_bind())
    return {col["name"] for col in inspector.get_columns(table_name)}


def upgrade() -> None:
    existing = _column_names("music_pool_entries")

    if "evaluation_passed" not in existing:
        op.add_column(
            "music_pool_entries",
            sa.Column("evaluation_passed", sa.Boolean(), nullable=False, server_default=sa.true()),
        )
        op.alter_column("music_pool_entries", "evaluation_passed", server_default=None)

    if "evaluation_report" not in existing:
        op.add_column("music_pool_entries", sa.Column("evaluation_report", sa.JSON(), nullable=True))

    if "clap_score" not in existing:
        op.add_column("music_pool_entries", sa.Column("clap_score", sa.Float(), nullable=True))

    if "pann_flags" not in existing:
        op.add_column("music_pool_entries", sa.Column("pann_flags", sa.JSON(), nullable=True))

    if "librosa_reasons" not in existing:
        op.add_column("music_pool_entries", sa.Column("librosa_reasons", sa.JSON(), nullable=True))


def downgrade() -> None:
    existing = _column_names("music_pool_entries")

    if "librosa_reasons" in existing:
        op.drop_column("music_pool_entries", "librosa_reasons")
    if "pann_flags" in existing:
        op.drop_column("music_pool_entries", "pann_flags")
    if "clap_score" in existing:
        op.drop_column("music_pool_entries", "clap_score")
    if "evaluation_report" in existing:
        op.drop_column("music_pool_entries", "evaluation_report")
    if "evaluation_passed" in existing:
        op.drop_column("music_pool_entries", "evaluation_passed")
