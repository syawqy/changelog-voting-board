# frozen_string_literal: true

require "rails_helper"

RSpec.describe Project, type: :model do
  describe "validations" do
    it "requires a full name" do
      expect(Project.new(full_name: nil)).not_to be_valid
    end

    it "is unique ignoring case" do
      Project.create!(full_name: "rails/rails")

      duplicate = Project.new(full_name: "Rails/Rails")
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:full_name]).to include("has already been taken")
    end

    it "requires the owner/repository format" do
      expect(Project.new(full_name: "rails")).not_to be_valid
      expect(Project.new(full_name: "rails/rails/sub")).not_to be_valid
      expect(Project.new(full_name: "rails/rails")).to be_valid
      expect(Project.new(full_name: "hotwire-labs/turbo.js")).to be_valid
    end
  end

  describe "#owner and #repo" do
    it "splits the full name into its GitHub halves" do
      project = Project.create!(full_name: "rails/rails")

      expect(project.owner).to eq("rails")
      expect(project.repo).to eq("rails")
    end
  end

  describe "#rate_limited?" do
    it "is true only while the backoff window is open" do
      project = Project.create!(full_name: "rails/rails")
      expect(project.rate_limited?).to be false

      project.rate_limited_until = 10.minutes.from_now
      expect(project.rate_limited?).to be true

      project.rate_limited_until = 10.minutes.ago
      expect(project.rate_limited?).to be false
    end
  end

  describe "associations" do
    it "destroys releases with the project" do
      project = Project.create!(full_name: "rails/rails")
      project.releases.create!(github_id: 1, tag: "v1.0.0")

      expect { project.destroy }.to change(Release, :count).by(-1)
    end
  end
end
