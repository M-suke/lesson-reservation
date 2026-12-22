class CreateLessons < ActiveRecord::Migration[8.1]
  def change
    create_table :lessons do |t|
      t.references :weekly_schedule, null: false, foreign_key: true
      t.references :teacher, null: false, foreign_key: { to_table: :users }
      t.references :room, null: false, foreign_key: true
      t.datetime :starts_at, null: false
      t.datetime :ends_at, null: false
      t.integer :capacity, null: false
      t.timestamps
    end
  end
end
