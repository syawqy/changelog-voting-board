# frozen_string_literal: true

# Stubbed-out GitHub API for the whole suite: no test ever hits the network
# unless it is tagged :live and run with LIVE=1 (see `make test-live`).
require "webmock/rspec"

WebMock.disable_net_connect!(allow_localhost: true)
