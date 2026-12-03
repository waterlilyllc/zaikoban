Rails.application.routes.draw do
  root "home#index"
  resources :stocks, only: %i[index new create]
  resources :items, only: :show
  resources :shopping_list_items, only: %i[index create], path: "shopping_list" do
    resource :purchase, only: %i[create destroy], module: :shopping_list_items
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
