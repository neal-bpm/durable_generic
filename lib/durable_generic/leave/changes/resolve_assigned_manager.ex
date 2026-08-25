defmodule DurableGeneric.Leave.Changes.ResolveAssignedManager do
  import Ecto.Changeset
  alias DurableGeneric.Repo
  alias DurableGeneric.Leave.User

  def call(changeset) do
    case get_field(changeset, :employee_id) do
      id when is_binary(id) ->
        case Repo.get(User, id) do
          %User{manager_id: manager_id} when is_binary(manager_id) ->
            put_change(changeset, :assigned_manager_id, manager_id)

          %User{manager_id: nil} ->
            add_error(
              changeset,
              :employee_id,
              "Employee has no manager assigned in the org chart; cannot route for approval"
            )

          nil ->
            add_error(changeset, :employee_id, "Employee not found in org chart")
        end

      _ ->
        changeset
    end
  end
end
