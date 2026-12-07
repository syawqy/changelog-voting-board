# frozen_string_literal: true

require "net/http"
require "json"
require "uri"

# Pulls releases from the public GitHub REST API into the local database.
#
# Caching strategy: every project stores the ETag of its last successful
# fetch. Subsequent requests send If-None-Match; GitHub answers 304 Not
# Modified and we skip parsing entirely, which also saves the unauthenticated
# rate-limit budget (60 requests/hour per IP).
class GithubReleaseSyncService
  API_BASE = "https://api.github.com"
  PER_PAGE = 100
  BODY_LIMIT = 1_500

  SyncResult = Struct.new(:status, :message, keyword_init: true)

  def initialize(project)
    @project = project
  end

  def call
    return rate_limited_result if project.rate_limited?

    handle(fetch_releases)
  rescue StandardError => e
    project.update!(sync_error: e.message.to_s.truncate(255))
    SyncResult.new(status: :error, message: e.message.to_s.truncate(255))
  end

  # Public for the job spec / console.
  def fetch_releases
    uri = URI("#{API_BASE}/repos/#{project.full_name}/releases?per_page=#{PER_PAGE}")

    request = Net::HTTP::Get.new(uri)
    request["Accept"] = "application/vnd.github+json"
    request["User-Agent"] = "changelog-voting-board"
    request["If-None-Match"] = project.etag if project.etag.present?

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.open_timeout = 5
    http.read_timeout = 10
    http.request(request)
  end

  private

  attr_reader :project

  def handle(response)
    case response.code.to_i
    when 200 then store_releases(response)
    when 304 then mark_unchanged
    when 403, 429 then mark_rate_limited(response)
    when 404 then mark_not_found
    else mark_error(response)
    end
  end

  def store_releases(response)
    payload = JSON.parse(response.body)
    github_ids = payload.filter_map { |release| release["id"] }

    payload.each { |release| upsert_release(release) }
    project.releases.where.not(github_id: github_ids).delete_all

    project.update!(etag: response["ETag"], last_synced_at: Time.current, sync_error: nil)

    SyncResult.new(status: :synced, message: "#{github_ids.size} release(s) synced from GitHub")
  end

  def upsert_release(data)
    return if data["id"].nil?

    release = project.releases.find_or_initialize_by(github_id: data["id"])
    release.assign_attributes(
      tag: data["tag_name"].presence || "release-#{data["id"]}",
      name: data["name"].presence || data["tag_name"],
      url: data["html_url"],
      published_at: parse_time(data["published_at"]),
      body: data["body"].to_s.truncate(BODY_LIMIT)
    )
    release.save!
  end

  def parse_time(value)
    value.present? ? Time.zone.parse(value) : nil
  end

  def mark_unchanged
    project.update!(last_synced_at: Time.current, sync_error: nil)
    SyncResult.new(status: :unchanged, message: "Already up to date (HTTP 304, ETag matched)")
  end

  def mark_rate_limited(response)
    reset = response["X-RateLimit-Reset"].to_s.to_i
    retry_after = response["Retry-After"].to_s.to_i

    until_time =
      if reset.positive?
        Time.at(reset)
      elsif retry_after.positive?
        Time.current + retry_after.seconds
      else
        Time.current + 1.hour
      end

    project.update!(rate_limited_until: until_time, sync_error: nil)

    SyncResult.new(
      status: :rate_limited,
      message: "GitHub API rate limit reached — syncing resumes #{until_time.strftime("%H:%M %Z")}"
    )
  end

  def rate_limited_result
    SyncResult.new(
      status: :rate_limited,
      message: "Rate limited until #{project.rate_limited_until.strftime("%H:%M %Z")} — request skipped"
    )
  end

  def mark_not_found
    project.update!(sync_error: "Repository '#{project.full_name}' was not found on GitHub (HTTP 404)")
    SyncResult.new(status: :not_found, message: "Repository '#{project.full_name}' not found on GitHub")
  end

  def mark_error(response)
    message = "GitHub API returned HTTP #{response.code}"
    project.update!(sync_error: message)
    SyncResult.new(status: :error, message: message)
  end
end
