class WrappedController < ApplicationController
  before_action :require_login
  before_action :check_feature_flag

  SUBMITTED_STATUSES = %w[submitted pending_voting waiting_for_review finished].freeze

  def index
    @stats = calculate_wrapped_stats || default_stats
    @presenter_cosmetics = presenter_cosmetics_config
    @meeple_colors = %w[blue cyan green orange pink purple red yellow]
    @meeple_assets = @meeple_colors.to_h { |color| [color, helpers.asset_path("meeple/meeple-#{color}.png")] }
    @has_amethyst = current_user.amethyst_unlocked?
  end

  def stats
    render json: calculate_wrapped_stats
  end

  def claim_amethyst
    if current_user.amethyst_unlocked?
      render json: { success: false, error: "You already have the amethyst!", already_claimed: true }
      return
    end

    current_user.update!(amethyst_unlocked: true)

    current_user.add_audit_log(
      action: "Amethyst claimed from Wrapped",
      actor: current_user,
      details: { source: "wrapped" }
    )

    render json: { success: true, message: "Amethyst claimed!" }
  rescue => e
    Rails.logger.error "Failed to claim amethyst: #{e.message}"
    render json: { success: false, error: "Failed to claim amethyst" }, status: :internal_server_error
  end

  private

  def require_login
    unless current_user
      redirect_to root_path, alert: "You must be logged in to view your Wrapped."
    end
  end

  def check_feature_flag
    unless Flipper.enabled?(:wrapped_enabled, current_user)
      redirect_to keep_path, alert: "Wrapped is not available yet."
    end
  end

  def calculate_wrapped_stats
    Rails.cache.fetch("wrapped_stats_#{current_user.id}", expires_in: 15.minutes) do
      compute_all_stats
    end
  rescue => e
    Rails.logger.error "Error calculating wrapped stats: #{e.message}"
    Rails.logger.error e.backtrace.first(5).join("\n")
    default_stats
  end

  def default_stats
    {
      total_projects: 0,
      total_hours: 0,
      hours_rank: 1,
      total_peer_users: 1,
      most_loved_project: nil,
      most_time_invested_project: nil,
      highest_earning_project: nil,
      total_coins_earned: 0,
      coins_rank: 1,
      voting_participation: { ballots_submitted: 0, projects_voted_on: 0 },
      coding_streak: { days: 0 },
      favorite_day: nil,
      week_over_week_growth: nil,
      referral_count: nil,
      user_name: current_user.display_name || current_user.name || "Adventurer",
      meeple_color: current_user.meeple&.color || "blue"
    }
  end

  def compute_all_stats
    @user_projects = current_user.projects.to_a
    @peer_users_count = Rails.cache.fetch("wrapped_users_with_submissions_count", expires_in: 30.minutes) do
      User.where(id: Project.where(status: SUBMITTED_STATUSES).select(:user_id)).count
    end

    {
      total_projects: @user_projects.count,
      total_hours: total_hours_worked,
      hours_rank: hours_rank_among_peers,
      total_peer_users: @peer_users_count,
      most_loved_project: most_loved_project_stats,
      most_time_invested_project: most_time_invested_stats,
      highest_earning_project: highest_earning_stats,
      total_coins_earned: total_coins_earned,
      coins_rank: coins_rank_among_peers,
      voting_participation: voting_participation_stats,
      coding_streak: longest_coding_streak,
      favorite_day: favorite_coding_day,
      week_over_week_growth: week_over_week_growth_stats,
      referral_count: referral_count_stats,
      user_name: current_user.display_name || current_user.name,
      meeple_color: current_user.meeple&.color || "blue"
    }
  end

  def total_hours_worked
    total_seconds = 0

    @user_projects.each do |project|
      next unless project.hackatime_projects&.any?

      range = project.effective_time_range
      next unless range && range[0] && range[1]

      projs = helpers.hackatime_projects_for_user(current_user, range[0], range[1])
      project.hackatime_projects.each do |project_name|
        match = projs.find { |p| p["name"].to_s == project_name.to_s }
        total_seconds += match&.dig("total_seconds") || 0
      end
    end

    (total_seconds / 3600.0).round(1)
  end

  def hours_rank_among_peers
    my_hours = total_hours_worked
    user_hours_totals = Rails.cache.fetch("wrapped_user_hours_with_submissions", expires_in: 1.hour) do
      compute_all_user_hours
    end
    
    users_above = user_hours_totals.values.count { |hours| hours > my_hours }
    users_above + 1
  end

  def compute_all_user_hours
    users_with_submissions = User.where(id: Project.where(status: SUBMITTED_STATUSES).select(:user_id))
                                  .includes(:projects)
    
    users_with_submissions.to_h do |user|
      hours = user.projects.sum do |project|
        next 0 unless project.hackatime_projects&.any?
        range = project.effective_time_range
        next 0 unless range && range[0] && range[1]

        projs = helpers.hackatime_projects_for_user(user, range[0], range[1])
        project.hackatime_projects.sum do |project_name|
          match = projs.find { |p| p["name"].to_s == project_name.to_s }
          (match&.dig("total_seconds") || 0) / 3600.0
        end
      end
      [user.id, hours.round(1)]
    end
  end

  def most_loved_project_stats
    finished_projects = @user_projects.select { |p| p.status == "finished" }
    return nil if finished_projects.empty?

    project_ids = finished_projects.map(&:id)
    vote_averages = Vote.joins(:ballot)
                        .where(project_id: project_ids, voted: true)
                        .group(:project_id)
                        .average(:star_count)

    projects_with_multipliers = finished_projects.map do |project|
      vote_multiplier = vote_averages[project.id]&.to_f || 1.0
      reviewer_multiplier = project.reviewer_multiplier || 2.0
      total_multiplier = vote_multiplier * reviewer_multiplier
      
      week_number = helpers.week_number_for_date(project.created_at)
      total_multiplier *= 0.5 if week_number.between?(1, 4)

      {
        id: project.id,
        name: project.name,
        vote_multiplier: vote_multiplier.round(2),
        reviewer_multiplier: reviewer_multiplier.round(2),
        total_multiplier: total_multiplier.round(2)
      }
    end

    best = projects_with_multipliers.max_by { |p| p[:total_multiplier] }
    return nil unless best

    percentile = calculate_project_percentile(best[:total_multiplier], :multiplier)
    avg_multiplier = (projects_with_multipliers.sum { |p| p[:total_multiplier] } / projects_with_multipliers.length).round(2)

    best.merge(percentile: percentile, average_multiplier: avg_multiplier)
  end

  def most_time_invested_stats
    projects_with_hours = @user_projects.map do |project|
      hours = calculate_project_hours(project)
      { id: project.id, name: project.name, hours: hours }
    end

    best = projects_with_hours.max_by { |p| p[:hours] }
    return nil unless best && best[:hours] > 0

    percentile = calculate_project_percentile(best[:hours], :hours)

    best.merge(percentile: percentile)
  end

  def calculate_project_hours(project)
    return 0 unless project.hackatime_projects&.any?

    range = project.effective_time_range
    return 0 unless range && range[0] && range[1]

    projs = helpers.hackatime_projects_for_user(current_user, range[0], range[1])
    total_seconds = 0

    project.hackatime_projects.each do |project_name|
      match = projs.find { |p| p["name"].to_s == project_name.to_s }
      total_seconds += match&.dig("total_seconds") || 0
    end

    (total_seconds / 3600.0).round(1)
  end

  def highest_earning_stats
    projects_with_earnings = @user_projects.select { |p| p.coin_value.present? && p.coin_value > 0 }.map do |project|
      { id: project.id, name: project.name, coins: project.coin_value.to_i }
    end

    best = projects_with_earnings.max_by { |p| p[:coins] }
    return nil unless best

    percentile = calculate_project_percentile(best[:coins], :coins)

    best.merge(percentile: percentile)
  end

  def total_coins_earned
    current_balance = current_user.coins.to_i
    shop_spent = current_user.shop_purchases.sum(:coins_spent)
    personal_bets_spent = current_user.personal_bets.sum(:coin_amount).to_i
    global_bets_spent = current_user.global_bets.sum(:coin_amount).to_i
    raffle_spent = raffle_tickets_spent(current_user)
    
    current_balance + shop_spent + personal_bets_spent + global_bets_spent + raffle_spent
  end

  def raffle_tickets_spent(user)
    return 0 unless defined?(RaffleTicket) && ActiveRecord::Base.connection.table_exists?(:raffle_tickets)
    user.raffle_tickets.where(granted_by_admin: false).sum(:coins_spent)
  rescue
    0
  end

  def coins_rank_among_peers
    my_coins = total_coins_earned
    user_coin_totals = Rails.cache.fetch("wrapped_user_coin_totals_with_submissions", expires_in: 30.minutes) do
      users_with_submissions = User.where(id: Project.where(status: SUBMITTED_STATUSES).select(:user_id))
                                    .includes(:shop_purchases, :personal_bets, :global_bets)
      
      users_with_submissions.to_h do |user|
        total = user.coins.to_i +
                user.shop_purchases.sum(:coins_spent) +
                user.personal_bets.sum(:coin_amount).to_i +
                user.global_bets.sum(:coin_amount).to_i +
                raffle_tickets_spent(user)
        [user.id, total]
      end
    end
    
    users_above = user_coin_totals.values.count { |coins| coins > my_coins }
    users_above + 1
  end

  def voting_participation_stats
    ballots = current_user.ballots.where(voted: true)
    total_votes = Vote.joins(:ballot).where(ballots: { user_id: current_user.id }, voted: true).count

    {
      ballots_submitted: ballots.count,
      projects_voted_on: total_votes
    }
  end

  def longest_coding_streak
    user_days = HackatimeDay.where("user_ids::jsonb @> ?", [current_user.id].to_json)
                            .order(:date)
                            .distinct
                            .pluck(:date)

    return { days: 0 } if user_days.empty?

    max_streak = 0
    current_streak = 1

    user_days.each_cons(2) do |prev_date, curr_date|
      if (curr_date - prev_date).to_i == 1
        current_streak += 1
      else
        max_streak = [max_streak, current_streak].max
        current_streak = 1
      end
    end

    max_streak = [max_streak, current_streak].max

    { days: max_streak }
  end

  def favorite_coding_day
    user_days = HackatimeDay.where("user_ids::jsonb @> ?", [current_user.id].to_json)
                            .pluck(:date)

    return nil if user_days.empty?

    day_counts = user_days.group_by { |d| d.wday }.transform_values(&:count)
    favorite_wday = day_counts.max_by { |_, count| count }&.first

    return nil unless favorite_wday

    day_names = %w[Sunday Monday Tuesday Wednesday Thursday Friday Saturday]
    { day: day_names[favorite_wday], count: day_counts[favorite_wday] }
  end

  def week_over_week_growth_stats
    return nil if @user_projects.count < 2

    projects_by_week = @user_projects.sort_by(&:created_at).group_by do |p|
      helpers.week_number_for_date(p.created_at)
    end

    weeks = projects_by_week.keys.sort
    return nil if weeks.length < 2

    first_week = weeks.first
    last_week = weeks.last

    first_week_hours = projects_by_week[first_week].sum { |p| calculate_project_hours(p) }
    last_week_hours = projects_by_week[last_week].sum { |p| calculate_project_hours(p) }

    return nil if first_week_hours <= 0

    growth = ((last_week_hours - first_week_hours) / first_week_hours * 100).round(0)
    return nil unless growth > 0

    {
      first_week: first_week,
      last_week: last_week,
      growth_percent: growth
    }
  end

  def referral_count_stats
    count = current_user.referrals.count
    return nil if count == 0

    { count: count }
  end

  def calculate_project_percentile(value, metric)
    cache_key = "wrapped_percentile_#{metric}_v2_#{Date.current}"
    valid_statuses = %w[submitted pending_voting waiting_for_review finished]
    all_values = Rails.cache.fetch(cache_key, expires_in: 1.hour) do
      case metric
      when :multiplier
        finished_projects = Project.where(status: "finished").pluck(:id, :reviewer_multiplier)
        project_ids = finished_projects.map(&:first)
        
        vote_averages = Vote.joins(:ballot)
                            .where(project_id: project_ids, voted: true)
                            .group(:project_id)
                            .average(:star_count)
        
        finished_projects.map do |id, reviewer_mult|
          vote_mult = vote_averages[id]&.to_f || 1.0
          vote_mult * (reviewer_mult || 2.0)
        end
      when :hours
        compute_all_project_hours
      when :coins
        Project.where(status: valid_statuses).where("coin_value > 0").pluck(:coin_value).map(&:to_f)
      else
        []
      end
    end

    all_values = all_values.compact.reject { |v| v <= 0 }
    return nil if all_values.empty?

    below_count = all_values.count { |v| v < value }
    percentile = (below_count.to_f / all_values.length * 100).round(0)

    percentile
  end

  def compute_all_project_hours
    Rails.cache.fetch("wrapped_all_project_hours", expires_in: 24.hours) do
      projects = Project.where(status: SUBMITTED_STATUSES)
                        .where("hackatime_projects IS NOT NULL")
                        .where("hackatime_projects::text != '[]'")
                        .includes(:user)
      
      projects.filter_map do |project|
        next nil unless project.hackatime_projects&.any?
        range = project.effective_time_range
        next nil unless range && range[0] && range[1]

        projs = helpers.hackatime_projects_for_user(project.user, range[0], range[1])
        total_seconds = project.hackatime_projects.sum do |project_name|
          match = projs.find { |p| p["name"].to_s == project_name.to_s }
          match&.dig("total_seconds") || 0
        end
        
        hours = total_seconds / 3600.0
        hours > 0 ? hours.round(1) : nil
      end.compact
    end
  end

  def presenter_cosmetics_config
    {
      royal_advisor: {
        full_image: helpers.asset_path("meeple/royal-advisor.png"),
        color: nil,
        cosmetics: []
      },
      time_keeper: {
        full_image: helpers.asset_path("meeple/time-kneeple.png"),
        color: nil,
        cosmetics: []
      },
      star_judge: {
        color: "yellow",
        cosmetics: wrapped_cosmetics(["star-crown.png", "gavel.png"])
      },
      builder: {
        color: "orange",
        cosmetics: wrapped_cosmetics(["cowboy-hat.png", "hammer.png"])
      },
      treasurer: {
        color: "green",
        cosmetics: wrapped_cosmetics(["noble-crown.png", "money-bag.png"])
      },
      scribe: {
        color: "cyan",
        cosmetics: wrapped_cosmetics(["sailor-hat.png", "satchel.png"])
      },
      calendar_keeper: {
        color: "purple",
        cosmetics: wrapped_cosmetics(["wings.png", "sword.png"])
      }
    }
  end

  def wrapped_cosmetics(filenames)
    filenames.map do |filename|
      {
        name: filename.gsub("-", " ").gsub(".png", "").titleize,
        image_url: helpers.asset_path("wrapped/#{filename}")
      }
    end
  end

end
