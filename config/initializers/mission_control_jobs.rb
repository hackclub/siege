Rails.application.configure do
  # Configure Mission Control Jobs authentication
  config.mission_control.jobs.base_controller_class = "AdminController"
  config.mission_control.jobs.http_basic_auth_enabled = false
end
