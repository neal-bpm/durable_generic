defmodule DurableGeneric.Leave.User do
  use Ecto.Schema
  import Ecto.Changeset

  @roles [:employee, :manager, :hr, :admin]

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "users" do
    field :name, :string
    field :email, :string
    field :role, Ecto.Enum, values: @roles, default: :employee

    belongs_to :manager, __MODULE__
    has_many :direct_reports, __MODULE__, foreign_key: :manager_id

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(user, attrs) do
    user
    |> cast(attrs, [:name, :email, :role, :manager_id])
    |> validate_required([:name, :email, :role])
    |> validate_inclusion(:role, @roles)
    |> unique_constraint(:email, name: :users_unique_email_index)
    |> foreign_key_constraint(:manager_id)
  end
end
