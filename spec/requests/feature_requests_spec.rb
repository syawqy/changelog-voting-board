# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Feature requests", type: :request do
  describe "POST /feature_requests" do
    it "creates a request and responds with Turbo Streams" do
      post feature_requests_path,
           params: { feature_request: { title: "Dark mode", description: "Please" } },
           headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("turbo-stream")
      expect(response.body).to include("Dark mode")
      expect(FeatureRequest.sole.title).to eq("Dark mode")
    end

    it "re-renders the form when the title is blank" do
      post feature_requests_path, params: { feature_request: { title: "" } },
           headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(FeatureRequest.count).to eq(0)
      expect(response.body).to include("Title can&#39;t be blank")
    end
  end

  describe "POST /feature_requests/:feature_request_id/votes" do
    it "upvotes and responds with a Turbo Stream" do
      feature_request = FeatureRequest.create!(title: "Webhooks")

      post votes_feature_request_path(feature_request),
           headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("turbo-stream")
      expect(feature_request.reload.votes_count).to eq(1)
    end

    it "is idempotent per visitor session" do
      feature_request = FeatureRequest.create!(title: "Webhooks")

      post votes_feature_request_path(feature_request)
      post votes_feature_request_path(feature_request)

      expect(feature_request.reload.votes_count).to eq(1)
      expect(Vote.count).to eq(1)
    end
  end
end
