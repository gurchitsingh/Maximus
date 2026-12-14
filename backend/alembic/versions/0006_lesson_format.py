"""Lesson format v2 (docs/LESSON_FORMAT.md, D62): titles.lesson_format, lessons.pages, quiz_questions.quiz_set/page/quote.

All additive. Existing rows read as v1: lesson_format 1, pages NULL (served as []), quiz fields NULL.

Revision ID: 0006
Revises: 0005
"""
import sqlalchemy as sa

from alembic import op
from app.db import JSONType

revision = '0006'
down_revision = '0005'
branch_labels = None
depends_on = None


def upgrade() -> None:
    with op.batch_alter_table('titles') as batch:
        batch.add_column(sa.Column('lesson_format', sa.Integer(), nullable=False, server_default='1'))
    with op.batch_alter_table('lessons') as batch:
        batch.add_column(sa.Column('pages', JSONType, nullable=True))
    with op.batch_alter_table('quiz_questions') as batch:
        batch.add_column(sa.Column('quiz_set', sa.String(), nullable=True))
        batch.add_column(sa.Column('page', sa.Integer(), nullable=True))
        batch.add_column(sa.Column('quote', sa.String(), nullable=True))


def downgrade() -> None:
    with op.batch_alter_table('quiz_questions') as batch:
        batch.drop_column('quote')
        batch.drop_column('page')
        batch.drop_column('quiz_set')
    with op.batch_alter_table('lessons') as batch:
        batch.drop_column('pages')
    with op.batch_alter_table('titles') as batch:
        batch.drop_column('lesson_format')
