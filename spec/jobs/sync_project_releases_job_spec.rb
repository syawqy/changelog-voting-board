# frozen_string_literal: true

require "rails_helper"

RSpec.describe SyncProjectReleasesJob, type: :job do
  include ActiveJob::TestHelper

  # Capture enqueued jobs instead of running them: the job reschedules itself,
  # and the default test-env adapter (:async) would execute that chain inline.
  around do |example|
    previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    begin
      example.run
    ensure
      ActiveJob::Base.queue_adapter = previous_adapter
    end
  end

  def stub_sync_service
    service = instance_double(GithubReleaseSyncService, call: nil)
    allow(GithubReleaseSyncService).to receive(:new).and_return(service)
    service
  end

  it "syncs every project" do
    Project.create!(full_name: "a/b")
    Project.create!(full_name: "c/d")
    service = stub_sync_service

    described_class.new.perform(nil)

    expect(service).to have_received(:call).twice
  end

  it "syncs a single project when given an id" do
    first = Project.create!(full_name: "a/b")
    Project.create!(full_name: "c/d")
    service = stub_sync_service

    described_class.new.perform(first.id)

    expect(service).to have_received(:call).once
  end

  it "reschedules itself on the default queue" do
    Project.create!(full_name: "a/b")
    stub_sync_service

    described_class.new.perform(nil)

    enqueued = enqueued_jobs.last
    expect(enqueued["job_class"]).to eq("SyncProjectReleasesJob")
    expect(enqueued["queue_name"]).to eq("default")
    expect(described_class::RESCHEDULE_AFTER).to eq(15.minutes)
  end
end
