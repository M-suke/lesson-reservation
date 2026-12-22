class WeeklySchedule < ApplicationRecord
  belongs_to :school
  has_many :lessons

  validates :week_start_date, presence: true, uniqueness: { scope: :school_id }
  validate :starts_on_monday

  def days
    week_start_date..(week_start_date + 6)
  end

  private

  def starts_on_monday
    errors.add(:week_start_date, :invalid) if week_start_date && !week_start_date.monday?
  end
end
