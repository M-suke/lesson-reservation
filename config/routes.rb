Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  resources :participants, only: :index
  resources :reservations, only: [ :index, :destroy ]
  resources :timetables, only: [ :index, :show ] do
    resources :reservations, only: :create
    post "lessons/:lesson_id/preview", to: "timetables#preview", as: :preview
  end
  resources :weekly_schedules, only: [ :new, :create, :show ] do
    patch :publish, on: :member
    resources :lessons, only: [ :new, :create, :edit, :update, :destroy ]
  end
  resources :rooms, only: [ :new, :create ]
  resources :schools, only: [ :new, :create, :show, :edit, :update ]
  resource :session, only: [ :new, :create, :destroy ]
  resource :account, only: [ :edit, :update ]
  resource :password, only: :update
  resources :invitations, only: [ :new, :create ]
  get "join", to: "invitation_registrations#new", as: :join
  post "join", to: "invitation_registrations#create"
  patch "students/selection", to: "students#select_student", as: :student_selection
  resources :students, only: [ :new, :create ]
  root "home#index"
end
