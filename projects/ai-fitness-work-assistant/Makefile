SHELL := /bin/bash

.PHONY: setup up down migrate backend-test lint run-api run-worker smoke

setup:
	cd backend && python3 -m venv .venv && source .venv/bin/activate && pip install -r requirements.txt && pip install -e .[dev] || true

up:
	docker compose up -d --build

down:
	docker compose down

migrate:
	cd backend && alembic upgrade head

backend-test:
	cd backend && pytest -q

lint:
	cd backend && ruff check app tests

run-api:
	cd backend && uvicorn app.main:app --reload --port 8000

run-worker:
	cd backend && celery -A app.services.music.celery_app worker --loglevel=info

smoke:
	bash backend/scripts/smoke_test.sh
