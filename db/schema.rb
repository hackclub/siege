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

ActiveRecord::Schema[8.0].define(version: 2025_12_03_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_stat_statements"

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

  create_table "addresses", force: :cascade do |t|
    t.string "line_one", null: false
    t.string "line_two"
    t.string "city", null: false
    t.string "postcode", null: false
    t.string "country", null: false
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "state", null: false
    t.string "first_name"
    t.string "last_name"
    t.date "birthday"
    t.string "shipping_name"
    t.string "hca_address_id"
    t.string "source", default: "legacy"
    t.index ["user_id"], name: "index_addresses_on_user_id"
  end

  create_table "ballots", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.integer "week", null: false
    t.text "reasoning"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "voted", default: false, null: false
    t.index ["user_id", "week"], name: "index_ballots_on_user_id_and_week"
    t.index ["user_id"], name: "index_ballots_on_user_id"
  end

  create_table "blazer_audits", force: :cascade do |t|
    t.string "user_type"
    t.bigint "user_id"
    t.bigint "query_id"
    t.text "statement"
    t.string "data_source"
    t.datetime "created_at"
    t.index ["query_id"], name: "index_blazer_audits_on_query_id"
    t.index ["user_type", "user_id"], name: "index_blazer_audits_on_user"
  end

  create_table "blazer_checks", force: :cascade do |t|
    t.string "creator_type"
    t.bigint "creator_id"
    t.bigint "query_id"
    t.string "state"
    t.string "schedule"
    t.text "emails"
    t.text "slack_channels"
    t.string "check_type"
    t.text "message"
    t.datetime "last_run_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_type", "creator_id"], name: "index_blazer_checks_on_creator"
    t.index ["query_id"], name: "index_blazer_checks_on_query_id"
  end

  create_table "blazer_dashboard_queries", force: :cascade do |t|
    t.bigint "dashboard_id"
    t.bigint "query_id"
    t.integer "position"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["dashboard_id"], name: "index_blazer_dashboard_queries_on_dashboard_id"
    t.index ["query_id"], name: "index_blazer_dashboard_queries_on_query_id"
  end

  create_table "blazer_dashboards", force: :cascade do |t|
    t.string "creator_type"
    t.bigint "creator_id"
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_type", "creator_id"], name: "index_blazer_dashboards_on_creator"
  end

  create_table "blazer_queries", force: :cascade do |t|
    t.string "creator_type"
    t.bigint "creator_id"
    t.string "name"
    t.text "description"
    t.text "statement"
    t.string "data_source"
    t.string "status"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_type", "creator_id"], name: "index_blazer_queries_on_creator"
  end

  create_table "cosmetics", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.string "type", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "cost", default: 0
    t.boolean "purchasable", default: false
    t.boolean "in_trick_or_treat_pool", default: false, null: false
    t.index ["type"], name: "index_cosmetics_on_type"
  end

  create_table "flipper_features", force: :cascade do |t|
    t.string "key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_flipper_features_on_key", unique: true
  end

  create_table "flipper_gates", force: :cascade do |t|
    t.string "feature_key", null: false
    t.string "key", null: false
    t.text "value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feature_key", "key", "value"], name: "index_flipper_gates_on_feature_key_and_key_and_value", unique: true
  end

  create_table "global_bets", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.integer "week"
    t.decimal "coin_amount"
    t.decimal "estimated_payout"
    t.decimal "predicted_hours"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "paid_out", default: false, null: false
    t.index ["user_id"], name: "index_global_bets_on_user_id"
  end

  create_table "hackatime_days", force: :cascade do |t|
    t.date "date", null: false
    t.float "total_hours", default: 0.0, null: false
    t.json "user_ids", default: []
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["date"], name: "index_hackatime_days_on_date", unique: true
  end

  create_table "meeple_cosmetics", force: :cascade do |t|
    t.integer "meeple_id", null: false
    t.integer "cosmetic_id", null: false
    t.boolean "unlocked", default: false
    t.boolean "equipped", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cosmetic_id"], name: "index_meeple_cosmetics_on_cosmetic_id"
    t.index ["equipped"], name: "index_meeple_cosmetics_on_equipped"
    t.index ["meeple_id", "cosmetic_id"], name: "index_meeple_cosmetics_on_meeple_id_and_cosmetic_id", unique: true
    t.index ["meeple_id"], name: "index_meeple_cosmetics_on_meeple_id"
    t.index ["unlocked"], name: "index_meeple_cosmetics_on_unlocked"
  end

  create_table "meeples", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "color"
    t.json "cosmetics"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.json "unlocked_colors", default: ["blue", "red", "green", "purple"], null: false
    t.index ["user_id"], name: "index_meeples_on_user_id"
  end

  create_table "mystereeple_shop_items", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.integer "cost", default: 0, null: false
    t.integer "limit", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["enabled"], name: "index_mystereeple_shop_items_on_enabled"
    t.index ["name"], name: "index_mystereeple_shop_items_on_name"
  end

  create_table "mystereeple_windows", force: :cascade do |t|
    t.string "name", null: false
    t.string "window_type", null: false
    t.json "days_available", default: [], null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["enabled"], name: "index_mystereeple_windows_on_enabled"
    t.index ["window_type"], name: "index_mystereeple_windows_on_window_type"
  end

  create_table "personal_bets", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.integer "week"
    t.decimal "coin_amount"
    t.decimal "estimated_payout"
    t.integer "hours_goal"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "paid_out", default: false, null: false
    t.index ["user_id"], name: "index_personal_bets_on_user_id"
  end

  create_table "physical_items", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.integer "cost", default: 0, null: false
    t.boolean "purchasable", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "digital", default: false, null: false
    t.index ["digital"], name: "index_physical_items_on_digital"
    t.index ["name"], name: "index_physical_items_on_name"
    t.index ["purchasable"], name: "index_physical_items_on_purchasable"
  end

  create_table "projects", force: :cascade do |t|
    t.string "name"
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "elo"
    t.string "repo_url"
    t.string "demo_url"
    t.text "description", null: false
    t.json "hackatime_projects", default: []
    t.string "status", default: "building", null: false
    t.boolean "in_airtable", default: false, null: false
    t.json "logs", default: [], null: false
    t.integer "time_override_days"
    t.decimal "coin_value", precision: 10, scale: 2, default: "0.0", null: false
    t.string "fraud_status", default: "unchecked", null: false
    t.text "fraud_reasoning"
    t.boolean "is_update", default: false
    t.text "reviewer_feedback"
    t.boolean "hidden", default: false, null: false
    t.text "stonemason_feedback"
    t.decimal "reviewer_multiplier", precision: 3, scale: 1, default: "2.0"
    t.index ["fraud_status"], name: "index_projects_on_fraud_status"
    t.index ["hidden"], name: "index_projects_on_hidden"
    t.index ["status"], name: "index_projects_on_status"
    t.index ["user_id"], name: "index_projects_on_user_id"
  end

  create_table "raffle_drawings", force: :cascade do |t|
    t.string "raffle_item_name", null: false
    t.bigint "winner_id", null: false
    t.bigint "winning_ticket_id", null: false
    t.datetime "drawn_at", null: false
    t.integer "total_tickets", null: false
    t.integer "total_participants", null: false
    t.bigint "drawn_by_id"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["drawn_at"], name: "index_raffle_drawings_on_drawn_at"
    t.index ["drawn_by_id"], name: "index_raffle_drawings_on_drawn_by_id"
    t.index ["raffle_item_name"], name: "index_raffle_drawings_on_raffle_item_name"
    t.index ["winner_id"], name: "index_raffle_drawings_on_winner_id"
    t.index ["winning_ticket_id"], name: "index_raffle_drawings_on_winning_ticket_id"
  end

  create_table "raffle_tickets", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "raffle_item_name", null: false
    t.datetime "purchased_at", null: false
    t.boolean "used", default: false, null: false
    t.integer "coins_spent", default: 1, null: false
    t.boolean "granted_by_admin", default: false, null: false
    t.boolean "winner", default: false, null: false
    t.bigint "raffle_drawing_id"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["purchased_at"], name: "index_raffle_tickets_on_purchased_at"
    t.index ["raffle_drawing_id"], name: "index_raffle_tickets_on_raffle_drawing_id"
    t.index ["raffle_item_name", "used"], name: "index_raffle_tickets_on_raffle_item_name_and_used"
    t.index ["raffle_item_name", "winner"], name: "index_raffle_tickets_on_raffle_item_name_and_winner"
    t.index ["user_id"], name: "index_raffle_tickets_on_user_id"
  end

  create_table "shop_purchases", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "item_name", null: false
    t.integer "coins_spent", null: false
    t.datetime "purchased_at", null: false
    t.boolean "fulfilled", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_week_id"
    t.bigint "mystereeple_shop_item_id"
    t.index ["fulfilled"], name: "index_shop_purchases_on_fulfilled"
    t.index ["item_name"], name: "index_shop_purchases_on_item_name"
    t.index ["mystereeple_shop_item_id"], name: "index_shop_purchases_on_mystereeple_shop_item_id"
    t.index ["user_id", "item_name"], name: "index_shop_purchases_unique_one_time", unique: true, where: "((item_name)::text = ANY (ARRAY[('Unlock Orange Meeple'::character varying)::text, ('Random Sticker'::character varying)::text]))"
    t.index ["user_id", "purchased_at"], name: "index_shop_purchases_on_user_id_and_purchased_at"
    t.index ["user_id"], name: "index_shop_purchases_on_user_id"
    t.index ["user_week_id"], name: "index_shop_purchases_on_user_week_id"
    t.check_constraint "coins_spent >= 0", name: "check_non_negative_purchase_amount"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.binary "key", null: false
    t.binary "value", null: false
    t.datetime "created_at", precision: nil, null: false
    t.bigint "key_hash", null: false
    t.integer "byte_size", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "user_weeks", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "project_id"
    t.integer "week", null: false
    t.integer "arbitrary_offset", default: 0, null: false
    t.integer "mercenary_offset", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_user_weeks_on_project_id"
    t.index ["user_id", "week"], name: "index_user_weeks_on_user_id_and_week", unique: true
    t.index ["user_id"], name: "index_user_weeks_on_user_id"
    t.index ["week"], name: "index_user_weeks_on_week"
  end

  create_table "users", force: :cascade do |t|
    t.string "slack_id", null: false
    t.string "email"
    t.string "name"
    t.string "team_id"
    t.string "team_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "is_admin", default: false, null: false
    t.string "rank", default: "user", null: false
    t.integer "coins", default: 0, null: false
    t.string "status", default: "working", null: false
    t.string "idv_rec"
    t.integer "referrer_id"
    t.string "main_device"
    t.string "display_name"
    t.json "audit_logs", default: []
    t.boolean "on_fraud_team", default: false, null: false
    t.boolean "ruby_unlocked", default: false, null: false
    t.boolean "emerald_unlocked", default: false, null: false
    t.boolean "amethyst_unlocked", default: false, null: false
    t.string "current_runes", default: "", null: false
    t.string "hca_identity_id"
    t.string "hca_verification_status"
    t.datetime "identity_last_synced_at"
    t.index ["hca_identity_id"], name: "index_users_on_hca_identity_id"
    t.index ["rank"], name: "index_users_on_rank"
    t.index ["referrer_id"], name: "index_users_on_referrer_id"
    t.index ["slack_id"], name: "index_users_on_slack_id", unique: true
  end

  create_table "votes", force: :cascade do |t|
    t.bigint "ballot_id", null: false
    t.integer "week", null: false
    t.bigint "project_id"
    t.boolean "voted", default: false
    t.integer "star_count", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ballot_id", "project_id"], name: "index_votes_on_ballot_id_and_project_id"
    t.index ["ballot_id"], name: "index_votes_on_ballot_id"
    t.index ["project_id"], name: "index_votes_on_project_id"
  end

  create_table "watch_parties", force: :cascade do |t|
    t.string "title"
    t.float "current_time", default: 0.0
    t.boolean "is_playing", default: false
    t.datetime "last_updated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "processing_status", default: "pending"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "addresses", "users"
  add_foreign_key "ballots", "users"
  add_foreign_key "global_bets", "users"
  add_foreign_key "meeple_cosmetics", "cosmetics"
  add_foreign_key "meeple_cosmetics", "meeples"
  add_foreign_key "meeples", "users"
  add_foreign_key "personal_bets", "users"
  add_foreign_key "projects", "users"
  add_foreign_key "raffle_drawings", "raffle_tickets", column: "winning_ticket_id"
  add_foreign_key "raffle_drawings", "users", column: "drawn_by_id"
  add_foreign_key "raffle_drawings", "users", column: "winner_id"
  add_foreign_key "raffle_tickets", "users"
  add_foreign_key "shop_purchases", "user_weeks", validate: false
  add_foreign_key "shop_purchases", "users"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "user_weeks", "projects"
  add_foreign_key "user_weeks", "users"
  add_foreign_key "users", "users", column: "referrer_id"
  add_foreign_key "votes", "ballots"
  add_foreign_key "votes", "projects"
end
