# frozen_string_literal: true

class Vote < ApplicationRecord
  belongs_to :feature_request, counter_cache: :votes_count

  validates :visitor_token, presence: true,
                            uniqueness: { scope: :feature_request_id }

  # One vote per visitor per feature request: the uniqueness is enforced by a
  # database index on [feature_request_id, visitor_token] and mirrored here as
  # a validation so forms can show a friendly error.
end
