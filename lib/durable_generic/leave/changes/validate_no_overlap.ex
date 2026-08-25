defmodule DurableGeneric.Leave.Changes.ValidateNoOverlap do
  import Ecto.Changeset
  import Ecto.Query
  alias DurableGeneric.Repo
  alias DurableGeneric.Leave.LeaveRequest

  @active_states [:pending_manager, :pending_hr, :approved]

  def call(changeset) do
    with emp_id when is_binary(emp_id) <- get_field(changeset, :employee_id),
         %Date{} = s <- get_field(changeset, :start_date),
         %Date{} = e <- get_field(changeset, :end_date) do
      overlap? =
        from(r in LeaveRequest,
          where: r.employee_id == ^emp_id and r.state in @active_states,
          where: r.start_date <= ^e and r.end_date >= ^s
        )
        |> Repo.exists?()

      if overlap? do
        add_error(changeset, :start_date, "Employee already has an overlapping leave request")
      else
        changeset
      end
    else
      _ -> changeset
    end
  end
end
