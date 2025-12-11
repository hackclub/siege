class UserReviewController < ApplicationController
  before_action :require_admin_access

  def index
    @name_filter = params[:name].presence
    @status_filter = params[:status].presence || "working"
    @sort_by = params[:sort_by].presence || "name"

    @users = User.all.includes(:projects, :meeple, :shop_purchases)

    if @name_filter
      escaped_name = ActiveRecord::Base.connection.quote_string(@name_filter)
      @users = @users.where("users.name ILIKE ? OR users.display_name ILIKE ? OR users.slack_id ILIKE ?", "%#{escaped_name}%", "%#{escaped_name}%", "%#{escaped_name}%")
    end

    if @status_filter.present? && %w[working out banned new approved fulfilled].include?(@status_filter)
      @users = @users.where(status: @status_filter)
    end

    case @sort_by
    when "name"
      @users = @users.order("users.name ASC")
    when "coins"
      @users = @users.order("users.coins DESC NULLS LAST")
    when "projects"
      @users = @users.left_joins(:projects).group("users.id").order("COUNT(projects.id) DESC")
    when "recent"
      @users = @users.order("users.created_at DESC")
    else
      @users = @users.order("users.name ASC")
    end

    @per_page = 50
    @current_page = (params[:page] || 1).to_i
    @total_count = @users.count
    @total_pages = [(@total_count.to_f / @per_page).ceil, 1].max

    offset = (@current_page - 1) * @per_page
    @users = @users.offset(offset).limit(@per_page)

    @user_stats = calculate_user_stats(@users)
    @approval_leaderboard = calculate_approval_leaderboard
  end

  def show
    @user = User.includes(:projects, :meeple, :shop_purchases, :address, :user_weeks).find(params[:id])
    @current_week = view_context.current_week_number

    @projects = @user.projects.visible.order(created_at: :desc)

    @project_data = @projects.map do |project|
      week_number = view_context.week_number_for_date(project.created_at)
      time_seconds = view_context.user_hackatime_time_for_projects(@user, [project], project.effective_time_range)
      effective_goal = view_context.effective_hour_goal(@user, week_number)
      raw_hours = time_seconds / 3600.0
      goal_met = raw_hours >= (effective_goal - 0.167)

      {
        project: project,
        week_number: week_number,
        time_seconds: time_seconds,
        time_readable: view_context.format_time_from_seconds(time_seconds),
        raw_hours: raw_hours,
        effective_goal: effective_goal,
        goal_met: goal_met,
        mercenary_count: view_context.mercenary_count_for_week(@user, week_number)
      }
    end

    @shop_purchases = @user.shop_purchases.order(purchased_at: :desc)
    @unfulfilled_purchases = @shop_purchases.unfulfilled
    @fulfilled_purchases = @shop_purchases.fulfilled

    @main_device = @user.main_device_name

    @tech_tree_purchases = load_tech_tree_purchases(@user)

    @total_coins_spent = @user.shop_purchases.sum(:coins_spent)

    @mercenary_purchases_by_week = @user.shop_purchases
      .where(item_name: "Mercenary")
      .group_by { |p| view_context.week_number_for_date(p.purchased_at) }

    @time_traveller_count = ShopPurchase.time_travelling_mercenary_inventory_count(@user)

    @weekly_data = build_weekly_breakdown(@user)

    @audit_logs = @user.audit_logs.last(20).reverse

    @fraud_logs = @user.audit_logs.select { |log| log["action"]&.include?("fraud") }.last(10).reverse
  end

  private

  def require_admin_access
    unless current_user&.can_manage_users?
      redirect_to keep_path, alert: "Access denied. Admin privileges required."
    end
  end

  def calculate_user_stats(users)
    stats = {}
    current_week = view_context.current_week_number
    week_range = view_context.week_date_range(current_week)

    return stats unless week_range

    week_start = Date.parse(week_range[0])
    week_end = Date.parse(week_range[1])

    users.each do |user|
      project = user.projects.visible
        .where(created_at: week_start.beginning_of_day..week_end.end_of_day)
        .first

      time_seconds = 0
      if project&.hackatime_projects&.any?
        time_seconds = view_context.user_hackatime_time_for_projects(user, [project], project.effective_time_range)
      end

      stats[user.id] = {
        project_count: user.projects.visible.count,
        current_week_hours: (time_seconds / 3600.0).round(1),
        time_readable: view_context.format_time_from_seconds(time_seconds)
      }
    end

    stats
  end

  def load_tech_tree_purchases(user)
    tech_tree_data = JSON.parse(File.read(Rails.root.join("config", "tech_tree_data.json")))
    tech_tree_item_identifiers = []

    tech_tree_data.each do |category_name, category_data|
      next unless category_data["branches"]

      category_data["branches"].each do |device_name, device_branches|
        device_branches.each do |direction, item|
          tech_tree_item_identifiers << item["title"] if item["title"]
          tech_tree_item_identifiers << item["id"] if item["id"]
        end
      end
    end

    user.shop_purchases.where(item_name: tech_tree_item_identifiers)
  end

  def calculate_approval_leaderboard
    approval_counts = {}

    User.where(status: "approved").find_each do |user|
      user.audit_logs.each do |log|
        if log["action"]&.include?("approved") || log["action"]&.include?("quick approved")
          actor_id = log["actor_id"]
          actor_name = log["actor_name"]
          if actor_id.present?
            approval_counts[actor_id] ||= { name: actor_name, count: 0 }
            approval_counts[actor_id][:count] += 1
          end
        end
      end
    end

    approval_counts.values
      .sort_by { |entry| -entry[:count] }
      .first(10)
  end

  def build_weekly_breakdown(user)
    (1..14).map do |week|
      week_range = view_context.week_date_range(week)
      next nil unless week_range

      week_start = Date.parse(week_range[0])
      week_end = Date.parse(week_range[1])

      project = user.projects.visible
        .where(created_at: week_start.beginning_of_day..week_end.end_of_day)
        .order(created_at: :asc).first

      user_week = UserWeek.find_by(user: user, week: week)
      effective_goal = user_week&.effective_hour_goal || (week == 5 ? 9 : 10)
      mercenary_offset = user_week&.mercenary_offset || 0
      arbitrary_offset = user_week&.arbitrary_offset || 0

      time_seconds = 0
      if project&.hackatime_projects&.any?
        time_seconds = view_context.user_hackatime_time_for_projects(user, [project], project.effective_time_range)
      end
      raw_hours = time_seconds / 3600.0
      goal_met = raw_hours >= (effective_goal - 0.167)

      coins_earned = project&.coin_value || 0

      {
        week: week,
        project: project,
        raw_hours: raw_hours,
        time_readable: view_context.format_time_from_seconds(time_seconds),
        effective_goal: effective_goal,
        goal_met: goal_met,
        mercenary_offset: mercenary_offset,
        arbitrary_offset: arbitrary_offset,
        coins_earned: coins_earned
      }
    end.compact
  end
end
