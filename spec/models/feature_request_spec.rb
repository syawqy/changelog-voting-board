# frozen_string_literal: true

require "rails_helper"

RSpec.describe FeatureRequest, type: :model do
  describe "validations" do
    it "requires a title" do
      expect(FeatureRequest.new(title: "")).not_to be_valid
      expect(FeatureRequest.new(title: "Dark mode")).to be_valid
    end

    it "caps the title length" do
      expect(FeatureRequest.new(title: "a" * 141)).not_to be_valid
      expect(FeatureRequest.new(title: "a" * 140)).to be_valid
    end

    it "allows a blank description" do
      expect(FeatureRequest.new(title: "x", description: "")).to be_valid
    end
  end

  describe ".by_popularity" do
    it "orders by vote count descending, then by age" do
      popular = FeatureRequest.create!(title: "popular", votes_count: 5)
      older_tie = FeatureRequest.create!(title: "older tie", votes_count: 5, created_at: 2.days.ago)
      recent = FeatureRequest.create!(title: "recent", votes_count: 1)

      expect(FeatureRequest.by_popularity).to eq([ older_tie, popular, recent ])
    end
  end

  describe "associations" do
    it "destroys votes with the feature request" do
      feature_request = FeatureRequest.create!(title: "x")
      feature_request.votes.create!(visitor_token: "abc")

      expect { feature_request.destroy }.to change(Vote, :count).by(-1)
    end
  end
end
