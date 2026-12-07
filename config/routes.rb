# frozen_string_literal: true

Rails.application.routes.draw do
  root "projects#show"

  resources :projects, only: :show do
    member { post :sync }
  end

  resources :feature_requests, only: :create do
    member { post :votes, to: "votes#create" }
  end
end
