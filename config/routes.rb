Rails.application.routes.draw do
  root "home#index"
  resources :stocks, only: %i[index show new]

  get "up" => "rails/health#show", as: :rails_health_check
end
