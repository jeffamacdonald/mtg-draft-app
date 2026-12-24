require 'sidekiq/web'

Rails.application.routes.draw do
  resources :cubes, only: [:index, :show, :edit, :update, :destroy, :new, :create]
  resources :cube_cards, only: [:show, :edit, :update, :destroy]
  resource :display_card do
    member do
      get :route
    end
  end
  resources :drafts, only: [:index, :show, :edit, :update, :new, :create] do
    member do
      post :open_joining
      post :start
      post :add_participant
      post :pick_list_size
    end
    resources :transfer_portal_transactions, only: [:index, :create]
    resources :draft_images, only: [:create]
    resource :availability, only: [:show, :update], controller: "draft_availabilities"
    resources :draft_dates, only: [:create, :destroy]
  end
  resources :draft_images, only: [:show, :update, :destroy]
  resources :draft_participants, only: [:new, :create, :edit, :update, :destroy] do
    member do
      get :picks
      get :pick_queue
    end
    resources :transfer_portal_transactions, only: [:new]
    resource :decklist, only: [:update] do
      get :search
      get :metrics
    end
    resources :decklist_entries, only: [:show, :create, :destroy]
    resource :deck_submission, only: [:create]
    resource :playtest, only: [:show]
  end
  resources :participant_picks, only: [ :new, :show, :edit, :update ] do
    member do
      get :hovercard
      patch :pick
    end
  end
  resources :queued_picks, only: [:new, :create, :destroy] do
    collection do
      patch :update_order
    end
  end
  resources :surrogate_draft_participants, only: [:new, :create]
  resources :leagues, only: [ :index, :new, :create, :show ]
  resources :tournaments, only: [ :index, :new, :create, :show ] do
    resource :clock, only: [ :create, :destroy ], controller: "tournament_clocks"
  end
  resources :tournament_rounds, only: [ :update ]
  resources :tournament_players, only: [] do
    member do
      post :drop
    end
  end
  resources :transfer_portal_transactions do
    member do
      post :accept
      post :reject
      post :cancel
    end
  end
  devise_for :users, controllers: { registrations: "users/registrations" }
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html
  mount ActionCable.server => '/cable'
  authenticate :user, lambda { |u| u.admin? } do
    mount Sidekiq::Web => "/sidekiq"
  end

  get '/up', to: 'health#up'

  # Defines the root path route ("/")
  root to: "drafts#index"
end
