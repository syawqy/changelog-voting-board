# frozen_string_literal: true

require "rails_helper"

# The only tests that talk to the real GitHub API. Skipped unless LIVE=1
# (`make test-live`), so the default suite stays deterministic.
RSpec.describe "GitHub Releases API (live)", :live do
  before do
    skip("live integration test — run with LIVE=1 (make test-live)") unless ENV["LIVE"] == "1"
    WebMock.allow_net_connect!
  end

  after do
    WebMock.disable_net_connect!(allow_localhost: true)
  end

  it "syncs the real rails/rails repository" do
    project = Project.create!(full_name: "rails/rails")

    result = GithubReleaseSyncService.new(project).call

    expect(result.status).to eq(:synced)
    expect(project.releases.count).to be > 50
    expect(project.releases.newest_first.first.tag).to be_present
  end

  it "gets HTTP 304 on the second fetch (ETag caching works against the real API)" do
    project = Project.create!(full_name: "rails/rails")

    GithubReleaseSyncService.new(project).call
    result = GithubReleaseSyncService.new(project).call

    expect(result.status).to eq(:unchanged)
  end
end
