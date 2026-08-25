alias DurableGeneric.Leave

# Leave types
{:ok, vacation} =
  Leave.create_leave_type(%{code: :vacation, requires_document_after_days: nil, paid?: true})

{:ok, sick} =
  Leave.create_leave_type(%{code: :sick, requires_document_after_days: 3, paid?: true})

{:ok, parental} =
  Leave.create_leave_type(%{code: :parental, requires_document_after_days: nil, paid?: true})

{:ok, unpaid} =
  Leave.create_leave_type(%{code: :unpaid, requires_document_after_days: nil, paid?: false})

{:ok, bereavement} =
  Leave.create_leave_type(%{code: :bereavement, requires_document_after_days: nil, paid?: true})

# Org chart: hr_admin → (alice → bob, charlie → diana)
{:ok, hr_admin} = Leave.create_user(%{name: "HR Admin", email: "hr@example.com", role: :hr})

{:ok, alice} =
  Leave.create_user(%{name: "Alice Manager", email: "alice@example.com", role: :manager})

{:ok, charlie} =
  Leave.create_user(%{name: "Charlie Manager", email: "charlie@example.com", role: :manager})

{:ok, bob} =
  Leave.create_user(%{
    name: "Bob Employee",
    email: "bob@example.com",
    role: :employee,
    manager_id: alice.id
  })

{:ok, diana} =
  Leave.create_user(%{
    name: "Diana Employee",
    email: "diana@example.com",
    role: :employee,
    manager_id: charlie.id
  })

# Alice and Charlie report to nobody but are managers — leave requests for managers
# would need an admin. For demo simplicity, give them manager_id = nil (no upward routing).

# Leave balances (accrued_days / used_days / carried_over_days)
for {employee_id, type, accrued, used, carry} <- [
      {bob.id, vacation, "20", "3", "5"},
      {bob.id, sick, "10", "0", "0"},
      {bob.id, parental, "90", "0", "0"},
      {bob.id, unpaid, "0", "0", "0"},
      {bob.id, bereavement, "5", "0", "0"},
      {diana.id, vacation, "15", "5", "2"},
      {diana.id, sick, "10", "2", "0"},
      {diana.id, parental, "90", "0", "0"},
      {diana.id, unpaid, "0", "0", "0"},
      {diana.id, bereavement, "5", "0", "0"}
    ] do
  Leave.create_leave_balance(%{
    employee_id: employee_id,
    leave_type_id: type.id,
    accrued_days: Decimal.new(accrued),
    used_days: Decimal.new(used),
    carried_over_days: Decimal.new(carry)
  })
end

# A pending_manager request for Bob (submitted as bob, no actor check since nil = trusted)
Leave.submit_leave_request(
  %{
    employee_id: bob.id,
    leave_type_id: vacation.id,
    start_date: ~D[2026-09-01],
    end_date: ~D[2026-09-05],
    reason: "Summer holiday"
  },
  nil
)

IO.puts("""

Seed complete. Users:
  HR Admin  — #{hr_admin.id}  (role: hr)
  Alice     — #{alice.id}  (role: manager)
  Charlie   — #{charlie.id}  (role: manager)
  Bob       — #{bob.id}  (role: employee, manager: Alice)
  Diana     — #{diana.id}  (role: employee, manager: Charlie)

Visit http://localhost:4000/leave to try the workflow.
""")
