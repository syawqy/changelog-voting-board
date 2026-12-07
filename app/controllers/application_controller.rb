# frozen_string_literal: true

class ApplicationController < ActionController::Base
  before_action :ensure_visitor_token

  private

  # A lightweight per-visitor identity: one vote per visitor per feature
  # request, no accounts, no cookies beyond the session itself.
  def ensure_visitor_token
    session[:visitor_token] ||= SecureRandom.urlsafe_base64(16)
  end

  def visitor_token
    session[:visitor_token]
  end
  helper_method :visitor_token
end
