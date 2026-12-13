"""chat_usage_global: the day's server-wide chat count, owned by no account (SECURITY_AUDIT_2 L15).

The global cap used to be SUM(chat_usage.count), and deleting an account deletes its chat_usage rows, so delete and
sign up again lowered the day's total. This row is never touched by account deletion; the purge keeps today and
yesterday like the other counters.

Revision ID: 0005
Revises: 0004
"""
import sqlalchemy as sa

from alembic import op

revision = '0005'
down_revision = '0004'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        'chat_usage_global',
        sa.Column('day', sa.String(), nullable=False),
        sa.Column('count', sa.Integer(), nullable=False, server_default='0'),
        sa.PrimaryKeyConstraint('day'),
    )


def downgrade() -> None:
    op.drop_table('chat_usage_global')
