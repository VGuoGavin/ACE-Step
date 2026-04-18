"""placeholder for legacy quality metrics revision

Revision ID: 20260405_quality_metrics
Revises: 20260328_pool_name
Create Date: 2026-04-05

This revision previously contained quality-evaluation schema work in another branch.
It is kept as a no-op anchor so existing databases stamped with this revision can
continue migrating forward.
"""

revision = "20260405_quality_metrics"
down_revision = "20260328_pool_name"
branch_labels = None
depends_on = None


def upgrade() -> None:
    pass


def downgrade() -> None:
    pass
