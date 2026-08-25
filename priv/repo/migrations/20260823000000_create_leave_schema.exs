defmodule DurableGeneric.Repo.Migrations.CreateLeaveSchema do
  use Ecto.Migration

  def change do
    create table(:users, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :text, null: false
      add :email, :text, null: false
      add :role, :text, null: false, default: "employee"
      add :manager_id, references(:users, type: :binary_id)
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:users, [:email], name: :users_unique_email_index)

    create table(:leave_types, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :code, :text, null: false
      add :requires_document_after_days, :bigint
      add :paid?, :boolean, null: false, default: true
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:leave_types, [:code], name: :leave_types_unique_code_index)

    create table(:leave_balances, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :employee_id, :binary_id, null: false
      add :leave_type_id, references(:leave_types, type: :binary_id), null: false
      add :accrued_days, :decimal, null: false, default: "0"
      add :used_days, :decimal, null: false, default: "0"
      add :carried_over_days, :decimal, null: false, default: "0"
      add :carry_over_cap, :decimal
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:leave_balances, [:employee_id, :leave_type_id],
             name: :leave_balances_unique_employee_leave_type_index
           )

    create table(:leave_requests, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :employee_id, :binary_id, null: false
      add :assigned_manager_id, :binary_id
      add :leave_type_id, references(:leave_types, type: :binary_id)
      add :start_date, :date, null: false
      add :end_date, :date, null: false
      add :start_half_day?, :boolean, null: false, default: false
      add :end_half_day?, :boolean, null: false, default: false
      add :reason, :text
      add :decision_note, :text
      add :document_url, :text
      add :duration_days, :decimal
      add :state, :text, null: false, default: "pending_manager"
      timestamps(type: :utc_datetime_usec)
    end
  end
end
