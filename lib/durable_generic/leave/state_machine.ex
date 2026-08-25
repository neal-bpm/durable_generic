defmodule DurableGeneric.Leave.StateMachine do
  @moduledoc """
  Layer 2 (process definition) without AshStateMachine: the WCP1 sequence
  pending_manager -> pending_hr -> approved, with reject/cancel available
  from either pending state.
  """

  @transitions %{
    approve_by_manager: {[:pending_manager], :pending_hr},
    approve_by_hr: {[:pending_hr], :approved},
    reject: {[:pending_manager, :pending_hr], :rejected},
    cancel: {[:pending_manager, :pending_hr], :cancelled}
  }

  @spec transition(atom(), atom()) :: {:ok, atom()} | {:error, :invalid_transition}
  def transition(current_state, event) do
    case Map.fetch(@transitions, event) do
      {:ok, {from_states, to_state}} ->
        if current_state in from_states do
          {:ok, to_state}
        else
          {:error, :invalid_transition}
        end

      :error ->
        {:error, :invalid_transition}
    end
  end
end
