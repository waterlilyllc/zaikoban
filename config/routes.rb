Rails.application.routes.draw do
  root "home#index"
  resources :stocks, only: %i[index show new]
  resources :shopping_list_items, only: :index, path: "shopping_list"

  get "up" => "rails/health#show", as: :rails_health_check
end
