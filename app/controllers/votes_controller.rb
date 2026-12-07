# frozen_string_literal: true

class VotesController < ApplicationController
  # POST /feature_requests/:feature_request_id/votes
  # Idempotent: repeating a vote from the same visitor keeps the count at 1.
  def create
    @feature_request = FeatureRequest.find(params[:id])
    vote = @feature_request.votes.find_or_initialize_by(visitor_token: visitor_token)
    vote.save!

    render turbo_stream: turbo_stream.replace(
      "vote_#{@feature_request.id}",
      partial: "feature_requests/vote_button",
      locals: { feature_request: @feature_request.reload, voted: true }
    )
  end
end
