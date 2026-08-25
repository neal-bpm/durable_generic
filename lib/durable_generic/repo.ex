defmodule DurableGeneric.Repo do
  use Ecto.Repo,
    otp_app: :durable_generic,
    adapter: Ecto.Adapters.Postgres
end
