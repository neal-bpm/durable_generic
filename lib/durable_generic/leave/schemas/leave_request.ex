defmodule DurableGeneric.Leave.LeaveRequest do
  use Ecto.Schema
  import Ecto.Changeset

  @states [:pending_manager, :pending_hr, :approved, :rejected, :cancelled]

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "leave_requests" do
    field :employee_id, :binary_id
    field :start_date, :date
    field :end_date, :date
    field :start_half_day?, :boolean, default: false
    field :end_half_day?, :boolean, default: false
    field :reason, :string
    field :decision_note, :string
    field :document_url, :string
    field :duration_days, :decimal
    field :assigned_manager_id, :binary_id
    field :state, Ecto.Enum, values: @states, default: :pending_manager

    belongs_to :leave_type, DurableGeneric.Leave.LeaveType

    timestamps(type: :utc_datetime_usec)
  end

  def states, do: @states

  def submit_changeset(request, attrs) do
    request
    |> cast(attrs, [
      :employee_id,
      :leave_type_id,
      :start_date,
      :end_date,
      :start_half_day?,
      :end_half_day?,
      :reason,
      :document_url
    ])
    |> validate_required([:employee_id, :leave_type_id, :start_date, :end_date])
    |> foreign_key_constraint(:leave_type_id)
  end

  def decision_changeset(request, attrs) do
    cast(request, attrs, [:decision_note])
  end

  def state_changeset(request, new_state) do
    change(request, state: new_state)
  end
end
