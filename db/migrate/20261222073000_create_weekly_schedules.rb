class CreateWeeklySchedules < ActiveRecord::Migration[8.1]
  def change
    create_table :weekly_schedules do |t|
      t.references :school, null: false, foreign_key: true, index: false
      t.date :week_start_date, null: false
      t.datetime :published_at
      t.datetime :reservation_starts_at
      t.timestamps
      t.index [ :school_id, :week_start_date ], unique: true
    end
  end
end
