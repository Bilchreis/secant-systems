# secant_service and its deps are never started; tzdata backs the time zone
# database configured in config/config.exs
{:ok, _} = Application.ensure_all_started(:tzdata)
ExUnit.start()
