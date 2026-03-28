"""add music pool entries"""

from alembic import op
import sqlalchemy as sa

# revision identifiers, used by Alembic.
revision = 'a2d3d5c2e72f'
down_revision = '20260316_0001'
branch_labels = None
depend_on = None


def upgrade() -> None:
    op.create_table(
        'music_pool_entries',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('prompt', sa.Text(), nullable=False),
        sa.Column('name', sa.String(length=128), nullable=True),
        sa.Column('scenario', sa.String(length=64), nullable=True),
        sa.Column('mood', sa.String(length=64), nullable=True),
        sa.Column('tags', sa.Text(), nullable=True),
        sa.Column('bpm', sa.Integer(), nullable=True),
        sa.Column('duration_seconds', sa.Integer(), nullable=True),
        sa.Column('stream_url', sa.Text(), nullable=False),
        sa.Column('score', sa.Float(), nullable=False, server_default='1.0'),
        sa.Column('created_at', sa.DateTime(), nullable=False, server_default=sa.func.now()),
    )
    op.create_index(op.f('ix_music_pool_entries_mood'), 'music_pool_entries', ['mood'])
    op.create_index(op.f('ix_music_pool_entries_scenario'), 'music_pool_entries', ['scenario'])


def downgrade() -> None:
    op.drop_table('music_pool_entries')
