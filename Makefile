.PHONY: up down test check run test-live logs e2e

## Start the whole app with Docker — then open http://localhost:8822
up:
	docker compose up --build -d

## Stop the Docker app
down:
	docker compose down

## Full test suite (RSpec + WebMock; no network needed)
test:
	bundle exec rspec

## Style check (RuboCop, Rails Omakase config)
check:
	bundle exec rubocop

## Run the app straight on the host (no Docker)
run:
	bin/rails server -b 0.0.0.0 -p 8822

## Test suite plus the live GitHub API integration test
test-live:
	LIVE=1 bundle exec rspec

## Tail Docker logs
logs:
	docker compose logs -f app
## End-to-end flow against the deployed web app (public URL)
e2e:
	E2E_BASE_URL=$${E2E_BASE_URL:-https://changelog.syawqy.my.id} bundle exec rspec spec/e2e
