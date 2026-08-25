defmodule DurableGeneric.Leave.Changes.ComputeDurationDays do
  import Ecto.Changeset

  def call(changeset) do
    start_date = get_field(changeset, :start_date)
    end_date = get_field(changeset, :end_date)
    start_half? = get_field(changeset, :start_half_day?)
    end_half? = get_field(changeset, :end_half_day?)

    case {start_date, end_date} do
      {%Date{} = s, %Date{} = e} ->
        put_change(changeset, :duration_days, duration(s, e, start_half?, end_half?))

      _ ->
        changeset
    end
  end

  defp duration(start_date, end_date, start_half?, end_half?) do
    days_decimal = Decimal.new(Date.diff(end_date, start_date) + 1)

    adjustments =
      if(start_half?, do: Decimal.new("0.5"), else: Decimal.new(0))
      |> Decimal.add(if end_half?, do: Decimal.new("0.5"), else: Decimal.new(0))

    Decimal.sub(days_decimal, adjustments)
  end
end
