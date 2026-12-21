# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_21_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"
  enable_extension "pgcrypto"
  enable_extension "unaccent"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "cards", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "cost"
    t.integer "cmc", null: false
    t.string "color_identity", null: false, array: true
    t.string "type_line", null: false
    t.string "card_text"
    t.string "layout"
    t.integer "power"
    t.integer "toughness"
    t.string "default_image", null: false
    t.string "default_set", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "scryfall_uri"
    t.index ["card_text"], name: "index_cards_on_card_text"
    t.index ["cmc"], name: "index_cards_on_cmc"
    t.index ["color_identity"], name: "index_cards_on_color_identity"
    t.index ["name"], name: "index_cards_on_name", unique: true
    t.index ["power"], name: "index_cards_on_power"
    t.index ["toughness"], name: "index_cards_on_toughness"
  end

  create_table "cube_cards", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "cube_id"
    t.uuid "card_id"
    t.string "custom_set", null: false
    t.string "custom_image", null: false
    t.string "custom_color_identity", null: false, array: true
    t.integer "custom_cmc", null: false
    t.boolean "soft_delete", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_id"], name: "index_cube_cards_on_card_id"
    t.index ["cube_id", "soft_delete", "custom_cmc"], name: "index_cube_cards_on_cube_soft_delete_cmc"
    t.index ["custom_color_identity"], name: "index_cube_cards_on_custom_color_identity"
    t.index ["soft_delete"], name: "index_cube_cards_on_soft_delete"
  end

  create_table "cubes", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "soft_delete", default: false, null: false
    t.index ["name"], name: "index_cubes_on_name"
    t.index ["user_id"], name: "index_cubes_on_user_id"
  end

  create_table "deck_submission_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "deck_submission_id", null: false
    t.uuid "cube_card_id"
    t.uuid "card_id"
    t.string "zone", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_id"], name: "index_deck_submission_entries_on_card_id"
    t.index ["cube_card_id"], name: "index_deck_submission_entries_on_cube_card_id"
    t.index ["deck_submission_id"], name: "index_deck_submission_entries_on_deck_submission_id"
  end

  create_table "deck_submissions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "draft_participant_id", null: false
    t.uuid "submitted_by_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["draft_participant_id"], name: "index_deck_submissions_on_draft_participant_id", unique: true
    t.index ["submitted_by_id"], name: "index_deck_submissions_on_submitted_by_id"
  end

  create_table "decklist_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "decklist_id", null: false
    t.uuid "cube_card_id"
    t.string "zone", null: false
    t.integer "column", default: 0, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "card_id"
    t.string "source", default: "placed", null: false
    t.index ["card_id"], name: "index_decklist_entries_on_card_id"
    t.index ["cube_card_id"], name: "index_decklist_entries_on_cube_card_id"
    t.index ["decklist_id", "cube_card_id"], name: "index_decklist_entries_on_decklist_id_and_cube_card_id", unique: true
    t.index ["decklist_id"], name: "index_decklist_entries_on_decklist_id"
  end

  create_table "decklists", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "draft_participant_id", null: false
    t.uuid "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["draft_participant_id", "user_id"], name: "index_decklists_on_draft_participant_id_and_user_id", unique: true
    t.index ["draft_participant_id"], name: "index_decklists_on_draft_participant_id"
    t.index ["user_id"], name: "index_decklists_on_user_id"
  end

  create_table "draft_date_responses", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "draft_date_id", null: false
    t.uuid "user_id", null: false
    t.string "response", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["draft_date_id", "user_id"], name: "index_draft_date_responses_on_draft_date_id_and_user_id", unique: true
    t.index ["draft_date_id"], name: "index_draft_date_responses_on_draft_date_id"
    t.index ["user_id"], name: "index_draft_date_responses_on_user_id"
  end

  create_table "draft_dates", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "draft_id", null: false
    t.date "date", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["draft_id", "date"], name: "index_draft_dates_on_draft_id_and_date", unique: true
    t.index ["draft_id"], name: "index_draft_dates_on_draft_id"
  end

  create_table "draft_images", force: :cascade do |t|
    t.uuid "draft_id", null: false
    t.uuid "participant_pick_id", null: false
    t.integer "offset_x", default: 0, null: false
    t.integer "offset_y", default: 0, null: false
    t.integer "width", default: 240, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["draft_id"], name: "index_draft_images_on_draft_id"
    t.index ["participant_pick_id"], name: "index_draft_images_on_participant_pick_id"
  end

  create_table "draft_participants", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "draft_id"
    t.uuid "user_id"
    t.string "display_name", null: false
    t.integer "draft_position"
    t.boolean "skipped", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "queue_active", default: false, null: false
    t.integer "queue_minute_delay", default: 0, null: false
    t.string "display_color"
    t.index ["draft_id", "draft_position"], name: "index_draft_participants_on_draft_id_and_draft_position", unique: true
    t.index ["draft_id", "user_id"], name: "index_draft_participants_on_draft_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_draft_participants_on_user_id"
  end

  create_table "drafts", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "cube_id"
    t.uuid "user_id"
    t.string "name", null: false
    t.integer "rounds", null: false
    t.integer "timer_minutes"
    t.string "status", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "last_pick_at"
    t.boolean "transfers_allowed", default: false, null: false
    t.integer "participants_count", default: 0, null: false
    t.integer "last_pick_number", default: 0, null: false
    t.uuid "league_id"
    t.text "description"
    t.index ["cube_id"], name: "index_drafts_on_cube_id"
    t.index ["league_id"], name: "index_drafts_on_league_id"
    t.index ["name"], name: "index_drafts_on_name"
    t.index ["status"], name: "index_drafts_on_status"
    t.index ["user_id"], name: "index_drafts_on_user_id"
  end

  create_table "leagues", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "counted_drafts"
    t.string "status", default: "active", null: false
    t.index ["name"], name: "index_leagues_on_name", unique: true
  end

  create_table "participant_picks", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "draft_participant_id"
    t.uuid "cube_card_id"
    t.integer "pick_number", null: false
    t.integer "round", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "comment", default: ""
    t.boolean "skipped", default: false
    t.uuid "draft_id", null: false
    t.index ["cube_card_id"], name: "index_participant_picks_on_cube_card_id"
    t.index ["draft_id", "cube_card_id"], name: "index_participant_picks_on_draft_id_and_cube_card_id", unique: true
    t.index ["draft_id", "pick_number"], name: "index_participant_picks_on_draft_id_and_pick_number", unique: true
    t.index ["draft_participant_id", "pick_number"], name: "index_participant_picks_on_participant_and_pick_number"
    t.index ["round"], name: "index_participant_picks_on_round"
  end

  create_table "queued_picks", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "draft_participant_id"
    t.uuid "cube_card_id"
    t.integer "priority_number", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cube_card_id"], name: "index_queued_picks_on_cube_card_id"
    t.index ["draft_participant_id"], name: "index_queued_picks_on_draft_participant_id"
  end

  create_table "surrogate_draft_participants", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "draft_participant_id"
    t.uuid "surrogate_participant_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["draft_participant_id"], name: "index_surrogate_draft_participants_on_draft_participant_id"
    t.index ["surrogate_participant_id"], name: "index_surrogate_draft_participants_on_surrogate_participant_id"
  end

  create_table "tournament_matches", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "tournament_round_id", null: false
    t.uuid "player1_id", null: false
    t.uuid "player2_id"
    t.integer "player1_wins", default: 0, null: false
    t.integer "player2_wins", default: 0, null: false
    t.integer "draws", default: 0, null: false
    t.datetime "reported_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "position"
    t.index ["player1_id"], name: "index_tournament_matches_on_player1_id"
    t.index ["player2_id"], name: "index_tournament_matches_on_player2_id"
    t.index ["tournament_round_id"], name: "index_tournament_matches_on_tournament_round_id"
  end

  create_table "tournament_players", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "tournament_id", null: false
    t.uuid "draft_participant_id", null: false
    t.boolean "dropped", default: false, null: false
    t.integer "seed"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "surrogate_id"
    t.index ["draft_participant_id"], name: "index_tournament_players_on_draft_participant_id"
    t.index ["surrogate_id"], name: "index_tournament_players_on_surrogate_id"
    t.index ["tournament_id", "draft_participant_id"], name: "idx_on_tournament_id_draft_participant_id_f545ae2e5b", unique: true
    t.index ["tournament_id"], name: "index_tournament_players_on_tournament_id"
  end

  create_table "tournament_rounds", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "tournament_id", null: false
    t.integer "number", null: false
    t.string "stage", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tournament_id", "number"], name: "index_tournament_rounds_on_tournament_id_and_number", unique: true
    t.index ["tournament_id"], name: "index_tournament_rounds_on_tournament_id"
  end

  create_table "tournaments", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "draft_id", null: false
    t.string "kind", null: false
    t.string "status", default: "active", null: false
    t.integer "swiss_rounds"
    t.integer "cut_size"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "championship", default: false, null: false
    t.datetime "round_clock_ends_at"
    t.index ["draft_id"], name: "index_tournaments_on_draft_id", unique: true
    t.index ["status"], name: "index_tournaments_on_status"
  end

  create_table "transfer_portal_transaction_offerings", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "transfer_portal_transaction_id", null: false
    t.uuid "sender_id", null: false
    t.uuid "receiver_id", null: false
    t.uuid "participant_pick_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["participant_pick_id"], name: "idx_on_participant_pick_id_a1ed08093d"
    t.index ["receiver_id"], name: "index_transfer_portal_transaction_offerings_on_receiver_id"
    t.index ["sender_id"], name: "index_transfer_portal_transaction_offerings_on_sender_id"
    t.index ["transfer_portal_transaction_id"], name: "idx_on_transfer_portal_transaction_id_03d80ed631"
  end

  create_table "transfer_portal_transactions", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "draft_id", null: false
    t.uuid "offerer_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["draft_id"], name: "index_transfer_portal_transactions_on_draft_id"
    t.index ["offerer_id"], name: "index_transfer_portal_transactions_on_offerer_id"
  end

  create_table "users", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "username"
    t.string "phone"
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "admin", default: false
    t.string "default_display", default: "text", null: false
    t.string "default_image_size", default: "lg", null: false
    t.string "pick_list_size", default: "", null: false
    t.string "pick_list_style", default: "classic", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "cube_cards", "cards"
  add_foreign_key "cube_cards", "cubes"
  add_foreign_key "cubes", "users"
  add_foreign_key "deck_submission_entries", "cards"
  add_foreign_key "deck_submission_entries", "cube_cards"
  add_foreign_key "deck_submission_entries", "deck_submissions"
  add_foreign_key "deck_submissions", "draft_participants"
  add_foreign_key "deck_submissions", "users", column: "submitted_by_id"
  add_foreign_key "decklist_entries", "cards"
  add_foreign_key "decklist_entries", "cube_cards"
  add_foreign_key "decklist_entries", "decklists"
  add_foreign_key "decklists", "draft_participants"
  add_foreign_key "decklists", "users"
  add_foreign_key "draft_date_responses", "draft_dates"
  add_foreign_key "draft_date_responses", "users"
  add_foreign_key "draft_dates", "drafts"
  add_foreign_key "draft_images", "drafts"
  add_foreign_key "draft_images", "participant_picks"
  add_foreign_key "draft_participants", "drafts"
  add_foreign_key "draft_participants", "users"
  add_foreign_key "drafts", "cubes"
  add_foreign_key "drafts", "leagues"
  add_foreign_key "drafts", "users"
  add_foreign_key "participant_picks", "cube_cards"
  add_foreign_key "participant_picks", "draft_participants"
  add_foreign_key "participant_picks", "drafts"
  add_foreign_key "queued_picks", "cube_cards"
  add_foreign_key "queued_picks", "draft_participants"
  add_foreign_key "surrogate_draft_participants", "draft_participants"
  add_foreign_key "surrogate_draft_participants", "draft_participants", column: "surrogate_participant_id"
  add_foreign_key "tournament_matches", "tournament_players", column: "player1_id"
  add_foreign_key "tournament_matches", "tournament_players", column: "player2_id"
  add_foreign_key "tournament_matches", "tournament_rounds"
  add_foreign_key "tournament_players", "draft_participants"
  add_foreign_key "tournament_players", "tournaments"
  add_foreign_key "tournament_players", "users", column: "surrogate_id"
  add_foreign_key "tournament_rounds", "tournaments"
  add_foreign_key "tournaments", "drafts"
  add_foreign_key "transfer_portal_transaction_offerings", "draft_participants", column: "receiver_id"
  add_foreign_key "transfer_portal_transaction_offerings", "draft_participants", column: "sender_id"
  add_foreign_key "transfer_portal_transaction_offerings", "participant_picks"
  add_foreign_key "transfer_portal_transaction_offerings", "transfer_portal_transactions"
  add_foreign_key "transfer_portal_transactions", "draft_participants", column: "offerer_id"
  add_foreign_key "transfer_portal_transactions", "drafts"
end
