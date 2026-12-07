# frozen_string_literal: true

require "rails_helper"

RSpec.describe Vote, type: :model do
  let(:project) { Project.create!(full_name: "a/b") }
  let(:feature_request) { project.feature_requests.create!(title: "Dark mode") }

  it "requires a visitor token" do
    expect(Vote.new(feature_request: feature_request, visitor_token: nil)).not_to be_valid
  end

  describe "one vote per visitor" do
    it "rejects a second vote from the same visitor" do
      Vote.create!(feature_request: feature_request, visitor_token: "abc")

      duplicate = Vote.new(feature_request: feature_request, visitor_token: "abc")
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:visitor_token]).to include("has already been taken")
    end

    it "allows the same visitor on a different feature request" do
      other = project.feature_requests.create!(title: "Webhooks")

      Vote.create!(feature_request: feature_request, visitor_token: "abc")
      expect(Vote.create!(feature_request: other, visitor_token: "abc")).to be_persisted
    end
  end

  describe "counter cache" do
    it "maintains votes_count on create and destroy" do
      expect { Vote.create!(feature_request: feature_request, visitor_token: "abc") }
        .to change { feature_request.reload.votes_count }.from(0).to(1)

      feature_request.votes.destroy_all
      expect(feature_request.reload.votes_count).to eq(0)
    end
  end
end
