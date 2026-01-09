defmodule Chorequest.Repo do
  use Ecto.Repo,
    otp_app: :chorequest,
    adapter: Ecto.Adapters.SQLite3
end
