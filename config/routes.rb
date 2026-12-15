Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # トップページ
  root "home#index"

  # 入力ページ・結果ページ
  get "new" => "patch_notes#new", as: :new_patch_note
  post "new" => "patch_notes#create"
  get "result" => "patch_notes#show", as: :result

  # 同じ出来事から、もう一度生成する
  post "regenerate" => "patch_notes#regenerate", as: :regenerate

  # 入力内容と生成結果をリセットする
  post "reset" => "patch_notes#reset", as: :reset

  # 利用規約・プライバシーポリシー
  get "terms" => "pages#terms", as: :terms
  get "privacy" => "pages#privacy", as: :privacy
end
