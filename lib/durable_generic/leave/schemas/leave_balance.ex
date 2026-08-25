defmodule DurableGeneric.Leave.LeaveBalance do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "leave_balances" do
    field :employee_id, :binary_id
    field :accrued_days, :decimal, default: Decimal.new(0)
    field :used_days, :decimal, default: Decimal.new(0)
    field :carried_over_days, :decimal, default: Decimal.new(0)
    field :carry_over_cap, :decimal

    belongs_to :leave_type, DurableGeneric.Leave.LeaveType

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(balance, attrs) do
    balance
    |> cast(attrs, [
      :employee_id,
      :leave_type_id,
      :accrued_days,
      :used_days,
      :carried_over_days,
      :carry_over_cap
    ])
    |> validate_required([:employee_id, :leave_type_id])
    |> unique_constraint([:employee_id, :leave_type_id],
      name: :leave_balances_unique_employee_leave_type_index
    )
    |> foreign_key_constraint(:leave_type_id)
  end

  def deduct_changeset(balance, days) do
    change(balance, used_days: Decimal.add(balance.used_days, days))
  end
end
