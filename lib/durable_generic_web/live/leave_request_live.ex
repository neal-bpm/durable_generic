defmodule DurableGenericWeb.LeaveRequestLive do
  use DurableGenericWeb, :live_view

  alias DurableGeneric.Leave
  alias DurableGeneric.Leave.{User, LeaveRequest}

  @impl true
  def mount(_params, _session, socket) do
    users = Leave.list_users()
    leave_types = Leave.list_leave_types()

    {:ok,
     socket
     |> assign(
       users: users,
       leave_types: leave_types,
       current_actor: nil,
       requests: [],
       balances: [],
       decision_note: ""
     )}
  end

  @impl true
  def handle_event("select_actor", %{"actor_id" => ""}, socket) do
    {:noreply, socket |> assign(current_actor: nil, requests: [], balances: [])}
  end

  def handle_event("select_actor", %{"actor_id" => id}, socket) do
    actor = Enum.find(socket.assigns.users, &(&1.id == id))
    {:noreply, reload(assign(socket, current_actor: actor), actor)}
  end

  def handle_event("submit_request", params, socket) do
    actor = socket.assigns.current_actor

    attrs = %{
      employee_id: actor.id,
      leave_type_id: params["leave_type_id"],
      start_date: params["start_date"],
      end_date: params["end_date"],
      start_half_day?: params["start_half_day"] == "true",
      end_half_day?: params["end_half_day"] == "true",
      reason: params["reason"],
      document_url: params["document_url"]
    }

    case Leave.submit_leave_request(attrs, actor) do
      {:ok, _request} ->
        {:noreply,
         socket
         |> put_flash(:info, "Leave request submitted.")
         |> reload(actor)}

      {:error, error} ->
        {:noreply, put_flash(socket, :error, error_message(error))}
    end
  end

  def handle_event("approve_by_manager", %{"id" => id}, socket) do
    actor = socket.assigns.current_actor

    with %LeaveRequest{} = request <- find_request(socket, id),
         {:ok, _} <- Leave.approve_by_manager(request, actor) do
      {:noreply, socket |> put_flash(:info, "Approved by manager.") |> reload(actor)}
    else
      nil -> {:noreply, put_flash(socket, :error, "Request not found.")}
      {:error, error} -> {:noreply, put_flash(socket, :error, error_message(error))}
    end
  end

  def handle_event("approve_by_hr", %{"id" => id}, socket) do
    actor = socket.assigns.current_actor

    with %LeaveRequest{} = request <- find_request(socket, id),
         {:ok, _} <- Leave.approve_by_hr(request, actor) do
      {:noreply, socket |> put_flash(:info, "Approved by HR.") |> reload(actor)}
    else
      nil -> {:noreply, put_flash(socket, :error, "Request not found.")}
      {:error, error} -> {:noreply, put_flash(socket, :error, error_message(error))}
    end
  end

  def handle_event("reject", %{"id" => id}, socket) do
    actor = socket.assigns.current_actor

    with %LeaveRequest{} = request <- find_request(socket, id),
         {:ok, _} <- Leave.reject(request, %{decision_note: socket.assigns.decision_note}, actor) do
      {:noreply,
       socket
       |> put_flash(:info, "Request rejected.")
       |> assign(decision_note: "")
       |> reload(actor)}
    else
      nil -> {:noreply, put_flash(socket, :error, "Request not found.")}
      {:error, error} -> {:noreply, put_flash(socket, :error, error_message(error))}
    end
  end

  def handle_event("cancel", %{"id" => id}, socket) do
    actor = socket.assigns.current_actor

    with %LeaveRequest{} = request <- find_request(socket, id),
         {:ok, _} <- Leave.cancel(request, %{decision_note: socket.assigns.decision_note}, actor) do
      {:noreply,
       socket
       |> put_flash(:info, "Request cancelled.")
       |> assign(decision_note: "")
       |> reload(actor)}
    else
      nil -> {:noreply, put_flash(socket, :error, "Request not found.")}
      {:error, error} -> {:noreply, put_flash(socket, :error, error_message(error))}
    end
  end

  def handle_event("set_decision_note", %{"value" => note}, socket) do
    {:noreply, assign(socket, decision_note: note)}
  end

  defp reload(socket, nil), do: assign(socket, requests: [], balances: [])

  defp reload(socket, %User{} = actor) do
    assign(socket,
      requests: Leave.list_visible_requests(actor),
      balances: Leave.list_balances_for(actor.id)
    )
  end

  defp find_request(socket, id), do: Enum.find(socket.assigns.requests, &(&1.id == id))

  defp error_message(:forbidden), do: "You are not authorized to perform this action."

  defp error_message(:invalid_transition),
    do: "That action isn't valid for this request's current state."

  defp error_message(%Ecto.Changeset{} = cs) do
    cs
    |> Ecto.Changeset.traverse_errors(fn {msg, _} -> msg end)
    |> inspect()
  end

  defp error_message(error), do: inspect(error)

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto p-6 space-y-8">
      <h1 class="text-2xl font-bold">Leave Approval Workflow</h1>

      <%!-- Actor selector --%>
      <section class="space-y-2">
        <h2 class="text-lg font-semibold">Acting as</h2>
        <form phx-change="select_actor">
          <select name="actor_id" class="border rounded px-3 py-2 w-full">
            <option value="">— select user —</option>
            <%= for u <- @users do %>
              <option value={u.id} selected={@current_actor && @current_actor.id == u.id}>
                {u.name} ({u.role})
              </option>
            <% end %>
          </select>
        </form>
      </section>

      <%= if @current_actor do %>
        <%!-- Submit leave request --%>
        <section class="border rounded p-4 space-y-3">
          <h2 class="text-lg font-semibold">Submit Leave Request</h2>
          <form phx-submit="submit_request" class="space-y-2">
            <div class="flex gap-4">
              <div class="flex-1">
                <label class="block text-sm">Leave Type</label>
                <select name="leave_type_id" class="border rounded px-2 py-1 w-full">
                  <%= for lt <- @leave_types do %>
                    <option value={lt.id}>{lt.code}</option>
                  <% end %>
                </select>
              </div>
              <div class="flex-1">
                <label class="block text-sm">Start Date</label>
                <input type="date" name="start_date" class="border rounded px-2 py-1 w-full" />
              </div>
              <div class="flex-1">
                <label class="block text-sm">End Date</label>
                <input type="date" name="end_date" class="border rounded px-2 py-1 w-full" />
              </div>
            </div>
            <div class="flex gap-4">
              <label class="flex items-center gap-1 text-sm">
                <input type="checkbox" name="start_half_day" value="true" /> Start half day
              </label>
              <label class="flex items-center gap-1 text-sm">
                <input type="checkbox" name="end_half_day" value="true" /> End half day
              </label>
            </div>
            <div>
              <label class="block text-sm">Reason</label>
              <textarea name="reason" class="border rounded px-2 py-1 w-full" rows="2"></textarea>
            </div>
            <div>
              <label class="block text-sm">Document URL (if required)</label>
              <input type="url" name="document_url" class="border rounded px-2 py-1 w-full" />
            </div>
            <button type="submit" class="bg-blue-600 text-white px-4 py-2 rounded">
              Submit
            </button>
          </form>
        </section>

        <%!-- Leave balances --%>
        <%= if @balances != [] do %>
          <section class="space-y-2">
            <h2 class="text-lg font-semibold">Your Balances</h2>
            <table class="w-full text-sm border-collapse">
              <thead>
                <tr class="bg-gray-100">
                  <th class="border px-3 py-1 text-left">Type</th>
                  <th class="border px-3 py-1 text-right">Accrued</th>
                  <th class="border px-3 py-1 text-right">Used</th>
                  <th class="border px-3 py-1 text-right">Carried Over</th>
                  <th class="border px-3 py-1 text-right">Available</th>
                </tr>
              </thead>
              <tbody>
                <%= for b <- @balances do %>
                  <tr>
                    <td class="border px-3 py-1">{b.leave_type.code}</td>
                    <td class="border px-3 py-1 text-right">{b.accrued_days}</td>
                    <td class="border px-3 py-1 text-right">{b.used_days}</td>
                    <td class="border px-3 py-1 text-right">{b.carried_over_days}</td>
                    <td class="border px-3 py-1 text-right">
                      {Decimal.sub(Decimal.add(b.accrued_days, b.carried_over_days), b.used_days)}
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </section>
        <% end %>

        <%!-- Decision note input (shared for reject/cancel) --%>
        <section class="space-y-1">
          <label class="block text-sm font-medium">Decision note (for reject / cancel)</label>
          <input
            type="text"
            value={@decision_note}
            phx-blur="set_decision_note"
            class="border rounded px-2 py-1 w-full"
            placeholder="Optional note"
          />
        </section>

        <%!-- Leave requests --%>
        <section class="space-y-2">
          <h2 class="text-lg font-semibold">Leave Requests</h2>
          <%= if @requests == [] do %>
            <p class="text-sm text-gray-500">No visible requests.</p>
          <% else %>
            <table class="w-full text-sm border-collapse">
              <thead>
                <tr class="bg-gray-100">
                  <th class="border px-3 py-1 text-left">Type</th>
                  <th class="border px-3 py-1 text-left">Dates</th>
                  <th class="border px-3 py-1 text-right">Days</th>
                  <th class="border px-3 py-1 text-left">State</th>
                  <th class="border px-3 py-1 text-left">Actions</th>
                </tr>
              </thead>
              <tbody>
                <%= for r <- @requests do %>
                  <tr>
                    <td class="border px-3 py-1">{r.leave_type && r.leave_type.code}</td>
                    <td class="border px-3 py-1">
                      {r.start_date} – {r.end_date}
                    </td>
                    <td class="border px-3 py-1 text-right">{r.duration_days}</td>
                    <td class="border px-3 py-1">
                      <span class={state_class(r.state)}>{r.state}</span>
                    </td>
                    <td class="border px-3 py-1 space-x-1">
                      <%= if r.state == :pending_manager do %>
                        <button
                          phx-click="approve_by_manager"
                          phx-value-id={r.id}
                          class="bg-green-600 text-white px-2 py-0.5 rounded text-xs"
                        >
                          Approve (mgr)
                        </button>
                      <% end %>
                      <%= if r.state == :pending_hr do %>
                        <button
                          phx-click="approve_by_hr"
                          phx-value-id={r.id}
                          class="bg-green-700 text-white px-2 py-0.5 rounded text-xs"
                        >
                          Approve (HR)
                        </button>
                      <% end %>
                      <%= if r.state in [:pending_manager, :pending_hr] do %>
                        <button
                          phx-click="reject"
                          phx-value-id={r.id}
                          class="bg-red-600 text-white px-2 py-0.5 rounded text-xs"
                        >
                          Reject
                        </button>
                        <button
                          phx-click="cancel"
                          phx-value-id={r.id}
                          class="bg-gray-500 text-white px-2 py-0.5 rounded text-xs"
                        >
                          Cancel
                        </button>
                      <% end %>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          <% end %>
        </section>
      <% end %>
    </div>
    """
  end

  defp state_class(:pending_manager), do: "text-yellow-700 font-medium"
  defp state_class(:pending_hr), do: "text-blue-700 font-medium"
  defp state_class(:approved), do: "text-green-700 font-medium"
  defp state_class(:rejected), do: "text-red-700 font-medium"
  defp state_class(:cancelled), do: "text-gray-500"
  defp state_class(_), do: ""
end
