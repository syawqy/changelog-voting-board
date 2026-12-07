# frozen_string_literal: true

require "rails_helper"

RSpec.describe GithubReleaseSyncService do
  let(:project) { Project.create!(full_name: "acme/app") }
  let(:releases_url) { "https://api.github.com/repos/acme/app/releases?per_page=100" }

  def release(id:, tag:, name: nil, published_at: nil, body: nil)
    {
      "id" => id,
      "tag_name" => tag,
      "name" => name || tag,
      "published_at" => published_at,
      "html_url" => "https://github.com/acme/app/releases/tag/#{tag}",
      "body" => body
    }
  end

  def stub_releases(body:, code: "200", headers: {})
    stub_request(:get, releases_url).to_return(
      status: code,
      body: body.is_a?(String) ? body : body.to_json,
      headers: { "Content-Type" => "application/json" }.merge(headers)
    )
  end

  describe "a successful fetch (HTTP 200)" do
    it "stores the releases and the ETag" do
      stub_releases(
        body: [ release(id: 11, tag: "v1.0.0", body: "## Highlights\n- Faster boots") ],
        headers: { "ETag" => "W/\"etag-1\"" }
      )

      result = described_class.new(project).call

      expect(result.status).to eq(:synced)
      expect(result.message).to include("1 release")
      expect(project.reload.etag).to eq("W/\"etag-1\"")
      expect(project.last_synced_at).to be_present

      stored = project.releases.sole
      expect(stored.tag).to eq("v1.0.0")
      expect(stored.name).to eq("v1.0.0")
      expect(stored.body).to include("Faster boots")
      expect(stored.url).to eq("https://github.com/acme/app/releases/tag/v1.0.0")
    end

    it "truncates very long release bodies to a summary" do
      stub_releases(body: [ release(id: 1, tag: "v1.0.0", body: "x" * 5_000) ])

      described_class.new(project).call

      expect(project.releases.sole.body.length).to eq(described_class::BODY_LIMIT)
    end

    it "re-syncs by upserting on the GitHub release id and pruning stale rows" do
      stub_releases(
        body: [ release(id: 1, tag: "v1.0.0"), release(id: 2, tag: "v2.0.0") ],
        headers: { "ETag" => "W/\"a\"" }
      )
      described_class.new(project).call
      expect(project.releases.count).to eq(2)

      stub_releases(
        body: [ release(id: 2, tag: "v2.0.0", name: "v2.0.0 stable") ],
        headers: { "ETag" => "W/\"b\"" }
      )
      result = described_class.new(project).call

      expect(result.status).to eq(:synced)
      expect(project.releases.count).to eq(1)
      expect(project.releases.sole.name).to eq("v2.0.0 stable")
      expect(project.reload.etag).to eq("W/\"b\"")
    end
  end

  describe "ETag caching (HTTP 304)" do
    it "sends If-None-Match and skips parsing entirely" do
      project.update!(etag: "W/\"etag-1\"")
      stub_releases(body: "", code: "304")

      result = described_class.new(project).call

      expect(result.status).to eq(:unchanged)
      expect(project.releases).to be_empty
      expect(project.reload.last_synced_at).to be_present
      expect(a_request(:get, releases_url)
        .with(headers: { "If-None-Match" => "W/\"etag-1\"" })).to have_been_made
    end
  end

  describe "rate limiting" do
    it "records the backoff window from X-RateLimit-Reset on 403" do
      reset = 1.hour.from_now.to_i
      stub_releases(body: "[]", code: "403",
                    headers: { "X-RateLimit-Remaining" => "0", "X-RateLimit-Reset" => reset.to_s })

      result = described_class.new(project).call

      expect(result.status).to eq(:rate_limited)
      expect(project.reload.rate_limited_until).to be_within(5.seconds).of(Time.at(reset))
    end

    it "skips the HTTP call entirely while rate limited" do
      project.update!(rate_limited_until: 30.minutes.from_now)

      result = described_class.new(project).call

      expect(result.status).to eq(:rate_limited)
      expect(a_request(:get, releases_url)).not_to have_been_made
    end
  end

  describe "error paths" do
    it "marks a missing repository" do
      stub_releases(body: "{}", code: "404")

      result = described_class.new(project).call

      expect(result.status).to eq(:not_found)
      expect(project.reload.sync_error).to include("not found")
    end

    it "marks unexpected HTTP statuses" do
      stub_releases(body: "", code: "500")

      result = described_class.new(project).call

      expect(result.status).to eq(:error)
      expect(project.reload.sync_error).to include("500")
    end

    it "survives network failures" do
      stub_request(:get, releases_url).to_raise(Errno::ECONNREFUSED)

      result = described_class.new(project).call

      expect(result.status).to eq(:error)
      expect(project.reload.sync_error).to be_present
    end
  end
end
