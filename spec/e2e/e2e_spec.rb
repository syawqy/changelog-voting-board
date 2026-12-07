# frozen_string_literal: true

# End-to-end flow against the deployed web app (public URL): the changelog
# board, a background sync trigger and an upvote — exactly what a browser
# user does. Run with `make e2e`.
require "net/http"
require "uri"

BASE = ENV.fetch("E2E_BASE_URL", "").then { |u| u.chomp("/") }

RSpec.describe "deployed app (e2e)" do
  before do
    skip "set E2E_BASE_URL (make e2e)" if BASE.empty?
  end

  let(:cookies) { {} }

  def request(method, path, form = nil)
    uri = URI.join("#{BASE}/", path)
    req = method == :get ? Net::HTTP::Get.new(uri) : Net::HTTP::Post.new(uri)
    req.set_form_data(form) if form
    req["Cookie"] = cookies.map { |k, v| "#{k}=#{v}" }.join("; ") unless cookies.empty?
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                          read_timeout: 60, open_timeout: 15) { |http| http.request(req) }
    res.get_fields("set-cookie").to_a.each do |line|
      name, value = line.split("=", 2)
      cookies[name] = value.to_s.split(";").first
    end
    [ res.code.to_i, res.body.to_s ]
  end

  def csrf_token(body)
    body[/<meta name="csrf-token" content="([^"]+)"/, 1] ||
      body[/name="authenticity_token"[^>]*value="([^"]+)"/, 1] ||
      body[/value="([^"]+)"[^>]*name="authenticity_token"/, 1]
  end

  it "serves the changelog board over the public URL" do
    code, body = request(:get, "")
    expect(code).to eq(200)
    expect(body).to include("rails/rails")
    expect(body).to include("Sync Now")
  end

  it "triggers a release sync through the public URL" do
    _code, page = request(:get, "")
    token = csrf_token(page)
    expect(token).not_to be_nil
    code, body = request(:post, "projects/1/sync", "authenticity_token" => token)
    expect(code).to eq(200)
    # Turbo Stream response: either fresh release tags or the sync banner.
    expect(body).to match(/v\d|Last synced|release/i)
  end

  it "redirects a repo switch over https (no mixed content)" do
    _code, _page = request(:get, "")
    uri = URI.join("#{BASE}/", "")
    req = Net::HTTP::Get.new("#{uri}?repo=octocat/e2e-mixed-content-#{Process.pid}")
    req["Cookie"] = cookies.map { |k, v| "#{k}=#{v}" }.join("; ")
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(req) }
    expect(res.code.to_i).to eq(302)
    expect(res["location"]).to start_with("https://")
  end

  it "upvotes a feature request without a page reload" do
    _code, page = request(:get, "")
    token = csrf_token(page)
    code, body = request(:post, "feature_requests/1/votes", "authenticity_token" => token)
    expect(code).to eq(200)
    # The Turbo Stream flips the button to its voted state.
    expect(body).to include("Voted")
  end
end
