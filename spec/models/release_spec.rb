# frozen_string_literal: true

require "rails_helper"

RSpec.describe Release, type: :model do
  let(:project) { Project.create!(full_name: "acme/app") }

  it "requires a tag" do
    expect(Release.new(project: project, tag: nil)).not_to be_valid
    expect(Release.new(project: project, tag: "v1.0.0")).to be_valid
  end

  describe ".newest_first" do
    it "orders by published_at descending" do
      older = Release.create!(project: project, github_id: 1, tag: "v1.0.0", published_at: 2.days.ago)
      newer = Release.create!(project: project, github_id: 2, tag: "v2.0.0", published_at: 1.day.ago)

      expect(project.releases.newest_first).to eq([ newer, older ])
    end
  end
end
