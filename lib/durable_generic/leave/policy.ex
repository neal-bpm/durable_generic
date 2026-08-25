defmodule DurableGeneric.Leave.Policy do
  @moduledoc """
  Layer 4 authorization without Ash.Policy.Authorizer. `actor: nil` means a
  trusted internal caller (Oban worker, another context function) and always
  passes — only actor-bearing (UI-driven) calls are checked.
  """

  alias DurableGeneric.Leave.LeaveRequest

  @spec authorize(atom(), %LeaveRequest{} | binary() | nil, map() | nil) ::
          :ok | {:error, :forbidden}
  def authorize(_action, _request, nil), do: :ok

  def authorize(:read, %LeaveRequest{} = r, actor), do: read_ok(r, actor)

  def authorize(:submit, employee_id, actor) when is_binary(employee_id) do
    ok?(employee_id == actor.id or actor.role == :admin)
  end

  def authorize(:submit, _request, actor) do
    ok?(actor.role == :admin)
  end

  def authorize(:approve_by_manager, %LeaveRequest{} = r, actor) do
    ok?(r.assigned_manager_id == actor.id or actor.role == :admin)
  end

  def authorize(:approve_by_hr, _request, actor) do
    ok?(actor.role in [:hr, :admin])
  end

  def authorize(action, %LeaveRequest{} = r, actor) when action in [:reject, :cancel] do
    ok?(
      r.employee_id == actor.id or
        r.assigned_manager_id == actor.id or
        actor.role in [:hr, :admin]
    )
  end

  defp read_ok(r, actor) do
    ok?(
      r.employee_id == actor.id or
        r.assigned_manager_id == actor.id or
        actor.role in [:hr, :admin]
    )
  end

  defp ok?(true), do: :ok
  defp ok?(false), do: {:error, :forbidden}
end
