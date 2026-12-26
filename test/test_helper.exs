# secant_service and its deps are never started; tzdata backs the time zone
# database configured in config/config.exs
{:ok, _} = Application.ensure_all_started(:tzdata)

# the plots link to their CSV export, and a verified route asks the endpoint
# for its path; it is not started either, so what it would keep is set here
:persistent_term.put({Phoenix.Endpoint, SecantServiceWeb.Endpoint}, %{path: "", script_name: []})

ExUnit.start()
