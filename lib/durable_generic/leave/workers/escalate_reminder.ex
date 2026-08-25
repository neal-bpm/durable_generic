defmodule DurableGeneric.Leave.Workers.EscalateReminder do
  use Oban.Worker, queue: :leave_workflow, max_attempts: 5

  alias DurableGeneric.Repo
  alias DurableGeneric.Leave.LeaveRequest

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"leave_request_id" => id, "expected_state" => expected}}) do
    expected_state = String.to_existing_atom(expected)

    case Repo.get(LeaveRequest, id) do
      %LeaveRequest{state: ^expected_state} = request ->
        notify_approver(request)
        :ok

      %LeaveRequest{} ->
        :ok

      nil ->
        :ok
    end
  end

  defp notify_approver(_request), do: :ok
end
