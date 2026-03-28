"""add pool entry name

Revision ID: 20260328_pool_name
Revises: a2d3d5c2e72f
Create Date: 2026-03-28
"""

from alembic import op
import sqlalchemy as sa

revision = '20260328_pool_name'
down_revision = 'a2d3d5c2e72f'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column('music_pool_entries', sa.Column('name', sa.String(length=128), nullable=True))


def downgrade() -> None:
    op.drop_column('music_pool_entries', 'name')
