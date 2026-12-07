# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Projects", type: :request do
  def stub_releases(body:, code: "200", headers: {})
    stub_request(:get, "https://api.github.com/repos/acme/app/releases?per_page=100").to_return(
      status: code,
      body: body.is_a?(String) ? body : body.to_json,
      headers: { "Content-Type" => "application/json" }.merge(headers)
    )
  end

  describe "GET /" do
    it "shows the changelog of the first project" do
      project = Project.create!(full_name: "rails/rails")
      project.releases.create!(github_id: 1, tag: "v7.1.0", name: "Rails 7.1",
                               published_at: Time.current, body: "notes")

      get root_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("rails/rails")
      expect(response.body).to include("v7.1.0")
      expect(response.body).to include("Rails 7.1")
    end

    it "seeds rails/rails when the database is empty" do
      get root_path

      expect(Project.find_by(full_name: "rails/rails")).to be_present
    end

    it "adds a repository from the header form and redirects to it" do
      get root_path(repo: "acme/app")

      project = Project.find_by(full_name: "acme/app")
      expect(project).to be_present
      expect(response).to redirect_to(project_path(project))
    end

    it "rejects malformed repository names" do
      get root_path(repo: "not a repo")

      expect(response).to redirect_to(root_path)
      expect(Project.count).to eq(0)
    end
  end

  describe "GET /projects/:id" do
    it "shows the feature requests tab" do
      project = Project.create!(full_name: "acme/app")
      project.feature_requests.create!(title: "Dark mode")

      get project_path(project, tab: "features")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Dark mode")
      expect(response.body).to include("New feature request")
    end
  end

  describe "POST /projects/:id/sync" do
    it "pulls releases and responds with Turbo Streams" do
      project = Project.create!(full_name: "acme/app")
      stub_releases(
        body: [ { "id" => 9, "tag_name" => "v3.0.0", "name" => "v3.0.0",
                 "published_at" => "2026-01-01T00:00:00Z",
                 "html_url" => "https://github.com/acme/app/releases/tag/v3.0.0",
                 "body" => "big" } ],
        headers: { "ETag" => "W/\"x\"" }
      )

      post sync_project_path(project)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("turbo-stream")
      expect(response.body).to include("v3.0.0")
      expect(project.releases.count).to eq(1)
      expect(project.reload.etag).to eq("W/\"x\"")
    end
  end
end
