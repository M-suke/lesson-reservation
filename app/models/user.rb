class User < ApplicationRecord
  belongs_to :school
  has_many :students
  has_secure_password
  enum :role, { teacher: 0, member: 1 }
  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :role, presence: true
  validates :name, presence: true, length: { maximum: 255 }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 255 },
                    uniqueness: { scope: :school_id }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :password_confirmation, presence: true, if: -> { password.present? }
end
