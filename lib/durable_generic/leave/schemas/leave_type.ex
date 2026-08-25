defmodule DurableGeneric.Leave.LeaveType do
  use Ecto.Schema
  import Ecto.Changeset

  @codes [:vacation, :sick, :parental, :unpaid, :bereavement]

  @primary_key {:id, :binary_id, autogenerate: true}
  schema "leave_types" do
    field :code, Ecto.Enum, values: @codes
    field :requires_document_after_days, :integer
    field :paid?, :boolean, default: true

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(leave_type, attrs) do
    leave_type
    |> cast(attrs, [:code, :requires_document_after_days, :paid?])
    |> validate_required([:code])
    |> validate_inclusion(:code, @codes)
    |> unique_constraint(:code, name: :leave_types_unique_code_index)
  end
end
