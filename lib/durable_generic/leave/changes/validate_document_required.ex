defmodule DurableGeneric.Leave.Changes.ValidateDocumentRequired do
  import Ecto.Changeset
  alias DurableGeneric.Repo
  alias DurableGeneric.Leave.LeaveType

  def call(changeset) do
    type_id = get_field(changeset, :leave_type_id)
    days = get_field(changeset, :duration_days)
    document_url = get_field(changeset, :document_url)

    case {type_id, days} do
      {type_id, days} when is_binary(type_id) and not is_nil(days) ->
        case Repo.get(LeaveType, type_id) do
          %LeaveType{requires_document_after_days: required} when not is_nil(required) ->
            if Decimal.compare(days, Decimal.new(required)) == :gt and is_nil(document_url) do
              add_error(
                changeset,
                :document_url,
                "Document is required for leave duration exceeding #{required} days"
              )
            else
              changeset
            end

          _ ->
            changeset
        end

      _ ->
        changeset
    end
  end
end
