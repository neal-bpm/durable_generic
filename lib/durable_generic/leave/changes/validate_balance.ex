defmodule DurableGeneric.Leave.Changes.ValidateBalance do
  import Ecto.Changeset
  import Ecto.Query
  alias DurableGeneric.Repo
  alias DurableGeneric.Leave.LeaveBalance

  def call(changeset) do
    with emp_id when is_binary(emp_id) <- get_field(changeset, :employee_id),
         type_id when is_binary(type_id) <- get_field(changeset, :leave_type_id),
         days when not is_nil(days) <- get_field(changeset, :duration_days) do
      case Repo.one(
             from b in LeaveBalance,
               where: b.employee_id == ^emp_id and b.leave_type_id == ^type_id
           ) do
        %LeaveBalance{} = b ->
          available = Decimal.sub(Decimal.add(b.accrued_days, b.carried_over_days), b.used_days)

          if Decimal.compare(days, available) == :gt do
            add_error(
              changeset,
              :duration_days,
              "Employee does not have sufficient leave balance. Requested: #{days}, Available: #{available}"
            )
          else
            changeset
          end

        nil ->
          add_error(
            changeset,
            :employee_id,
            "No leave balance found for this employee and leave type"
          )
      end
    else
      _ -> changeset
    end
  end
end
