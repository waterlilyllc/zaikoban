Rails.application.routes.draw do
  root "home#index"
  resources :stocks, only: %i[index new create] do
    # 使う・補充（TICKET-010）: POST /stocks/:stock_id/consumption・/replenishment
    scope module: :stocks do
      resource :consumption, only: :create
      resource :replenishment, only: :create
    end
  end
  resources :items, only: :show
  resources :shopping_list_items, only: %i[index create], path: "shopping_list" do
    resource :purchase, only: %i[create destroy], module: :shopping_list_items
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
