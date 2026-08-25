defmodule DurableGeneric.Leave do
  @moduledoc """
  Layer 1 (source of truth) + Layer 4 (authorization entry point) without Ash.
  This is the only module allowed to write to leave_requests / leave_balances.
  """

  import Ecto.Query
  alias Ecto.Multi
  alias DurableGeneric.Repo

  alias DurableGeneric.Leave.{
    User,
    LeaveType,
    LeaveBalance,
    LeaveRequest,
    Policy,
    StateMachine
  }

  alias DurableGeneric.Leave.Changes.{
    ComputeDurationDays,
    ResolveAssignedManager,
    ValidateBalance,
    ValidateNoOverlap,
    ValidateDocumentRequired
  }

  alias DurableGeneric.Leave.Workers.EscalateReminder

  ## Users / leave types

  def create_user(attrs), do: %User{} |> User.changeset(attrs) |> Repo.insert()
  def list_users, do: Repo.all(User)

  def create_leave_type(attrs), do: %LeaveType{} |> LeaveType.changeset(attrs) |> Repo.insert()
  def list_leave_types, do: Repo.all(LeaveType)

  def create_leave_balance(attrs),
    do: %LeaveBalance{} |> LeaveBalance.changeset(attrs) |> Repo.insert()

  def list_balances_for(employee_id) do
    from(b in LeaveBalance, where: b.employee_id == ^employee_id, preload: [:leave_type])
    |> Repo.all()
  end

  ## Reads (manual filtering — no automatic policy filter)

  def list_visible_requests(nil), do: []

  def list_visible_requests(%User{} = actor) do
    base = from(r in LeaveRequest, order_by: [desc: r.inserted_at], preload: [:leave_type])

    query =
      if actor.role in [:hr, :admin] do
        base
      else
        from(r in base,
          where: r.employee_id == ^actor.id or r.assigned_manager_id == ^actor.id
        )
      end

    Repo.all(query)
  end

  ## submit

  def submit_leave_request(attrs, actor) do
    employee_id = attrs[:employee_id] || attrs["employee_id"]

    with :ok <- Policy.authorize(:submit, employee_id, actor) do
      changeset =
        %LeaveRequest{}
        |> LeaveRequest.submit_changeset(attrs)
        |> ComputeDurationDays.call()
        |> ResolveAssignedManager.call()
        |> ValidateBalance.call()
        |> ValidateNoOverlap.call()

      Multi.new()
      |> Multi.insert(:request, changeset)
      |> Multi.run(:schedule_escalation, fn _repo, %{request: request} ->
        schedule_escalation(request)
      end)
      |> Repo.transaction()
      |> unwrap(:request)
    end
  end

  ## approve_by_manager

  def approve_by_manager(%LeaveRequest{} = request, actor) do
    with :ok <- Policy.authorize(:approve_by_manager, request, actor),
         {:ok, next_state} <- StateMachine.transition(request.state, :approve_by_manager) do
      changeset =
        request
        |> LeaveRequest.state_changeset(next_state)
        |> ValidateDocumentRequired.call()

      Multi.new()
      |> Multi.update(:request, changeset)
      |> Multi.run(:schedule_escalation, fn _repo, %{request: request} ->
        schedule_escalation(request)
      end)
      |> Repo.transaction()
      |> unwrap(:request)
    end
  end

  ## approve_by_hr — balance deduction MUST be in the same transaction

  def approve_by_hr(%LeaveRequest{} = request, actor) do
    with :ok <- Policy.authorize(:approve_by_hr, request, actor),
         {:ok, next_state} <- StateMachine.transition(request.state, :approve_by_hr) do
      changeset =
        request
        |> LeaveRequest.state_changeset(next_state)
        |> ValidateDocumentRequired.call()

      Multi.new()
      |> Multi.update(:request, changeset)
      |> Multi.run(:deduct_balance, fn repo, %{request: request} ->
        deduct_balance(repo, request)
      end)
      |> Repo.transaction()
      |> unwrap(:request)
    end
  end

  ## reject / cancel

  def reject(%LeaveRequest{} = request, attrs, actor), do: decide(request, attrs, actor, :reject)
  def cancel(%LeaveRequest{} = request, attrs, actor), do: decide(request, attrs, actor, :cancel)

  defp decide(request, attrs, actor, event) do
    with :ok <- Policy.authorize(event, request, actor),
         {:ok, next_state} <- StateMachine.transition(request.state, event) do
      request
      |> LeaveRequest.decision_changeset(attrs)
      |> LeaveRequest.state_changeset(next_state)
      |> Repo.update()
    end
  end

  ## Internal helpers

  defp deduct_balance(repo, %{employee_id: emp_id, leave_type_id: type_id, duration_days: days})
       when is_binary(emp_id) and is_binary(type_id) and not is_nil(days) do
    case repo.one(
           from b in LeaveBalance,
             where: b.employee_id == ^emp_id and b.leave_type_id == ^type_id
         ) do
      %LeaveBalance{} = balance -> repo.update(LeaveBalance.deduct_changeset(balance, days))
      nil -> {:error, :balance_not_found}
    end
  end

  defp deduct_balance(_repo, _request), do: {:ok, :skipped}

  defp schedule_escalation(request) do
    %{leave_request_id: request.id, expected_state: to_string(request.state)}
    |> EscalateReminder.new(
      schedule_in: {2, :days},
      unique: [
        fields: [:args],
        keys: [:leave_request_id, :expected_state],
        period: :infinity
      ]
    )
    |> Oban.insert()
  end

  defp unwrap({:ok, results}, key), do: {:ok, Map.fetch!(results, key)}

  defp unwrap({:error, _failed_op, failed_value, _changes}, _key),
    do: {:error, failed_value}
end
