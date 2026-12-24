class CreateReservations < ActiveRecord::Migration[8.1]
  def change
    create_table :reservations do |t|
      t.references :student, null: false, foreign_key: true, index: false
      t.references :lesson, null: false, foreign_key: true
      t.timestamps
      t.index [ :student_id, :lesson_id ], unique: true
    end
  end
end
