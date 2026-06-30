# frozen_string_literal: true

# Mirrors the time_entries routing: nested under projects and issues for creation/listing,
# a global + project-scoped report, plus shallow member routes for show/edit/update/destroy.
resources :ai_costs, only: %i[index show edit update destroy] do
  collection { get :report }
end

resources :projects do
  resources :ai_costs, controller: "ai_costs", only: %i[index new create] do
    collection { get :report }
  end
end

resources :issues do
  resources :ai_costs, controller: "ai_costs", only: %i[index new create]
end
